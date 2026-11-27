import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/auth_destination.dart';
import '../theme/ramba_theme.dart';
import 'line_icons.dart';
import 'login_backdrop.dart';
import 'ramba_logo.dart';

export '../models/auth_destination.dart' show ContactMethod;

/// Measurements shared by the auth screens. The approved design is 313 wide;
/// everything is drawn in those units and scaled to the screen.
class AuthMetrics {
  AuthMetrics._();

  static const double designWidth = 313;
  static const double maxWidth = 430;
  static const double margin = 13;
}

/// Shared frame for the auth screens: grey background, the Ramba logo and
/// tagline at the top, and the bag artwork at the bottom.
///
/// [builder] returns the screen's content as widgets positioned in a stack,
/// using design units multiplied by the scale it receives.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.builder,
    this.designHeight = 656,
  });

  final double designHeight;
  final List<Widget> Function(double s) builder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RambaColors.authBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.clamp(0.0, AuthMetrics.maxWidth);
          final s = width / AuthMetrics.designWidth;
          final height = constraints.maxHeight > designHeight * s
              ? constraints.maxHeight
              : designHeight * s;

          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: SingleChildScrollView(
                child: SizedBox(
                  height: height,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LoginBackdrop(scale: s),
                      ),
                      Positioned(
                        top: 49 * s,
                        left: 0,
                        right: 0,
                        child: _AuthHeader(s: s),
                      ),
                      ...builder(s),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  const _AuthHeader({required this.s});

  final double s;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Center(child: RambaLogoHero(scale: s, color: RambaColors.brandGreen)),
        SizedBox(height: 13.8 * s),
        Text(
          'Shop smarter. Live better.',
          textAlign: TextAlign.center,
          style: rambaText(
            family: RambaFonts.inter,
            size: 13.1 * s,
            weight: 450,
            color: RambaColors.tagline,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// A screen heading with a short explanation under it. [highlight] is shown on
/// its own line, a little stronger (for example the email a code was sent to).
class AuthTitle extends StatelessWidget {
  const AuthTitle({
    super.key,
    required this.s,
    required this.title,
    required this.subtitle,
    this.highlight,
  });

  final double s;
  final String title;
  final String subtitle;
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final subtitleStyle = rambaText(
      family: RambaFonts.inter,
      size: 12.4 * s,
      color: RambaColors.body,
      height: 1.5,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14 * s),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: rambaText(
              family: RambaFonts.inter,
              size: 20 * s,
              weight: 600,
              color: RambaColors.title,
              height: 1.2,
            ),
          ),
          SizedBox(height: 8 * s),
          Text(subtitle, textAlign: TextAlign.center, style: subtitleStyle),
          if (highlight != null)
            Text(
              highlight!,
              textAlign: TextAlign.center,
              style: subtitleStyle.copyWith(
                color: RambaColors.title,
                fontWeight: FontWeight.w600,
                fontVariations: const [FontVariation('wght', 600)],
              ),
            ),
        ],
      ),
    );
  }
}

/// A label above a field (22 design units tall), then the field itself (44).
/// The label turns green while the field has focus; an [errorText] shows in
/// red at the right end of the label row.
class AuthFieldBlock extends StatefulWidget {
  const AuthFieldBlock({
    super.key,
    required this.s,
    required this.label,
    required this.field,
    this.errorText,
  });

  final double s;
  final String label;
  final Widget field;
  final String? errorText;

  /// Total height in design units.
  static const double designHeight = 66;

  @override
  State<AuthFieldBlock> createState() => _AuthFieldBlockState();
}

class _AuthFieldBlockState extends State<AuthFieldBlock> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final hasError = widget.errorText != null;
    final labelColor = hasError
        ? RambaColors.error
        : _focused
            ? RambaColors.brandGreen
            : RambaColors.label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 22 * s,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: rambaText(
                  family: RambaFonts.inter,
                  size: 11.6 * s,
                  weight: 500,
                  color: labelColor,
                  height: 1.3,
                ),
                child: Text(widget.label),
              ),
              SizedBox(width: 8 * s),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topRight,
                    children: [...previous, ?current],
                  ),
                  child: hasError
                      ? Text(
                          widget.errorText!,
                          key: ValueKey(widget.errorText),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: rambaText(
                            family: RambaFonts.inter,
                            size: 10.5 * s,
                            weight: 450,
                            color: RambaColors.error,
                            height: 1.4,
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('no-error')),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44 * s,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (focused) => setState(() => _focused = focused),
            child: widget.field,
          ),
        ),
      ],
    );
  }
}

