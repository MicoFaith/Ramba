import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/success_check.dart';
import 'home_shell.dart';

/// What the success screen is celebrating.
enum SuccessKind { loggedIn, accountCreated, passwordReset }

/// Final screen of the login, signup and password reset flows.
class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key, required this.kind});

  final SuccessKind kind;

  static const double _margin = AuthMetrics.margin;

  String get _title => switch (kind) {
        SuccessKind.loggedIn => 'Welcome back',
        SuccessKind.accountCreated => 'Account verified',
        SuccessKind.passwordReset => 'Password updated',
      };

  String get _message => switch (kind) {
        SuccessKind.loggedIn => 'You are signed in to Ramba.',
        SuccessKind.accountCreated =>
          'Your Ramba account is ready. Start finding furniture and '
              'equipment to reuse.',
        SuccessKind.passwordReset =>
          'Your password has been changed. You can now log in with it.',
      };

  String get _button => switch (kind) {
        SuccessKind.passwordReset => 'Back to log in',
        _ => 'Continue',
      };

  void _onButton(BuildContext context) {
    if (kind == SuccessKind.passwordReset) {
      // The login screen is the first screen of the app.
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    // Login and signup lead to the app. Earlier screens are removed so the
    // back button does not return to the OTP code.
    Navigator.of(context).pushAndRemoveUntil(
      rambaRoute<void>(const HomeShell()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      builder: (s) => [
        Positioned(
          top: 188 * s,
          left: 0,
          right: 0,
          child: Center(child: SuccessCheck(size: 96 * s)),
        ),
        Positioned(
          top: 296 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthTitle(s: s, title: _title, subtitle: _message),
        ),
        Positioned(
          top: 408 * s,
          left: _margin * s,
          right: _margin * s,
          height: AuthPrimaryButton.designHeight * s,
          child: AuthPrimaryButton(
            s: s,
            label: _button,
            onTap: () => _onButton(context),
          ),
        ),
      ],
    );
  }
}
