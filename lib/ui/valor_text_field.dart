import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/valor_tokens.dart';

/// Figma "Text Field": label, 48-high field, helper line. States Default / Focused / Error
/// (error adds an icon and text, not color alone). Password adds a 44×44 visibility toggle.
class ValorTextField extends StatefulWidget {
  const ValorTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.error,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.inputFormatters,
    this.enabled = true,
    this.focusNode,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final String? error;
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final FocusNode? focusNode;

  @override
  State<ValorTextField> createState() => _ValorTextFieldState();
}

class _ValorTextFieldState extends State<ValorTextField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  bool _obscured = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasError = widget.error != null;
    final borderColor = hasError
        ? ValorTokens.error
        : _focus.hasFocus
            ? t.accentSecondary
            : t.borderControl;
    final borderWidth = hasError || _focus.hasFocus ? 1.5 : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: ValorText.label.copyWith(color: t.textSecondary)),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 48,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(t.radiusControl),
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          padding: EdgeInsets.only(left: 16, right: widget.password ? 2 : 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  obscureText: widget.password && _obscured,
                  obscuringCharacter: '•',
                  enableSuggestions: !widget.password,
                  autocorrect: false,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  autofillHints: widget.autofillHints,
                  inputFormatters: widget.inputFormatters,
                  onSubmitted: widget.onSubmitted,
                  onChanged: widget.onChanged,
                  style: ValorText.body.copyWith(color: t.textPrimary),
                  cursorColor: t.accentSecondary,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: widget.hint,
                    hintStyle: ValorText.body.copyWith(color: t.textMuted),
                  ),
                ),
              ),
              if (widget.password) const SizedBox(width: 12),
              if (widget.password)
                SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    tooltip: _obscured ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _obscured = !_obscured),
                    icon: _obscured
                        ? SvgPicture.asset('assets/icons/eye-slash.svg', width: 20, height: 20, colorFilter: ColorFilter.mode(t.textSecondary, BlendMode.srcIn))
                        : Icon(Icons.visibility_outlined, size: 20, color: t.textSecondary),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (hasError)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, right: 6),
                child: SvgPicture.asset('assets/icons/danger.svg', width: 14, height: 14, colorFilter: const ColorFilter.mode(ValorTokens.error, BlendMode.srcIn)),
              ),
              Expanded(child: Text(widget.error!, style: ValorText.caption.copyWith(color: ValorTokens.error))),
            ],
          )
        else if (widget.helper != null)
          Text(widget.helper!, style: ValorText.caption.copyWith(color: t.textMuted)),
      ],
    );
  }
}
