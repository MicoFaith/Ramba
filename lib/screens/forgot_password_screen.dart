import 'package:material_ui/material_ui.dart';

import '../models/auth_destination.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import 'otp_screen.dart';

/// "Forgot password": asks for the email or phone number, then sends a code.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.initialMethod = ContactMethod.email,
    this.initialEmail = '',
    this.initialPhone = '',
  });

  /// What the person had typed on the login screen, so they do not retype it.
  final ContactMethod initialMethod;
  final String initialEmail;
  final String initialPhone;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const double _margin = AuthMetrics.margin;

  late final _email = TextEditingController(text: widget.initialEmail);
  late final _phone = TextEditingController(text: widget.initialPhone);
  late ContactMethod _method = widget.initialMethod;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email.addListener(_clearError);
    _phone.addListener(_clearError);
  }

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _send() async {
    if (_busy) return;
    final isEmail = _method == ContactMethod.email;
    final error =
        isEmail ? Validators.email(_email.text) : Validators.phone(_phone.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final destination = isEmail
        ? AuthDestination.email(_email.text)
        : AuthDestination.phone(_phone.text);
    setState(() => _busy = true);
    try {
      await authService.startPasswordReset(destination);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(
      rambaRoute(
        OtpScreen(purpose: OtpPurpose.resetPassword, destination: destination),
      ),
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
            title: 'Forgot password?',
            subtitle: 'Enter your email or phone number and we will send you '
                'a code to reset your password.',
          ),
        ),
        Positioned(
          top: 288 * s,
          left: _margin * s,
          right: _margin * s,
          child: ContactMethodToggle(
            s: s,
            value: _method,
            onChanged: (method) => setState(() {
              _method = method;
              _error = null;
            }),
          ),
        ),
        Positioned(
          top: 326 * s,
          left: _margin * s,
          right: _margin * s,
          child: ContactFieldBlock(
            s: s,
            method: _method,
            emailController: _email,
            phoneController: _phone,
            errorText: _error,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _send(),
          ),
        ),
        Positioned(
          top: 416 * s,
          left: _margin * s,
          right: _margin * s,
          height: AuthPrimaryButton.designHeight * s,
          child: AuthPrimaryButton(
            s: s,
            label: 'Send code',
            loading: _busy,
            onTap: _send,
          ),
        ),
        Positioned(
          top: 476 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFooterLine(
            s: s,
            text: 'Remembered it?',
            linkText: 'Log in',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}
