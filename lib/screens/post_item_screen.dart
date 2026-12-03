import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../services/api_client.dart';
import '../services/market_service.dart';
import '../state/listings.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../widgets/home_widgets.dart' show glassColor;
import '../widgets/ramba_button.dart';
import '../widgets/ramba_field.dart';
import '../widgets/shop_page.dart';
import '../utils/validators.dart';

/// Lets someone put an item on Ramba to sell, rent out or give away. Each item
/// is for one of these only.
class PostItemScreen extends StatefulWidget {
  const PostItemScreen({super.key, this.pickPhoto});

  /// Replaced in tests, so no photo library is needed.
  final Future<Uint8List?> Function()? pickPhoto;

  /// Set in widget tests so tapping "Add photo" does not open the gallery.
  @visibleForTesting
  static Future<Uint8List?> Function()? testPickPhoto;

  @override
  State<PostItemScreen> createState() => _PostItemScreenState();
}

class _Photo {
  _Photo(this.bytes);

  final Uint8List bytes;
  String? path;
  bool failed = false;
}

class _PostItemScreenState extends State<PostItemScreen> {
  static const _conditions = <(String, String)>[
    ('new', 'New'),
    ('like_new', 'Like new'),
    ('good', 'Good'),
    ('fair', 'Fair'),
  ];

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _rent = TextEditingController();
  final _district = TextEditingController();
  final _pickup = TextEditingController();
  final _payout = TextEditingController();

  /// What this item is for. Each item has exactly one purpose.
  ListingKind _kind = ListingKind.sale;
  ProductCategory _category = ProductCategory.livingRoom;
  String _condition = 'good';
  bool _byRamba = true;
  int _quantity = 1;
  final List<_Photo> _photos = [];
  bool _submitted = false;
  bool _posting = false;
  String? _error;

  /// The fair price range for the current choices, once loaded.
  PriceGuide? _guide;
  int _guideRequest = 0;


  bool get _donate => _kind == ListingKind.donate;
  bool get _renting => _kind == ListingKind.rent;
  bool get _needsPayout => !_donate && session.user?.payoutPhone == null;

  @override
  void initState() {
    super.initState();
    final phone = session.user?.phoneDigits ?? '';
    if (phone.isNotEmpty) _payout.text = phone;
    _loadGuide();
  }

  /// Asks the server what is a fair price for this kind of item.
  Future<void> _loadGuide() async {
    final request = ++_guideRequest;
    if (_donate) {
      setState(() => _guide = null);
      return;
    }
    final guide = await marketService.priceGuide(
      kind: _kind,
      category: _category,
      condition: _condition,
    );
    if (!mounted || request != _guideRequest) return;
    setState(() => _guide = guide);
  }

  void _choose({ListingKind? kind, ProductCategory? category, String? condition}) {
    setState(() {
      _kind = kind ?? _kind;
      _category = category ?? _category;
      _condition = condition ?? _condition;
      _error = null;
    });
    _loadGuide();
  }

  void _rentChanged() => setState(() {});

