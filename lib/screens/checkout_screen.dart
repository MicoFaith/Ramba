import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../state/cart.dart';
import '../state/listings.dart';
import '../services/order_service.dart';
import '../state/notifications.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../utils/validators.dart';
import '../widgets/home_widgets.dart' show glassColor;
import '../widgets/product_widgets.dart' show ProductImage;
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import '../widgets/storefront.dart';
import 'cart_screen.dart' show OrderTotals;
import 'order_success_screen.dart';
import 'payment_screen.dart';

enum PaymentMethod {
  mobileMoney(
    'MTN Mobile Money',
    'Approve with your MoMo PIN',
    Icons.phone_android_rounded,
  );

  const PaymentMethod(this.title, this.subtitle, this.icon);

  final String title;
  final String subtitle;
  final IconData icon;
}

/// One item to rent for a number of days. Renting skips the cart, like
/// "Buy now".
class RentRequest {
  const RentRequest(this.product, this.days);

  final Product product;
  final int days;

  int get fee => product.rentPerDayFrw * days;
  int get deposit => product.depositFrw;
  int get total => fee + deposit;
}

/// The last step before buying or renting: where to deliver, how to pay, and a
/// final look at the order. MoMo payments are confirmed by the server, and
/// Ramba holds the money until the customer confirms they received the item.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.rent});

  /// Set to rent one item instead of buying what is in the cart.
  final RentRequest? rent;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();

  PaymentMethod _method = PaymentMethod.mobileMoney;
  bool _submitted = false;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    // Start from the account details so they do not retype them.
    final user = session.user;
    if (user != null) {
      _name.text = user.name;
      _phone.text = user.phoneDigits;
      _address.text = user.address ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  String? get _nameError => Validators.name(_name.text);
  String? get _phoneError => Validators.phone(_phone.text);
  String? get _addressError =>
      _address.text.trim().length < 4 ? 'Enter where to deliver' : null;

  String? _error;

  Future<void> _placeOrder() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (_nameError != null || _phoneError != null || _addressError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    if (_isEmpty) return;

    setState(() => _placing = true);
    OrderResult order;
    try {
      order = await orderService.createOrder(
        items: [
          if (widget.rent case final rent?)
            OrderItem(rent.product.id, 1, rentDays: rent.days)
          else
            for (final line in cart.lines)
              OrderItem(line.product.id, line.quantity),
        ],
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
      );
    } on OrderException catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _placing = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _placing = false);

    if (order.state == OrderState.paymentFailed) {
      setState(() => _error = order.reason ?? 'The payment could not be started.');
      return;
    }

    if (order.state == OrderState.pendingPayment) {
      // The customer approves on their phone. Wait here until MTN confirms.
      final paid = await Navigator.of(context).push<OrderResult>(
        rambaRoute<OrderResult>(
          PaymentScreen(order: order, phone: '+250 ${_phone.text.trim()}'),
        ),
      );
      if (paid == null || !mounted) return;
      order = paid;
    }

    final total = order.totalFrw;
    final count = order.itemCount;
    if (widget.rent == null) cart.clear();
    listings.refresh(); // stock changed
    notifications.load();
    final user = session.user;
    if (user != null) {
      session.updateUser(user.copyWith(address: _address.text.trim()));
    }

    Navigator.of(context).pushReplacement(
      rambaRoute<void>(
        OrderSuccessScreen(
          orderId: order.id,
          total: total,
          itemCount: count,
          method: _method,
          testMode: order.testMode,
          renting: widget.rent != null,
        ),
      ),
    );
  }

  bool get _isEmpty => widget.rent == null && cart.isEmpty;
  int get _total => widget.rent?.total ?? cart.subtotal;

  List<_Row> get _rows {
    final rent = widget.rent;
    if (rent != null) {
      return [
        _Row(
          rent.product,
          'Rent for ${rent.days} ${rent.days == 1 ? 'day' : 'days'}',
          rent.fee,
        ),
      ];
    }
    return [
      for (final line in cart.lines)
        _Row(line.product, 'Qty ${line.quantity}', line.total),
    ];
  }
  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'Checkout',
      bottom: BottomBar(
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: cart,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBE9E7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: RambaColors.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: rambaText(
                                  size: 12.8,
                                  color: RambaColors.error,
                                  weight: 500,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                RambaButton(
                  label: _placing ? 'Placing order' : 'Pay ${formatFrw(_total)}',
                  icon: _placing ? null : Icons.lock_outline_rounded,
                  loading: _placing,
                  onTap: _isEmpty ? null : _placeOrder,
                ),
              ],
            ),
          ),
        ),
      ),
      builder: (context, s, width) => ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          if (_isEmpty && !_placing) {
            return EmptyCheckout(scale: s);
          }
          return ListView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(14 * s, 6 * s, 14 * s, 24 * s),
            children: [
              CheckoutSteps(scale: s, current: 1),
              _SectionTitle(number: 1, title: 'Your order', scale: s),
              GlassCard(
                padding: EdgeInsets.all(12 * s),
                child: Column(
                  children: [
                    for (final line in _rows)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 5 * s),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10 * s),
                              child: SizedBox(
                                width: 46 * s,
                                height: 52 * s,
                                child: ProductImage(
                                  product: line.product,
                                  scale: s * 0.6,
                                  alignment: const Alignment(0, 0.3),
                                ),
                              ),
                            ),
                            SizedBox(width: 12 * s),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: rambaText(
                                      size: 13.5 * s,
                                      color: RambaColors.strongText,
                                      weight: 600,
                                    ),
                                  ),
                                  Text(
                                    line.detail,
                                    style: rambaText(
                                      size: 11.8 * s,
                                      color: RambaColors.mutedText,
                                      weight: 400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatFrw(line.total),
                              style: rambaText(
                                size: 13 * s,
                                color: RambaColors.strongText,
                                weight: 600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: 10 * s),
              if (widget.rent case final rent?)
                _RentTotals(rent: rent, scale: s)
              else
                OrderTotals(scale: s),
              SizedBox(height: 22 * s),
              _SectionTitle(number: 2, title: 'Delivery details', scale: s),
              _Field(
                label: 'Full name',
                hint: 'Your name',
                controller: _name,
                error: _submitted ? _nameError : null,
                keyboardType: TextInputType.name,
                capitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                scale: s,
                onChanged: () => setState(() {}),
              ),
              SizedBox(height: 12 * s),
              _Field(
                label: 'Phone number',
                hint: '7XX XXX XXX',
                prefix: '+250',
                controller: _phone,
                error: _submitted ? _phoneError : null,
                keyboardType: TextInputType.phone,
                formatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                autofillHints: const [AutofillHints.telephoneNumberNational],
                scale: s,
                onChanged: () => setState(() {}),
              ),
              SizedBox(height: 12 * s),
              _Field(
                label: 'Delivery address',
                hint: 'Area, street and house, e.g. Kimironko, KG 11 Ave',
                controller: _address,
                error: _submitted ? _addressError : null,
                keyboardType: TextInputType.streetAddress,
                capitalization: TextCapitalization.sentences,
                autofillHints: const [AutofillHints.fullStreetAddress],
                scale: s,
                onChanged: () => setState(() {}),
              ),
              SizedBox(height: 22 * s),
              _SectionTitle(number: 3, title: 'Payment', scale: s),
              for (final method in PaymentMethod.values)
                Padding(
                  padding: EdgeInsets.only(bottom: 10 * s),
                  child: _MethodTile(
                    method: method,
                    selected: _method == method,
                    scale: s,
                    onTap: () => setState(() => _method = method),
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(top: 2 * s),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16 * s,
                      color: RambaColors.mutedText,
                    ),
                    SizedBox(width: 8 * s),
                    Expanded(
                      child: Text(
                        'You will get a prompt on the phone number above. '
                        'Enter your MoMo PIN to approve. It must be an MTN number (078 or 079). '
                        'Ramba holds your money until you confirm you received your order, '
                        'and returns it if the seller cannot deliver.',
                        style: rambaText(
                          size: 11.8 * s,
                          color: RambaColors.mutedText,
                          weight: 400,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Row {
  const _Row(this.product, this.detail, this.total);

  final Product product;
  final String detail;
  final int total;
}

/// The money for a rental: the fee, plus a deposit that comes back.
class _RentTotals extends StatelessWidget {
  const _RentTotals({required this.rent, required this.scale});

  final RentRequest rent;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: EdgeInsets.symmetric(vertical: 3 * s),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: rambaText(
                    size: 13 * s,
                    color: RambaColors.mutedText,
                    weight: 400,
                  ),
                ),
              ),
              Text(
                value,
                style: rambaText(
                  size: (bold ? 15 : 13.5) * s,
                  color: bold ? RambaColors.greenText : RambaColors.strongText,
                  weight: bold ? 800 : 600,
                ),
              ),
            ],
          ),
        );
    return GlassCard(
      padding: EdgeInsets.all(14 * s),
      child: Column(
        children: [
          row('Rental fee', formatFrw(rent.fee)),
          row('Refundable deposit', formatFrw(rent.deposit)),
          Divider(height: 16 * s, color: RambaColors.divider),
          row('Total today', formatFrw(rent.total), bold: true),
          SizedBox(height: 4 * s),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'The deposit comes back to your MoMo number once the seller '
              'has the item back.',
              style: rambaText(
                size: 11.8 * s,
                color: RambaColors.mutedText,
                weight: 400,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown if someone reaches checkout with nothing in the cart.
class EmptyCheckout extends StatelessWidget {
  const EmptyCheckout({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32 * scale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_bag_outlined,
              size: 54 * scale,
              color: RambaColors.greenText.withValues(alpha: 0.6),
            ),
            SizedBox(height: 14 * scale),
            Text(
              'Your cart is empty',
              style: rambaText(
                size: 16 * scale,
                color: RambaColors.strongText,
                weight: 700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.number,
    required this.title,
    required this.scale,
  });

  final int number;
  final String title;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Padding(
      padding: EdgeInsets.only(bottom: 10 * s, left: 2 * s),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Container(
              width: 24 * s,
              height: 24 * s,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: RambaColors.brandGreen,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$number',
                style: rambaText(
                  size: 12.5 * s,
                  color: Colors.white,
                  weight: 700,
                ),
              ),
            ),
            SizedBox(width: 10 * s),
            Text(
              title,
              style: rambaText(
                size: 16 * s,
                color: RambaColors.strongText,
                weight: 700,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.hint,
    required this.controller,
    required this.scale,
    required this.onChanged,
    this.error,
    this.prefix,
    this.keyboardType,
    this.formatters,
    this.capitalization = TextCapitalization.none,
    this.autofillHints,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final double scale;
  final VoidCallback onChanged;
  final String? error;
  final String? prefix;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capitalization;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final hasError = error != null;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 2 * s, bottom: 6 * s),
          child: Text(
            label,
            style: rambaText(
              size: 12.6 * s,
              color: hasError ? RambaColors.error : RambaColors.label,
              weight: 600,
            ),
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          textCapitalization: capitalization,
          autofillHints: autofillHints,
          onChanged: (_) => onChanged(),
          cursorColor: RambaColors.brandGreen,
          style: rambaText(
            size: 14.5 * s,
            color: RambaColors.strongText,
            weight: 400,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: rambaText(
              size: 14 * s,
              color: RambaColors.hint,
              weight: 400,
            ),
            // A prefix icon is always visible, unlike prefix text, which
            // only appears once the field is focused.
            prefixIcon: prefix == null
                ? null
                : Padding(
                    padding: EdgeInsets.only(left: 14 * s, right: 10 * s),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        prefix!,
                        style: rambaText(
                          size: 14.5 * s,
                          color: RambaColors.strongText,
                          weight: 600,
                        ),
                      ),
                    ),
                  ),
            prefixIconConstraints: const BoxConstraints(),
            filled: true,
            fillColor: glassColor(0.9),
            contentPadding: EdgeInsets.symmetric(
              horizontal: prefix == null ? 14 * s : 0,
              vertical: 14 * s,
            ),
            enabledBorder: border(
              hasError ? RambaColors.error : Colors.white,
              hasError ? 1.5 : 1,
            ),
            focusedBorder: border(
              hasError ? RambaColors.error : RambaColors.brandGreen,
              1.6,
            ),
            border: border(Colors.white),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topLeft,
          child: hasError
              ? Padding(
                  padding: EdgeInsets.only(left: 2 * s, top: 5 * s),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 15 * s,
                        color: RambaColors.error,
                      ),
                      SizedBox(width: 5 * s),
                      Expanded(
                        child: Text(
                          error!,
                          style: rambaText(
                            size: 12 * s,
                            color: RambaColors.error,
                            weight: 500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.method,
    required this.selected,
    required this.scale,
    required this.onTap,
  });

  final PaymentMethod method;
  final bool selected;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '${method.title}. ${method.subtitle}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: motion(context, const Duration(milliseconds: 200)),
          padding: EdgeInsets.all(14 * s),
          decoration: BoxDecoration(
            color: selected ? RambaColors.greenTint : glassColor(0.72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? RambaColors.brandGreen : Colors.white,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42 * s,
                height: 42 * s,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14 * s),
                ),
                child: Icon(
                  method.icon,
                  size: 22 * s,
                  color: RambaColors.greenText,
                ),
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.title,
                      style: rambaText(
                        size: 14.5 * s,
                        color: RambaColors.strongText,
                        weight: 600,
                      ),
                    ),
                    Text(
                      method.subtitle,
                      style: rambaText(
                        size: 12 * s,
                        color: RambaColors.mutedText,
                        weight: 400,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: motion(context, const Duration(milliseconds: 180)),
                child: Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey(selected),
                  size: 24 * s,
                  color: selected
                      ? RambaColors.brandGreen
                      : const Color(0xFF9A9A9A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
