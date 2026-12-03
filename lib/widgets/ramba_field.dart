import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import 'home_widgets.dart' show glassColor;

/// A labelled text box in the app's look, with an inline error under it.
class RambaField extends StatelessWidget {
  const RambaField({
    super.key,
    required this.label,
    required this.controller,
    required this.scale,
    this.hint = '',
    this.error,
    this.prefix,
    this.keyboardType,
    this.formatters,
    this.capitalization = TextCapitalization.none,
    this.maxLines = 1,
    this.maxLength,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final double scale;
  final String hint;
  final String? error;
  final String? prefix;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capitalization;
  final int maxLines;
  final int? maxLength;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final hasError = error != null;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 2 * s, bottom: 6 * s),
          child: Text(
            label,
            style: rambaText(
              size: 12.6 * s,
              color: hasError ? RambaColors.error : RambaColors.label,
              weight: 600,
            ),
          ),
        ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: [
            ...?formatters,
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
          ],
          textCapitalization: capitalization,
          minLines: maxLines > 1 ? 3 : 1,
          maxLines: maxLines,
          onChanged: (_) => onChanged?.call(),
          cursorColor: RambaColors.brandGreen,
          style: rambaText(
            size: 14.5 * s,
            color: RambaColors.strongText,
            weight: 400,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: rambaText(
              size: 14 * s,
              color: RambaColors.hint,
              weight: 400,
            ),
            prefixIcon: prefix == null
                ? null
                : Padding(
                    padding: EdgeInsets.only(left: 14 * s, right: 10 * s),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        prefix!,
                        style: rambaText(
                          size: 14.5 * s,
                          color: RambaColors.strongText,
                          weight: 600,
                        ),
                      ),
                    ),
                  ),
            prefixIconConstraints: const BoxConstraints(),
            filled: true,
            fillColor: glassColor(0.9),
            contentPadding: EdgeInsets.symmetric(
              horizontal: prefix == null ? 14 * s : 0,
              vertical: 14 * s,
            ),
            enabledBorder: border(
              hasError ? RambaColors.error : Colors.white,
              hasError ? 1.5 : 1,
            ),
            focusedBorder: border(
              hasError ? RambaColors.error : RambaColors.brandGreen,
              1.6,
            ),
            border: border(Colors.white),
            counterText: '',
          ),
        ),
        _MaybeAnimatedSize(
          duration: motion(context, const Duration(milliseconds: 180)),
          child: hasError
              ? Padding(
                  padding: EdgeInsets.only(left: 2 * s, top: 5 * s),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 15 * s,
                        color: RambaColors.error,
                      ),
                      SizedBox(width: 5 * s),
                      Expanded(
                        child: Text(
                          error!,
                          style: rambaText(
                            size: 12 * s,
                            color: RambaColors.error,
                            weight: 500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Animates a size change, or skips the animation when motion is reduced
/// (a zero-length [AnimatedSize] re-lays itself out while laying out).
class _MaybeAnimatedSize extends StatelessWidget {
  const _MaybeAnimatedSize({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (duration == Duration.zero) return child;
    return AnimatedSize(
      duration: duration,
      alignment: Alignment.topLeft,
      child: child,
    );
  }
}

/// A red message box for a problem from the server.
class ErrorBox extends StatelessWidget {
  const ErrorBox(this.message, {super.key, required this.scale});

  final String message;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(12 * scale),
        decoration: BoxDecoration(
          color: const Color(0xFFFBE9E7),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: RambaColors.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: rambaText(
                  size: 12.8 * scale,
                  color: RambaColors.error,
                  weight: 500,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of chips where exactly one is selected.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.scale,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Wrap(
      spacing: 8 * s,
      runSpacing: 8 * s,
      children: [
        for (final (value, label) in options)
          Semantics(
            button: true,
            selected: value == selected,
            label: label,
            excludeSemantics: true,
            onTap: () => onChanged(value),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(value);
              },
              child: AnimatedContainer(
                duration: motion(context, const Duration(milliseconds: 160)),
                padding: EdgeInsets.symmetric(
                  horizontal: 14 * s,
                  vertical: 9 * s,
                ),
                decoration: BoxDecoration(
                  gradient: value == selected
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            RambaColors.brandGreenMid,
                            RambaColors.brandGreen,
                          ],
                        )
                      : null,
                  color: value == selected ? null : glassColor(0.92),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: value == selected
                        ? RambaColors.brandGreen
                        : RambaColors.cardBorder,
                  ),
                ),
                child: Text(
                  label,
                  style: rambaText(
                    size: 13 * s,
                    color: value == selected
                        ? Colors.white
                        : RambaColors.strongText,
                    weight: 600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