  /// Renters pay a refundable deposit. Ramba sets it, so sellers do not have to.
  String get _depositLine {
    final perDay = _amount(_rent);
    final base = 'Ramba adds a refundable deposit for the renter and gives it '
        'back when the item returns.';
    if (perDay <= 0) return base;
    final deposit = _guide?.suggestedDeposit(perDay) ?? perDay * 8;
    return 'Renters also pay a deposit of ${formatFrw(deposit)}. Ramba holds '
        'it and gives it back when the item returns.';
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _description,
      _price,
      _rent,
      _district,
      _pickup,
      _payout,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int _amount(TextEditingController c) =>
      int.tryParse(c.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  String? get _titleError =>
      _title.text.trim().length < 3 ? 'Give it a short name' : null;
  String? get _descriptionError => _description.text.trim().length < 10
      ? 'Describe it in a sentence or two'
      : null;
  /// "Ramba keeps 5%. You receive about FRW 95,000." for the typed price.
  String _earningsLine(int price, {String suffix = ''}) {
    final guide = _guide;
    final percent = guide?.feePercent ?? 5;
    if (price <= 0) {
      return 'Ramba keeps $percent% after delivery. You receive the rest by '
          'MTN MoMo. Buyers pay Ramba first, so you are safe from non-payers.';
    }
    final net = guide?.sellerReceives(price) ??
        price - (price * percent / 100).round();
    return 'Ramba keeps $percent%. You receive about ${formatFrw(net)}'
        '$suffix, sent to your MTN MoMo after delivery.';
  }

  /// Checks one price against the fair range. Without the guide the server checks it.
  String? _rangeError(int value, {required String unit}) {
    if (value <= 0) return 'Enter a price';
    final guide = _guide;
    if (guide == null) return null;
    if (value < guide.minFrw) {
      return 'Enter at least ${formatFrw(guide.minFrw)}$unit';
    }
    if (value > guide.maxFrw) {
      return 'Too high. The most allowed is ${formatFrw(guide.maxFrw)}$unit';
    }
    return null;
  }

  String? get _priceError =>
      _kind == ListingKind.sale ? _rangeError(_amount(_price), unit: '') : null;
  String? get _rentError =>
      _renting ? _rangeError(_amount(_rent), unit: ' a day') : null;
  String? get _districtError =>
      _district.text.trim().length < 2 ? 'Enter the district' : null;
  String? get _pickupError => _pickup.text.trim().length < 4
      ? 'Enter where it can be collected'
      : null;
  String? get _payoutError {
    if (!_needsPayout) return null;
    final basic = Validators.phone(_payout.text);
    if (basic != null) return basic;
    final digits = _payout.text.replaceAll(RegExp(r'\D'), '');
    final national = digits.startsWith('0') ? digits.substring(1) : digits;
    return national.startsWith('78') || national.startsWith('79')
        ? null
        : 'Use an MTN number (078 or 079)';
  }

  bool get _uploading => _photos.any((p) => p.path == null && !p.failed);

  Future<void> _addPhoto() async {
    if (_photos.length >= 4) return;
    Uint8List? bytes;
    try {
      bytes = await (widget.pickPhoto?.call() ??
          PostItemScreen.testPickPhoto?.call() ??
          _pickFromLibrary());
    } on Object {
      if (mounted) setState(() => _error = 'We could not open your photos.');
      return;
    }
    if (bytes == null || !mounted) return;
    final photo = _Photo(bytes);
    setState(() {
      _photos.add(photo);
      _error = null;
    });
    try {
      photo.path = await marketService.uploadPhoto(bytes);
    } on ApiException catch (e) {
      photo.failed = true;
      if (mounted) setState(() => _error = e.message);
    } on Object {
      photo.failed = true;
    }
    if (mounted) setState(() {});
  }

  Future<Uint8List?> _pickFromLibrary() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 80,
    );
    return file?.readAsBytes();
  }