/// Outlined text field with a line icon on the left. When it gets focus the
/// border turns green, a soft glow fades in and the icon turns green too.
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.s,
    required this.controller,
    required this.hint,
    required this.iconType,
    this.trailing,
    this.countryCode,
    this.obscure = false,
    this.hasError = false,
    this.keyboardType,
    this.inputFormatters,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
  });

  final double s;
  final TextEditingController controller;
  final String hint;
  final LineIconType iconType;
  final Widget? trailing;

  /// When set (for example "+250"), shown before the text as a phone prefix.
  final String? countryCode;
  final bool obscure;
  final bool hasError;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  static const _duration = Duration(milliseconds: 220);

  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final borderColor = widget.hasError
        ? RambaColors.error
        : _focused
            ? RambaColors.brandGreen
            : RambaColors.fieldBorder;
    final iconColor = widget.hasError
        ? RambaColors.error
        : _focused
            ? RambaColors.brandGreen
            : RambaColors.icon;

    return AnimatedContainer(
      duration: _duration,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: _focused ? 0.65 : 0),
        borderRadius: BorderRadius.circular(12 * s),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: RambaColors.brandGreen.withValues(
              alpha: _focused && !widget.hasError ? 0.16 : 0,
            ),
            blurRadius: _focused ? 10 * s : 0,
            offset: Offset(0, 2 * s),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(width: 12 * s),
          SizedBox(
            width: 21 * s,
            child: Center(
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: iconColor),
                duration: _duration,
                builder: (context, color, _) => LineIcon(
                  type: widget.iconType,
                  scale: s,
                  color: color ?? iconColor,
                ),
              ),
            ),
          ),
          SizedBox(width: 13 * s),
          if (widget.countryCode != null) ...[
            Text(
              widget.countryCode!,
              style: rambaText(
                family: RambaFonts.inter,
                size: 12.6 * s,
                weight: 450,
                color: RambaColors.label,
              ),
            ),
            SizedBox(width: 9 * s),
            Container(width: 1, height: 18 * s, color: RambaColors.fieldBorder),
            SizedBox(width: 10 * s),
          ],
          Expanded(
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) => setState(() => _focused = focused),
              child: TextField(
                controller: widget.controller,
                obscureText: widget.obscure,
                keyboardType: widget.keyboardType,
                inputFormatters: widget.inputFormatters,
                autofillHints: widget.autofillHints,
                textInputAction: widget.textInputAction,
                onSubmitted: widget.onSubmitted,
                cursorColor: RambaColors.brandGreen,
                style: rambaText(
                  family: RambaFonts.inter,
                  size: 12.6 * s,
                  color: RambaColors.label,
                ),
                decoration: InputDecoration.collapsed(
                  hintText: widget.hint,
                  hintStyle: rambaText(
                    family: RambaFonts.inter,
                    size: 12.6 * s,
                    color: RambaColors.placeholder,
                  ),
                ),
              ),
            ),
          ),
          if (widget.trailing != null) ...[
            SizedBox(width: 8 * s),
            widget.trailing!,
            SizedBox(width: 11 * s),
          ],
        ],
      ),
    );
  }
}

/// The email or phone number field, switching with [method]. Each keeps its
/// own text, so switching back and forth does not lose what was typed. The
/// field cross-fades when the method changes.
class ContactFieldBlock extends StatelessWidget {
  const ContactFieldBlock({
    super.key,
    required this.s,
    required this.method,
    required this.emailController,
    required this.phoneController,
    this.errorText,
    this.textInputAction,
    this.onSubmitted,
  });

