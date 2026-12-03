import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show
        AnimatedContainer,
        BoxDecoration,
        Color,
        EditableText,
        SizedBox,
        Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:ramba/main.dart';
import 'package:ramba/models/auth_destination.dart';
import 'package:ramba/screens/home_shell.dart';
import 'package:ramba/screens/forgot_password_screen.dart';
import 'package:ramba/screens/login_screen.dart';
import 'package:ramba/screens/otp_screen.dart';
import 'package:ramba/screens/reset_password_screen.dart';
import 'package:ramba/screens/signup_screen.dart';
import 'package:ramba/screens/splash_screen.dart';
import 'package:ramba/screens/success_screen.dart';
import 'package:ramba/services/api_client.dart';
import 'package:ramba/services/auth_service.dart';
import 'package:ramba/state/session.dart';
import 'package:ramba/theme/ramba_theme.dart';
import 'package:ramba/widgets/auth_widgets.dart';
import 'package:ramba/widgets/line_icons.dart';

/// Opens the app on a phone-sized screen and waits for the login screen.
Future<void> openLogin(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  session.signOut(); // no login left over from an earlier test

  await tester.pumpWidget(const RambaApp());
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

/// Types into the n-th text field on screen.
Future<void> type(WidgetTester tester, int index, String text) async {
  await tester.enterText(find.byType(TextField).at(index), text);
  await tester.pump();
}

/// Lets the fake network delays finish and the page transition play.
Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// Removes the screen so its timers are cancelled before the test ends.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
}