  Future<void> _post() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (_titleError != null ||
        _descriptionError != null ||
        _priceError != null ||
        _rentError != null ||
        _districtError != null ||
        _pickupError != null ||
        _payoutError != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    if (_uploading) {
      setState(() => _error = 'Wait for your photos to finish uploading.');
      return;
    }
    final readyPhotos = [
      for (final p in _photos)
        if (p.path != null) p.path!,
    ];
    if (readyPhotos.isEmpty) {
      HapticFeedback.mediumImpact();
      setState(() => _error = 'Add at least one photo so buyers can see the item.');
      return;
    }
    setState(() => _posting = true);
    try {
      await marketService.createListing(
        NewListing(
          kind: _kind,
          title: _title.text.trim(),
          description: _description.text.trim(),
          category: _category,
          condition: _condition,
          deliveryByRamba: _byRamba,
          district: _district.text.trim(),
          pickupAddress: _pickup.text.trim(),
          priceFrw: _kind == ListingKind.sale ? _amount(_price) : 0,
          rentPerDayFrw: _renting ? _amount(_rent) : 0,
          depositFrw: 0, // Ramba sets the deposit
          quantity: _quantity,
          photos: readyPhotos,
          payoutPhone: _needsPayout ? _payout.text.trim() : null,
        ),
      );
      final user = session.user;
      if (_needsPayout && user != null) {
        final digits = _payout.text.replaceAll(RegExp(r'\D'), '');
        final national = digits.startsWith('0') ? digits.substring(1) : digits;
        session.updateUser(user.copyWith(payoutPhone: '+250$national'));
      }
      listings.refresh();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _posting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'Post an item',
      bottom: BottomBar(
        child: SafeArea(
          top: false,
          child: RambaButton(
            label: _posting ? 'Posting' : 'Post item',
            icon: _posting ? null : Icons.check_rounded,
            loading: _posting,
            onTap: _post,
          ),
        ),
      ),
      builder: (context, s, width) => ListView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(14 * s, 6 * s, 14 * s, 24 * s),
        children: [
          _Label('What is this item for?', s),
          ChoiceChips<ListingKind>(
            options: const [
              (ListingKind.sale, 'Sell it'),
              (ListingKind.rent, 'Rent it out'),
              (ListingKind.donate, 'Give it away'),
            ],
            selected: _kind,
            onChanged: (value) => _choose(kind: value),
            scale: s,
          ),
          SizedBox(height: 8 * s),
          _Hint(
            switch (_kind) {
              ListingKind.sale =>
                'One buyer pays for it and keeps it. Ramba holds the money '
                    'until it arrives.',
              ListingKind.rent =>
                'People rent it by the day and return it. Ramba holds a '
                    'refundable deposit.',
              ListingKind.donate =>
                'Donations are free. Only registered organisations (schools, '
                    'churches, charities) can claim them.',
            },
            s,
          ),
          SizedBox(height: 18 * s),
          _Label('Photos (at least 1, up to 4)', s),
          SizedBox(
            height: 84 * s,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < _photos.length; i++)
                  _PhotoTile(
                    photo: _photos[i],
                    scale: s,
                    onRemove: () => setState(() => _photos.removeAt(i)),
                  ),
                if (_photos.length < 4)
                  _AddPhotoTile(scale: s, onTap: _addPhoto),
              ],
            ),
          ),
          if (_submitted &&
              _photos.where((p) => p.path != null).isEmpty) ...[
            SizedBox(height: 6 * s),
            Text(
              'Add at least one photo so buyers can see the item.',
              style: rambaText(
                size: 12 * s,
                color: const Color(0xFFB42318),
                weight: 500,
              ),
            ),
          ],
          SizedBox(height: 18 * s),
          RambaField(
            label: 'Name of the item',
            hint: 'e.g. Oak dining table',
            controller: _title,
            scale: s,
            error: _submitted ? _titleError : null,
            capitalization: TextCapitalization.sentences,
            maxLength: 80,
            onChanged: () => setState(() {}),
          ),
          SizedBox(height: 12 * s),
          RambaField(
            label: 'Description',
            hint: 'Size, material, any marks or damage',
            controller: _description,
            scale: s,
            error: _submitted ? _descriptionError : null,
            capitalization: TextCapitalization.sentences,
            maxLines: 4,
            maxLength: 1000,
            onChanged: () => setState(() {}),
          ),
          SizedBox(height: 14 * s),
          _Label('Category', s),
          ChoiceChips<ProductCategory>(
            options: [for (final c in ProductCategory.values) (c, c.label)],
            selected: _category,
            onChanged: (value) => _choose(category: value),
            scale: s,
          ),
          SizedBox(height: 14 * s),
          _Label('Condition', s),
          ChoiceChips<String>(
            options: _conditions,
            selected: _condition,
            onChanged: (value) => _choose(condition: value),
            scale: s,
          ),
          if (!_donate) ...[
            SizedBox(height: 18 * s),
            _Label(_renting ? 'Rental price' : 'Price', s),
            _PriceGuideCard(guide: _guide, renting: _renting, scale: s),
            SizedBox(height: 10 * s),
            if (_renting) ...[
              RambaField(
                label: 'Price to rent, per day (FRW)',
                hint: 'e.g. 5000',
                controller: _rent,
                scale: s,
                error: _submitted ? _rentError : null,
                keyboardType: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 8,
                onChanged: _rentChanged,
              ),
              SizedBox(height: 8 * s),
              _Hint(
                _earningsLine(
                  _amount(_rent),
                  suffix: ' for each day rented',
                ),
                s,
              ),
              SizedBox(height: 6 * s),
              _Hint(_depositLine, s),
            ] else ...[
              RambaField(
                label: 'Price (FRW)',
                hint: 'e.g. 100000',
                controller: _price,
                scale: s,
                error: _submitted ? _priceError : null,
                keyboardType: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 9,
                onChanged: () => setState(() {}),
              ),
              SizedBox(height: 8 * s),
              _Hint(_earningsLine(_amount(_price)), s),
            ],
          ],
          SizedBox(height: 14 * s),
          Row(
            children: [
              Expanded(
                child: Text(
                  'How many do you have?',
                  style: rambaText(
                    size: 13.5 * s,
                    color: RambaColors.strongText,
                    weight: 600,
                  ),
                ),
              ),
              QuantityStepper(
                quantity: _quantity,
                max: 99,
                productName: 'quantity',
                onChanged: (value) => setState(() => _quantity = value),
              ),
            ],
          ),
          SizedBox(height: 18 * s),
          _Label('Delivery', s),
          ChoiceChips<bool>(
            options: const [
              (true, 'Ramba delivers'),
              (false, 'I deliver it'),
            ],
            selected: _byRamba,
            onChanged: (value) => setState(() => _byRamba = value),
            scale: s,
          ),
          SizedBox(height: 8 * s),
          _Hint(
            _byRamba
                ? 'Ramba collects it from you and delivers it. The buyer never '
                    'sees your address.'
                : 'You deliver it yourself. We share the buyer\'s phone and '
                    'address with you once you accept the order.',
            s,
          ),
          SizedBox(height: 14 * s),
          RambaField(
            label: 'District',
            hint: 'e.g. Gasabo',
            controller: _district,
            scale: s,
            error: _submitted ? _districtError : null,
            capitalization: TextCapitalization.words,
            maxLength: 40,
            onChanged: () => setState(() {}),
          ),
          SizedBox(height: 12 * s),
          RambaField(
            label: 'Pick-up address (private)',
            hint: 'Where the item is, e.g. KG 9 Ave 12, Kimironko',
            controller: _pickup,
            scale: s,
            error: _submitted ? _pickupError : null,
            capitalization: TextCapitalization.sentences,
            maxLength: 200,
            onChanged: () => setState(() {}),
          ),
          if (_needsPayout) ...[
            SizedBox(height: 12 * s),
            RambaField(
              label: 'MTN number for your money',
              hint: '7XX XXX XXX',
              prefix: '+250',
              controller: _payout,
              scale: s,
              error: _submitted ? _payoutError : null,
              keyboardType: TextInputType.phone,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              onChanged: () => setState(() {}),
            ),
          ],
          if (_error != null) ...[
            SizedBox(height: 14 * s),
            ErrorBox(_error!, scale: s),
          ],
        ],
      ),
    );
  }
}