  final double s;
  final ContactMethod method;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final String? errorText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final isEmail = method == ContactMethod.email;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.04, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: AuthFieldBlock(
        key: ValueKey(method),
        s: s,
        label: isEmail ? 'Email' : 'Phone number',
        errorText: errorText,
        field: isEmail
            ? AuthField(
                s: s,
                controller: emailController,
                hint: 'Enter your email',
                iconType: LineIconType.mail,
                hasError: errorText != null,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: textInputAction,
                onSubmitted: onSubmitted,
              )
            : AuthField(
                s: s,
                controller: phoneController,
                hint: 'Enter your phone number',
                iconType: LineIconType.phone,
                countryCode: '+250',
                hasError: errorText != null,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                autofillHints: const [AutofillHints.telephoneNumberNational],
                textInputAction: textInputAction,
                onSubmitted: onSubmitted,
              ),
      ),
    );
  }
}

/// Two-option switch between email and phone number.
class ContactMethodToggle extends StatelessWidget {
  const ContactMethodToggle({
    super.key,
    required this.s,
    required this.value,
    required this.onChanged,
  });

  final double s;
  final ContactMethod value;
  final ValueChanged<ContactMethod> onChanged;

  /// Height in design units.
  static const double designHeight = 28;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: designHeight * s,
      padding: EdgeInsets.all(2.5 * s),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9 * s),
        border: Border.all(color: RambaColors.fieldBorder, width: 1),
      ),
      child: Row(
        children: [
          _segment('Email', ContactMethod.email),
          _segment('Phone', ContactMethod.phone),
        ],
      ),
    );
  }

  Widget _segment(String text, ContactMethod method) {
    final selected = value == method;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(method),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? RambaColors.brandGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(7 * s),
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: rambaText(
              family: RambaFonts.inter,
              size: 11.6 * s,
              weight: 450,
              color: selected ? Colors.white : RambaColors.body,
            ),
            child: Text(text),
          ),
        ),
      ),
    );
  }
}

/// Wide green button. While [loading] it shows a spinner and ignores taps.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.s,
    required this.label,
    required this.onTap,
    this.loading = false,
  });

  final double s;
  final String label;
  final VoidCallback onTap;
  final bool loading;

  /// Height in design units.
  static const double designHeight = 41;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RambaColors.brandGreen,
      borderRadius: BorderRadius.circular(8 * s),
      child: InkWell(
        borderRadius: BorderRadius.circular(8 * s),
        onTap: loading ? null : onTap,
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: loading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: 17 * s,
                    height: 17 * s,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    label,
                    key: const ValueKey('label'),
                    style: rambaText(
                      family: RambaFonts.inter,
                      size: 14 * s,
                      weight: 420,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// A thin line, the word "or", and another thin line.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key, required this.s});

  final double s;

  @override
  Widget build(BuildContext context) {
    final line = Container(height: 1, color: RambaColors.divider);
    return Row(
      children: [
        Expanded(child: line),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14 * s),
          child: Text(
            'or',
            style: rambaText(
              family: RambaFonts.inter,
              size: 11.5 * s,
              color: RambaColors.body,
              height: 1.2,
            ),
          ),
        ),
        Expanded(child: line),
      ],
    );
  }
}

/// A small centered line of text that ends in a green link. Pass a null
/// [onTap] to show the link text as plain muted text (for example a resend
/// countdown).
class AuthFooterLine extends StatelessWidget {
  const AuthFooterLine({
    super.key,
    required this.s,
    required this.text,
    required this.linkText,
    required this.onTap,
  });

  final double s;
  final String text;
  final String linkText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = onTap != null;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$text ',
          style: rambaText(
            family: RambaFonts.inter,
            size: 11.5 * s,
            color: RambaColors.body,
            height: 1.3,
          ),
        ),
        GestureDetector(
          onTap: onTap,
          child: Text(
            linkText,
            style: rambaText(
              family: RambaFonts.inter,
              size: 11.5 * s,
              weight: active ? 450 : 500,
              color: active ? RambaColors.brandGreen : RambaColors.title,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

/// Eye button that shows or hides a password.
class PasswordEye extends StatelessWidget {
  const PasswordEye({
    super.key,
    required this.s,
    required this.hidden,
    required this.onTap,
  });

  final double s;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LineIcon(
        type: hidden ? LineIconType.eye : LineIconType.eyeOff,
        scale: s,
      ),
    );
  }
}
