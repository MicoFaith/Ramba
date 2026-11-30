import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../services/order_service.dart';
import '../state/listings.dart';
import '../state/notifications.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../utils/validators.dart';
import '../widgets/product_widgets.dart' show ProductImage;
import '../widgets/ramba_button.dart';
import '../widgets/ramba_field.dart';
import '../widgets/shop_page.dart';
import 'order_detail_screen.dart';
import 'org_register_screen.dart';

/// Where an organisation claims a donated item. Only verified organisations
/// get the form. Everyone else is shown how to register.
class ClaimScreen extends StatefulWidget {
  const ClaimScreen({super.key, required this.product});

  final Product product;

  @override
  State<ClaimScreen> createState() => _ClaimScreenState();
}

class _ClaimScreenState extends State<ClaimScreen> {
  final _phone = TextEditingController();
  final _address = TextEditingController();
  bool _submitted = false;
  bool _claiming = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final phone = session.user?.phoneDigits ?? '';
    if (phone.isNotEmpty) _phone.text = phone;
  }

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  String? get _phoneError => Validators.phone(_phone.text);
  String? get _addressError =>
      _address.text.trim().length < 4 ? 'Enter where to deliver' : null;

  Future<void> _claim() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (_phoneError != null || _addressError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _claiming = true);
    try {
      final order = await orderService.claimDonation(
        listingId: widget.product.id,
        phone: _phone.text.trim(),
        address: _address.text.trim(),
      );
      if (!mounted) return;
      listings.refresh();
      notifications.load();
      Navigator.of(context).pushReplacement(
        rambaRoute<void>(OrderDetailScreen(order: order)),
      );
    } on OrderException catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _claiming = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    return ShopPage(
      title: 'Claim donation',
      builder: (context, s, width) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final org = session.user?.org;
          return ListView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(14 * s, 6 * s, 14 * s, 24 * s),
            children: [
              GlassCard(
                padding: EdgeInsets.all(12 * s),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 64 * s,
                        height: 64 * s,
                        child: ProductImage(product: product, scale: s * 0.6),
                      ),
                    ),
                    SizedBox(width: 12 * s),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: rambaText(
                              size: 14.5 * s,
                              color: RambaColors.strongText,
                              weight: 700,
                            ),
                          ),
                          Text(
                            'Given by ${product.sellerName}, ${product.district}',
                            style: rambaText(
                              size: 12.2 * s,
                              color: RambaColors.mutedText,
                              weight: 400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14 * s),
              if (org == null)
                _Gate(
                  scale: s,
                  icon: Icons.apartment_rounded,
                  title: 'Only organisations can claim donations',
                  text: 'Register your school, church, charity or clinic first. '
                      'It takes a minute.',
                  button: RambaButton(
                    label: 'Register my organisation',
                    onTap: () => Navigator.of(context).push(
                      rambaRoute<void>(const OrgRegisterScreen()),
                    ),
                  ),
                )
              else if (!org.verified)
                _Gate(
                  scale: s,
                  icon: Icons.hourglass_bottom_rounded,
                  title: '${org.name} is waiting for approval',
                  text: 'Ramba checks every organisation before it can claim '
                      'donations. Come back once it is approved.',
                )
              else ...[
                Padding(
                  padding: EdgeInsets.only(left: 2 * s, bottom: 10 * s),
                  child: Text(
                    'Claiming for ${org.name}',
                    style: rambaText(
                      size: 14 * s,
                      color: RambaColors.strongText,
                      weight: 700,
                    ),
                  ),
                ),
                RambaField(
                  label: 'Contact phone',
                  hint: '7XX XXX XXX',
                  prefix: '+250',
                  controller: _phone,
                  scale: s,
                  error: _submitted ? _phoneError : null,
                  keyboardType: TextInputType.phone,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 10,
                  onChanged: () => setState(() {}),
                ),
                SizedBox(height: 12 * s),
                RambaField(
                  label: 'Delivery address',
                  hint: 'Where should it be delivered?',
                  controller: _address,
                  scale: s,
                  error: _submitted ? _addressError : null,
                  keyboardType: TextInputType.streetAddress,
                  capitalization: TextCapitalization.sentences,
                  onChanged: () => setState(() {}),
                ),
                SizedBox(height: 14 * s),
                if (_error != null) ...[
                  ErrorBox(_error!, scale: s),
                  SizedBox(height: 12 * s),
                ],
                RambaButton(
                  label: _claiming ? 'Claiming' : 'Claim for free',
                  icon: _claiming ? null : Icons.volunteer_activism_outlined,
                  loading: _claiming,
                  onTap: _claim,
                ),
                SizedBox(height: 10 * s),
                Text(
                  'Nothing to pay. The giver or Ramba delivers it to you.',
                  textAlign: TextAlign.center,
                  style: rambaText(
                    size: 12 * s,
                    color: RambaColors.mutedText,
                    weight: 400,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Gate extends StatelessWidget {
  const _Gate({
    required this.scale,
    required this.icon,
    required this.title,
    required this.text,
    this.button,
  });

  final double scale;
  final IconData icon;
  final String title;
  final String text;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return GlassCard(
      padding: EdgeInsets.all(18 * s),
      child: Column(
        children: [
          Container(
            width: 64 * s,
            height: 64 * s,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: RambaColors.greenTint,
            ),
            child: Icon(icon, size: 30 * s, color: RambaColors.greenText),
          ),
          SizedBox(height: 14 * s),
          Text(
            title,
            textAlign: TextAlign.center,
            style: rambaText(
              size: 16 * s,
              color: RambaColors.strongText,
              weight: 700,
            ),
          ),
          SizedBox(height: 6 * s),
          Text(
            text,
            textAlign: TextAlign.center,
            style: rambaText(
              size: 13 * s,
              color: RambaColors.mutedText,
              weight: 400,
              height: 1.45,
            ),
          ),
          if (button != null) ...[SizedBox(height: 16 * s), button!],
        ],
      ),
    );
  }
}
