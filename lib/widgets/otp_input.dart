import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// Row of six code boxes backed by one hidden text field, so the code can be
/// typed, pasted, or filled in by the phone's one-time-code suggestion.
///
/// The active box glows green, digits pop in as they are typed, and the row
/// shakes whenever [shakeCount] increases.
class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    required this.s,
    required this.controller,
    required this.focusNode,
    this.length = 6,
    this.hasError = false,
    this.shakeCount = 0,
    this.onCompleted,
  });

  final double s;
  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final bool hasError;
  final int shakeCount;
  final ValueChanged<String>? onCompleted;

  /// Height in design units.
  static const double designHeight = 48;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput>
    with SingleTickerProviderStateMixin {
  static const double _gap = 8;

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    widget.focusNode.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(OtpInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeCount != oldWidget.shakeCount) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    widget.focusNode.removeListener(_onChanged);
    _shake.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final code = widget.controller.text;
    final focused = widget.focusNode.hasFocus;
    final active = math.min(code.length, widget.length - 1);

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 5) * 9 * s * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: SizedBox(
        height: OtpInput.designHeight * s,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boxWidth =
                (constraints.maxWidth - _gap * s * (widget.length - 1)) /
                    widget.length;
            return Stack(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < widget.length; i++)
                      _box(
                        s: s,
                        width: boxWidth,
                        digit: i < code.length ? code[i] : null,
                        isActive: focused && i == active,
                      ),
                  ],
                ),
                // The real input, invisible, covering all the boxes.
                Positioned.fill(
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      showCursor: false,
                      enableInteractiveSelection: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(widget.length),
                      ],
                      onChanged: (value) {
                        if (value.length == widget.length) {
                          widget.onCompleted?.call(value);
                        }
                      },
                      decoration: const InputDecoration.collapsed(hintText: ''),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _box({
    required double s,
    required double width,
    required String? digit,
    required bool isActive,
  }) {
    final borderColor = widget.hasError
        ? RambaColors.error
        : isActive
            ? RambaColors.brandGreen
            : digit != null
                ? RambaColors.brandGreen.withValues(alpha: 0.45)
                : RambaColors.fieldBorder;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: width,
      height: OtpInput.designHeight * s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: isActive ? 0.65 : 0),
        borderRadius: BorderRadius.circular(12 * s),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: RambaColors.brandGreen.withValues(
              alpha: isActive && !widget.hasError ? 0.16 : 0,
            ),
            blurRadius: isActive ? 10 * s : 0,
            offset: Offset(0, 2 * s),
          ),
        ],
      ),
      child: AnimatedScale(
        scale: digit == null ? 0.4 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: digit == null ? 0 : 1,
          duration: const Duration(milliseconds: 140),
          child: Text(
            digit ?? '',
            style: rambaText(
              family: RambaFonts.inter,
              size: 20 * s,
              weight: 600,
              color: RambaColors.title,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}
