import 'package:material_ui/material_ui.dart';

import '../models/auth_destination.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/line_icons.dart';
import 'success_screen.dart';

/// Last step of "forgot password": choose a new password after the code was
/// verified.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.destination});

  final AuthDestination destination;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static const double _margin = AuthMetrics.margin;

  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _saving = false;
  String? _passwordError;
  String? _confirmError;

  @override
  void initState() {
    super.initState();
    _password.addListener(() {
      if (_passwordError != null) setState(() => _passwordError = null);
    });
    _confirm.addListener(() {
      if (_confirmError != null) setState(() => _confirmError = null);
    });
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final passwordError = Validators.newPassword(_password.text);
    final confirmError =
        Validators.passwordsMatch(_password.text, _confirm.text);
    if (passwordError != null || confirmError != null) {
      setState(() {
        _passwordError = passwordError;
        _confirmError = confirmError;
      });
      return;
    }

    setState(() => _saving = true);
    try {
      await authService.resetPassword(widget.destination, _password.text);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _passwordError = e is ApiException ? e.message : 'Something went wrong';
      });
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    // Keep only the login screen underneath.
    Navigator.of(context).pushAndRemoveUntil(
      rambaRoute(const SuccessScreen(kind: SuccessKind.passwordReset)),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      builder: (s) => [
        Positioned(
          top: 186 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthTitle(
            s: s,
            title: 'Create new password',
            subtitle: 'Choose a new password for your account. Use at least '
                '${Validators.minPasswordLength} characters.',
          ),
        ),
        Positioned(
          top: 276 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFieldBlock(
            s: s,
            label: 'New password',
            errorText: _passwordError,
            field: AuthField(
              s: s,
              controller: _password,
              hint: 'Create a new password',
              obscure: _hidePassword,
              iconType: LineIconType.lock,
              hasError: _passwordError != null,
              textInputAction: TextInputAction.next,
              trailing: PasswordEye(
                s: s,
                hidden: _hidePassword,
                onTap: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
        ),
        Positioned(
          top: 354 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFieldBlock(
            s: s,
            label: 'Confirm password',
            errorText: _confirmError,
            field: AuthField(
              s: s,
              controller: _confirm,
              hint: 'Repeat your new password',
              obscure: _hideConfirm,
              iconType: LineIconType.lock,
              hasError: _confirmError != null,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              trailing: PasswordEye(
                s: s,
                hidden: _hideConfirm,
                onTap: () => setState(() => _hideConfirm = !_hideConfirm),
              ),
            ),
          ),
        ),
        Positioned(
          top: 448 * s,
          left: _margin * s,
          right: _margin * s,
          height: AuthPrimaryButton.designHeight * s,
          child: AuthPrimaryButton(
            s: s,
            label: 'Update password',
            loading: _saving,
            onTap: _submit,
          ),
        ),
      ],
    );
  }
}
