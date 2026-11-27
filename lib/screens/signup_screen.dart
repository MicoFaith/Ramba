import 'package:material_ui/material_ui.dart';

import '../models/auth_destination.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/line_icons.dart';
import 'otp_screen.dart';

/// Signup screen. Same look as the login screen, with a full name field and
/// the choice of signing up with an email or a phone number. A code is sent to
/// that email or phone number to confirm it.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const double _margin = AuthMetrics.margin;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  ContactMethod _method = ContactMethod.email;
  bool _hidePassword = true;
  bool _busy = false;
  String? _nameError;
  String? _contactError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _name.addListener(() {
      if (_nameError != null) setState(() => _nameError = null);
    });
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
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (_busy) return;
    final isEmail = _method == ContactMethod.email;
    final nameError = Validators.name(_name.text);
    final contactError =
        isEmail ? Validators.email(_email.text) : Validators.phone(_phone.text);
    final passwordError = Validators.newPassword(_password.text);
    if (nameError != null || contactError != null || passwordError != null) {
      setState(() {
        _nameError = nameError;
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
      await authService.startSignup(
        name: _name.text,
        to: destination,
        password: _password.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _contactError = e.message;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(
      rambaRoute(
        OtpScreen(purpose: OtpPurpose.signup, destination: destination),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      designHeight: 724,
      builder: (s) => [
        Positioned(
          top: 196 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFieldBlock(
            s: s,
            label: 'Full name',
            errorText: _nameError,
            field: AuthField(
              s: s,
              controller: _name,
              hint: 'Enter your full name',
              iconType: LineIconType.person,
              hasError: _nameError != null,
              keyboardType: TextInputType.name,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
            ),
          ),
        ),
        Positioned(
          top: 276 * s,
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
          top: 314 * s,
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
          top: 394 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFieldBlock(
            s: s,
            label: 'Password',
            errorText: _passwordError,
            field: AuthField(
              s: s,
              controller: _password,
              hint: 'Create a password',
              obscure: _hidePassword,
              iconType: LineIconType.lock,
              hasError: _passwordError != null,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _createAccount(),
              trailing: PasswordEye(
                s: s,
                hidden: _hidePassword,
                onTap: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
        ),
        Positioned(
          top: 488 * s,
          left: _margin * s,
          right: _margin * s,
          height: AuthPrimaryButton.designHeight * s,
          child: AuthPrimaryButton(
            s: s,
            label: 'Create account',
            loading: _busy,
            onTap: _createAccount,
          ),
        ),
        Positioned(
          top: 551 * s,
          left: _margin * s,
          right: _margin * s,
          height: 14 * s,
          child: AuthOrDivider(s: s),
        ),
        Positioned(
          top: 590 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFooterLine(
            s: s,
            text: 'Already have an account?',
            linkText: 'Log in',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}
