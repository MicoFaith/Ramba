import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import '../services/market_service.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../widgets/ramba_button.dart';
import '../widgets/ramba_field.dart';
import '../widgets/shop_page.dart';

/// Registers the signed-in account as an organisation, which lets it claim
/// donated items.
class OrgRegisterScreen extends StatefulWidget {
  const OrgRegisterScreen({super.key});

  @override
  State<OrgRegisterScreen> createState() => _OrgRegisterScreenState();
}

class _OrgRegisterScreenState extends State<OrgRegisterScreen> {
  static const _kinds = <(String, String)>[
    ('school', 'School'),
    ('church', 'Church'),
    ('ngo', 'Charity / NGO'),
    ('hospital', 'Clinic / hospital'),
    ('other', 'Other'),
  ];

  final _name = TextEditingController();
  final _number = TextEditingController();
  String _kind = 'school';
  bool _submitted = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? 'Enter the name of your organisation' : null;

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (_nameError != null) return;
    setState(() => _saving = true);
    try {
      final result = await marketService.registerOrganisation(
        name: _name.text.trim(),
        kind: _kind,
        registrationNumber: _number.text.trim(),
      );
      final user = session.user;
      if (user != null) {
        session.updateUser(
          user.copyWith(
            org: OrgInfo(
              name: result.name,
              kind: result.kind,
              verified: result.verified,
            ),
          ),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'My organisation',
      bottom: BottomBar(
        child: SafeArea(
          top: false,
          child: RambaButton(
            label: _saving ? 'Saving' : 'Register organisation',
            loading: _saving,
            onTap: _save,
          ),
        ),
      ),
      builder: (context, s, width) => ListView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(14 * s, 6 * s, 14 * s, 24 * s),
        children: [
          Text(
            'Registered organisations can claim donated furniture and '
            'equipment for free. Ramba checks each one before it can claim.',
            style: rambaText(
              size: 13.5 * s,
              color: RambaColors.mutedText,
              weight: 400,
              height: 1.45,
            ),
          ),
          SizedBox(height: 16 * s),
          RambaField(
            label: 'Organisation name',
            hint: 'e.g. GS Kicukiro',
            controller: _name,
            scale: s,
            error: _submitted ? _nameError : null,
            capitalization: TextCapitalization.words,
            maxLength: 80,
            onChanged: () => setState(() {}),
          ),
          SizedBox(height: 14 * s),
          Padding(
            padding: EdgeInsets.only(left: 2 * s, bottom: 8 * s),
            child: Text(
              'Type',
              style: rambaText(
                size: 12.6 * s,
                color: RambaColors.label,
                weight: 600,
              ),
            ),
          ),
          ChoiceChips<String>(
            options: _kinds,
            selected: _kind,
            onChanged: (value) => setState(() => _kind = value),
            scale: s,
          ),
          SizedBox(height: 14 * s),
          RambaField(
            label: 'Registration number (optional)',
            hint: 'Helps us approve you faster',
            controller: _number,
            scale: s,
            maxLength: 40,
          ),
          if (_error != null) ...[
            SizedBox(height: 14 * s),
            ErrorBox(_error!, scale: s),
          ],
        ],
      ),
    );
  }
}