/// Shows the usual price for this kind of item, so sellers set a fair one.
class _PriceGuideCard extends StatelessWidget {
  const _PriceGuideCard({
    required this.guide,
    required this.renting,
    required this.scale,
  });

  final PriceGuide? guide;
  final bool renting;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final g = guide;
    final text = g == null
        ? 'Loading the usual price for this kind of item...'
        : 'Usual price: ${formatFrw(g.suggestedMinFrw)} to '
            '${formatFrw(g.suggestedMaxFrw)}${renting ? ' a day' : ''}. '
            'Fair prices sell faster.';
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12 * s),
      decoration: BoxDecoration(
        color: RambaColors.greenTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            size: 18 * s,
            color: RambaColors.greenText,
          ),
          SizedBox(width: 8 * s),
          Expanded(
            child: Text(
              text,
              style: rambaText(
                size: 12.6 * s,
                color: RambaColors.greenText,
                weight: 500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.s);

  final String text;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 2 * s, bottom: 8 * s),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: rambaText(
            size: 14 * s,
            color: RambaColors.strongText,
            weight: 700,
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, this.s);

  final String text;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 2 * s),
      child: Text(
        text,
        style: rambaText(
          size: 12 * s,
          color: RambaColors.mutedText,
          weight: 400,
          height: 1.4,
        ),
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.scale, required this.onTap});

  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      button: true,
      label: 'Add a photo',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 84 * s,
          height: 84 * s,
          decoration: BoxDecoration(
            color: glassColor(0.8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RambaColors.brandGreen, width: 1.4),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_a_photo_outlined,
                size: 24 * s,
                color: RambaColors.greenText,
              ),
              SizedBox(height: 4 * s),
              Text(
                'Add photo',
                style: rambaText(
                  size: 11 * s,
                  color: RambaColors.greenText,
                  weight: 600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.scale,
    required this.onRemove,
  });

  final _Photo photo;
  final double scale;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final busy = photo.path == null && !photo.failed;
    return Padding(
      padding: EdgeInsets.only(right: 10 * s),
      child: SizedBox(
        width: 84 * s,
        height: 84 * s,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(photo.bytes, fit: BoxFit.cover),
            ),
            if (busy)
              ColoredBox(
                color: Colors.white.withValues(alpha: 0.6),
                child: const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: RambaColors.brandGreen,
                    ),
                  ),
                ),
              ),
            if (photo.failed)
              ColoredBox(
                color: Colors.white.withValues(alpha: 0.7),
                child: const Center(
                  child: Icon(
                    Icons.error_outline_rounded,
                    color: RambaColors.error,
                  ),
                ),
              ),
            Positioned(
              top: -4,
              right: -4,
              child: Semantics(
                button: true,
                label: 'Remove photo',
                excludeSemantics: true,
                onTap: onRemove,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Color(0x33000000), blurRadius: 4),
                      ],
                    ),
                    child: const Icon(Icons.close_rounded, size: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
