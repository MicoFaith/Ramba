import 'package:material_ui/material_ui.dart';

import '../models/auth_destination.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../theme/ramba_theme.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/line_icons.dart';
import 'forgot_password_screen.dart';
import 'otp_screen.dart';
import 'signup_screen.dart';

/// Login screen. Positions follow the approved design (313 x 656) and scale
/// with the screen width. People can sign in with an email or a phone number,
/// then confirm with a code.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const double _margin = AuthMetrics.margin;

  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  ContactMethod _method = ContactMethod.email;
  bool _hidePassword = true;
  bool _busy = false;
  String? _contactError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    void clearContact() {
      if (_contactError != null) setState(() => _contactError = null);
    }

    _email.addListener(clearContact);
    _phone.addListener(clearContact);
    _password.addListener(() {
      if (_passwordError != null) setState(() => _passwordError = null);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_busy) return;
    final isEmail = _method == ContactMethod.email;
    final contactError =
        isEmail ? Validators.email(_email.text) : Validators.phone(_phone.text);
    final passwordError = Validators.passwordPresent(_password.text);
    if (contactError != null || passwordError != null) {
      setState(() {
        _contactError = contactError;
        _passwordError = passwordError;
      });
      return;
    }

    final destination = isEmail
        ? AuthDestination.email(_email.text)
        : AuthDestination.phone(_phone.text);
    setState(() => _busy = true);
    try {
      await authService.startLogin(to: destination, password: _password.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _passwordError = e.message;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(
      rambaRoute(
        OtpScreen(purpose: OtpPurpose.login, destination: destination),
      ),
    );
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      rambaRoute(
        ForgotPasswordScreen(
          initialMethod: _method,
          initialEmail: _email.text,
          initialPhone: _phone.text,
        ),
      ),
    );
  }

  void _openSignup() {
    Navigator.of(context).push(rambaRoute(const SignupScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      builder: (s) => [
        Positioned(
          top: 172 * s,
          left: _margin * s,
          right: _margin * s,
          child: ContactMethodToggle(
            s: s,
            value: _method,
            onChanged: (method) => setState(() {
              _method = method;
              _contactError = null;
            }),
          ),
        ),
        Positioned(
          top: 210 * s,
          left: _margin * s,
          right: _margin * s,
          child: ContactFieldBlock(
            s: s,
            method: _method,
            emailController: _email,
            phoneController: _phone,
            errorText: _contactError,
            textInputAction: TextInputAction.next,
          ),
        ),
        Positioned(
          top: 294 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFieldBlock(
            s: s,
            label: 'Password',
            errorText: _passwordError,
            field: AuthField(
              s: s,
              controller: _password,
              hint: 'Enter your password',
              obscure: _hidePassword,
              iconType: LineIconType.lock,
              hasError: _passwordError != null,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _continue(),
              trailing: PasswordEye(
                s: s,
                hidden: _hidePassword,
                onTap: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
        ),
        Positioned(
          top: 374 * s,
          right: (_margin + 3) * s,
          child: GestureDetector(
            onTap: _openForgotPassword,
            child: Text(
              'Forgot password?',
              style: rambaText(
                family: RambaFonts.inter,
                size: 11 * s,
                weight: 500,
                color: RambaColors.brandGreen,
                height: 1.3,
              ),
            ),
          ),
        ),
        Positioned(
          top: 409 * s,
          left: _margin * s,
          right: _margin * s,
          height: AuthPrimaryButton.designHeight * s,
          child: AuthPrimaryButton(
            s: s,
            label: 'Continue',
            loading: _busy,
            onTap: _continue,
          ),
        ),
        Positioned(
          top: 472 * s,
          left: _margin * s,
          right: _margin * s,
          height: 14 * s,
          child: AuthOrDivider(s: s),
        ),
        Positioned(
          top: 511 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFooterLine(
            s: s,
            text: 'New to Ramba?',
            linkText: 'Create an account',
            onTap: _openSignup,
          ),
        ),
      ],
    );
  }
}