void main() {
  setUpAll(() async {
    // Use the real font so text is measured like on a phone.
    final bytes = File('assets/fonts/Inter.ttf').readAsBytesSync();
    final loader = FontLoader('Inter')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  });

  testWidgets('logged out launch shows splash then the login page',
      (WidgetTester tester) async {
    session.signOut();
    await tester.pumpWidget(const RambaApp());

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Shop smarter. Live better.'), findsOneWidget);
  });

  testWidgets('password can be shown and hidden', (WidgetTester tester) async {
    await openLogin(tester);

    EditableText passwordField() =>
        tester.widgetList<EditableText>(find.byType(EditableText)).last;

    expect(passwordField().obscureText, isTrue);

    await tester.tap(find.byWidgetPredicate(
      (widget) => widget is LineIcon && widget.type == LineIconType.eye,
    ));
    await tester.pump();

    expect(passwordField().obscureText, isFalse);
  });

  testWidgets('login can switch between email and phone number',
      (WidgetTester tester) async {
    await openLogin(tester);

    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('+250'), findsNothing);

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(find.text('+250'), findsOneWidget);
    expect(find.text('Enter your email'), findsNothing);

    await tester.tap(find.text('Email'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email'), findsOneWidget);
  });

  testWidgets('phone field only accepts digits', (WidgetTester tester) async {
    await openLogin(tester);

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();

    await type(tester, 0, '07a8-12 3x4567890');

    final phone = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(phone.controller.text, '0781234567');
  });

  testWidgets('a field turns green when it gets focus',
      (WidgetTester tester) async {
    await openLogin(tester);

    Color? borderColor() {
      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(AuthField).first,
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      final decoration = container.decoration! as BoxDecoration;
      return decoration.border?.top.color;
    }

    expect(borderColor(), RambaColors.fieldBorder);

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();

    expect(borderColor(), RambaColors.brandGreen);
  });

  testWidgets('login shows what is missing instead of moving on',
      (WidgetTester tester) async {
    await openLogin(tester);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email'), findsWidgets);
    expect(find.text('Enter your password'), findsWidgets);
    expect(find.byType(OtpScreen), findsNothing);

    await type(tester, 0, 'not-an-email');
    await type(tester, 1, 'secret');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.byType(OtpScreen), findsNothing);
  });

  testWidgets('login with email: code screen, wrong code, right code',
      (WidgetTester tester) async {
    await openLogin(tester);

    await type(tester, 0, 'faith@gmail.com');
    await type(tester, 1, 'secret12');
    await tester.tap(find.text('Continue'));
    await settle(tester);

    expect(find.byType(OtpScreen), findsOneWidget);
    expect(find.text('Verify it\'s you'), findsOneWidget);
    expect(find.text('fa***@gmail.com'), findsOneWidget);

    await type(tester, 0, '000000');
    await settle(tester);
    expect(find.text('That code is incorrect. Try again.'), findsOneWidget);
    expect(find.byType(SuccessScreen), findsNothing);

    await type(tester, 0, '123456');
    await settle(tester);

    expect(find.byType(SuccessScreen), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('verify button asks for all six digits',
      (WidgetTester tester) async {
    await openLogin(tester);

    await type(tester, 0, 'faith@gmail.com');
    await type(tester, 1, 'secret12');
    await tester.tap(find.text('Continue'));
    await settle(tester);

    await type(tester, 0, '123');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the 6-digit code'), findsOneWidget);
    expect(find.byType(SuccessScreen), findsNothing);
    await closeApp(tester);
  });

  testWidgets('login with a phone number sends the code to the phone',
      (WidgetTester tester) async {
    await openLogin(tester);

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();
    await type(tester, 0, '0788123467');
    await type(tester, 1, 'secret12');
    await tester.tap(find.text('Continue'));
    await settle(tester);

    expect(find.text('+250 78• ••• •67'), findsOneWidget);
    expect(find.text('Change number'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('signup: details, code, account verified',
      (WidgetTester tester) async {
    await openLogin(tester);

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.byType(SignupScreen), findsOneWidget);

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name'), findsWidgets);
    expect(find.byType(OtpScreen), findsNothing);

    await type(tester, 0, 'Faith Mico');
    await type(tester, 1, 'faith@gmail.com');
    await type(tester, 2, 'longenough1');
    await tester.tap(find.text('Create account'));
    await settle(tester);

    expect(find.byType(OtpScreen), findsOneWidget);
    expect(find.text('Verify your email'), findsOneWidget);

    await type(tester, 0, '123456');
    await settle(tester);

    expect(find.text('Account verified'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('signup asks for a password of at least 8 characters',
      (WidgetTester tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    await type(tester, 0, 'Faith Mico');
    await type(tester, 1, 'faith@gmail.com');
    await type(tester, 2, 'short');
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.byType(OtpScreen), findsNothing);
  });

  testWidgets('signup can use a phone number', (WidgetTester tester) async {
    await openLogin(tester);

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();

    expect(find.text('Phone number'), findsOneWidget);
    expect(find.text('+250'), findsOneWidget);

    await type(tester, 0, 'Faith Mico');
    await type(tester, 1, '788123467');
    await type(tester, 2, 'longenough1');
    await tester.tap(find.text('Create account'));
    await settle(tester);

    expect(find.text('Verify your phone number'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('signup goes back to login with the Log in link',
      (WidgetTester tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(find.byType(SignupScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('forgot password: code, new password, back to login',
      (WidgetTester tester) async {
    await openLogin(tester);

    // The email typed on the login screen is carried over.
    await type(tester, 0, 'faith@gmail.com');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text('faith@gmail.com'), findsOneWidget);

    await tester.tap(find.text('Send code'));
    await settle(tester);

    expect(find.byType(OtpScreen), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);

    await type(tester, 0, '123456');
    await settle(tester);

    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(find.text('Create new password'), findsOneWidget);

    await type(tester, 0, 'brandnew123');
    await type(tester, 1, 'different123');
    await tester.tap(find.text('Update password'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);

    await type(tester, 1, 'brandnew123');
    await tester.tap(find.text('Update password'));
    await settle(tester);

    expect(find.byType(SuccessScreen), findsOneWidget);
    expect(find.text('Password updated'), findsOneWidget);

    await tester.tap(find.text('Back to log in'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SuccessScreen), findsNothing);
  });

  testWidgets('forgot password needs a valid email',
      (WidgetTester tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email'), findsWidgets);
    expect(find.byType(OtpScreen), findsNothing);
  });

  testWidgets('forgot password also works with a phone number',
      (WidgetTester tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Phone'));
    await tester.pumpAndSettle();
    await type(tester, 0, '788123467');
    await tester.tap(find.text('Send code'));
    await settle(tester);

    expect(find.text('Check your phone number'), findsOneWidget);
    expect(find.text('+250 78• ••• •67'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a new code can be requested after the countdown',
      (WidgetTester tester) async {
    await openLogin(tester);
    await type(tester, 0, 'faith@gmail.com');
    await type(tester, 1, 'secret12');
    await tester.tap(find.text('Continue'));
    await settle(tester);

    expect(find.textContaining('Resend in'), findsOneWidget);
    expect(find.text('Resend code'), findsNothing);

    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();

    expect(find.text('Resend code'), findsOneWidget);

    await tester.tap(find.text('Resend code'));
    await tester.pumpAndSettle();

    expect(find.text('A new code is on its way.'), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('code screen can go back to change the email',
      (WidgetTester tester) async {
    await openLogin(tester);
    await type(tester, 0, 'faith@gmail.com');
    await type(tester, 1, 'secret12');
    await tester.tap(find.text('Continue'));
    await settle(tester);

    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();

    expect(find.byType(OtpScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('a wrong password shows the server message and stays on login',
      (WidgetTester tester) async {
    authService = _RejectingAuth();
    addTearDown(() => authService = DemoAuthService());
    await openLogin(tester);

    await type(tester, 0, 'faith@gmail.com');
    await type(tester, 1, 'wrongpass');
    await tester.tap(find.text('Continue'));
    await settle(tester);

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(find.byType(OtpScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('signup says when the account already exists',
      (WidgetTester tester) async {
    authService = _RejectingAuth();
    addTearDown(() => authService = DemoAuthService());
    await openLogin(tester);

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    await type(tester, 0, 'Faith Mico');
    await type(tester, 1, 'faith@gmail.com');
    await type(tester, 2, 'secret12');
    await tester.tap(find.text('Create account'));
    await settle(tester);

    expect(find.textContaining('already exists'), findsOneWidget);
    expect(find.byType(OtpScreen), findsNothing);
    await closeApp(tester);
  });

  testWidgets('an expired code is explained', (WidgetTester tester) async {
    authService = _RejectingAuth(expiredCode: true);
    addTearDown(() => authService = DemoAuthService());
    await openLogin(tester);

    await type(tester, 0, 'faith@gmail.com');
    await type(tester, 1, 'secret12');
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.byType(OtpScreen), findsOneWidget);

    await type(tester, 0, '123456');
    await settle(tester);
    expect(find.textContaining('expired'), findsOneWidget);
    expect(find.byType(SuccessScreen), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a signed-up name is what the account shows',
      (WidgetTester tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    await type(tester, 0, 'Aline Uwase');
    await type(tester, 1, 'aline@gmail.com');
    await type(tester, 2, 'secret12');
    await tester.tap(find.text('Create account'));
    await settle(tester);
    await type(tester, 0, '123456');
    await settle(tester);

    expect(session.user!.name, 'Aline Uwase');
    expect(session.user!.initial, 'A');
    expect(session.user!.email, 'aline@gmail.com');
    await closeApp(tester);
  });

  testWidgets('a saved login skips the login screen when the app opens',
      (WidgetTester tester) async {
    authService = _RememberingAuth();
    addTearDown(() => authService = DemoAuthService());
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    session.signOut();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(const RambaApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    await closeApp(tester);
  });}

/// Pretends the server turned the person away.
class _RejectingAuth extends DemoAuthService {
  _RejectingAuth({this.expiredCode = false});

  final bool expiredCode;

  @override
  Future<void> startLogin({
    required AuthDestination to,
    required String password,
  }) async {
    if (!expiredCode) {
      throw const ApiException('Email or password is incorrect.', status: 401);
    }
  }

  @override
  Future<void> startSignup({
    required String name,
    required AuthDestination to,
    required String password,
  }) async {
    throw const ApiException(
      'An account with this email already exists. Log in instead.',
      status: 409,
    );
  }

  @override
  Future<bool> verifyCode(
    AuthDestination to,
    OtpPurpose purpose,
    String code,
  ) async {
    if (expiredCode) {
      throw const ApiException('That code expired. Ask for a new one.');
    }
    return super.verifyCode(to, purpose, code);
  }
}

/// Pretends a login was saved on the phone.
class _RememberingAuth extends DemoAuthService {
  @override
  Future<bool> restoreSession() async {
    session.signIn(
      'saved-token',
      const AccountUser(id: 'u1', name: 'Faith Mico', email: 'faith@gmail.com'),
    );
    return true;
  }
}