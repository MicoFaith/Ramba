import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../models/auth_destination.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../theme/ramba_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/otp_input.dart';
import 'reset_password_screen.dart';
import 'success_screen.dart';

/// Asks for the 6-digit code sent to an email or phone number. One screen
/// serves all three flows: [OtpPurpose.login], [OtpPurpose.signup] and
/// [OtpPurpose.resetPassword].
class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.purpose,
    required this.destination,
  });

  final OtpPurpose purpose;
  final AuthDestination destination;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const double _margin = AuthMetrics.margin;
  static const int _resendSeconds = 30;

  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _secondsLeft = _resendSeconds;
  bool _verifying = false;
  String? _error;
  String? _info;
  int _shakes = 0;

  AuthDestination get _to => widget.destination;

  @override
  void initState() {
    super.initState();
    _code.addListener(() {
      // Clear the error as soon as the person starts typing again.
      if (_error != null && _code.text.isNotEmpty) {
        setState(() => _error = null);
      }
    });
    // The code was already sent by the screen before this one.
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, _resendSeconds));
      if (_secondsLeft == 0) timer.cancel();
    });
  }

  String get _title {
    final noun = _to.noun;
    return switch (widget.purpose) {
      OtpPurpose.login => 'Verify it\'s you',
      OtpPurpose.signup => 'Verify your $noun',
      OtpPurpose.resetPassword => 'Check your $noun',
    };
  }

  Future<void> _verify([String? completed]) async {
    if (_verifying) return;
    final code = completed ?? _code.text;
    if (code.length < 6) {
      setState(() {
        _error = 'Enter the 6-digit code';
        _shakes++;
      });
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
      _info = null;
    });

    var correct = false;
    try {
      correct = await authService.verifyCode(_to, widget.purpose, code);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = e is ApiException ? e.message : 'Something went wrong. Try again.';
        _shakes++;
      });
      return;
    }
    if (!mounted) return;

    if (!correct) {
      setState(() {
        _verifying = false;
        _error = 'That code is incorrect. Try again.';
        _shakes++;
      });
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      _code.clear();
      _focus.requestFocus();
      return;
    }

    setState(() => _verifying = false);
    _focus.unfocus();
    switch (widget.purpose) {
      case OtpPurpose.login:
        // Keep AuthGate as the root so logout can return to LoginScreen.
        Navigator.of(context).pushAndRemoveUntil(
          rambaRoute(const SuccessScreen(kind: SuccessKind.loggedIn)),
          (route) => route.isFirst,
        );
      case OtpPurpose.signup:
        Navigator.of(context).pushAndRemoveUntil(
          rambaRoute(const SuccessScreen(kind: SuccessKind.accountCreated)),
          (route) => route.isFirst,
        );
      case OtpPurpose.resetPassword:
        Navigator.of(context).pushReplacement(
          rambaRoute(ResetPasswordScreen(destination: _to)),
        );
    }
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0 || _verifying) return;
    _code.clear();
    setState(() {
      _error = null;
      _info = 'A new code is on its way.';
    });
    _startTimer();
    try {
      await authService.resendCode(_to, widget.purpose);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _info = null;
        _error =
            e is ApiException ? e.message : 'Could not send a new code. Try again.';
      });
    }
    if (mounted) _focus.requestFocus();
  }

  String get _countdown {
    final seconds = _secondsLeft.toString().padLeft(2, '0');
    return '0:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final changeWord = _to.isEmail ? 'email' : 'number';

    return AuthScaffold(
      builder: (s) => [
        Positioned(
          top: 186 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthTitle(
            s: s,
            title: _title,
            subtitle: 'Enter the 6-digit code we sent to',
            highlight: _to.masked,
          ),
        ),
        Positioned(
          top: 292 * s,
          left: _margin * s,
          right: _margin * s,
          child: OtpInput(
            s: s,
            controller: _code,
            focusNode: _focus,
            hasError: _error != null,
            shakeCount: _shakes,
            onCompleted: _verify,
          ),
        ),
        Positioned(
          top: 350 * s,
          left: _margin * s,
          right: _margin * s,
          height: 16 * s,
          child: _MessageLine(
            s: s,
            error: _error,
            info: _info,
            isEmail: _to.isEmail,
          ),
        ),
        Positioned(
          top: 376 * s,
          left: _margin * s,
          right: _margin * s,
          height: AuthPrimaryButton.designHeight * s,
          child: AuthPrimaryButton(
            s: s,
            label: 'Verify',
            loading: _verifying,
            onTap: _verify,
          ),
        ),
        Positioned(
          top: 432 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFooterLine(
            s: s,
            text: 'Didn\'t get the code?',
            linkText: _secondsLeft > 0 ? 'Resend in $_countdown' : 'Resend code',
            onTap: _secondsLeft > 0 ? null : _resend,
          ),
        ),
        Positioned(
          top: 464 * s,
          left: _margin * s,
          right: _margin * s,
          child: AuthFooterLine(
            s: s,
            text: 'Wrong $changeWord?',
            linkText: 'Change $changeWord',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}

/// One line under the code boxes: an error, a confirmation, or (in debug
/// builds only) a reminder of the demo code.
class _MessageLine extends StatelessWidget {
  const _MessageLine({
    required this.s,
    required this.isEmail,
    this.error,
    this.info,
  });

  final double s;
  final bool isEmail;
  final String? error;
  final String? info;

  @override
  Widget build(BuildContext context) {
    String? text;
    Color color = RambaColors.placeholder;
    if (error != null) {
      text = error;
      color = RambaColors.error;
    } else if (info != null) {
      text = info;
      color = RambaColors.brandGreen;
    } else if (kDebugMode && authService.codeHint != null) {
      text = authService.codeHint;
    } else if (isEmail) {
      text = 'Can\'t find it? Check your spam folder.';
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: text == null
          ? const SizedBox.shrink(key: ValueKey('none'))
          : Text(
              text,
              key: ValueKey(text),
              textAlign: TextAlign.center,
              style: rambaText(
                family: RambaFonts.inter,
                size: 11 * s,
                weight: 450,
                color: color,
                height: 1.3,
              ),
            ),
    );
  }
}
