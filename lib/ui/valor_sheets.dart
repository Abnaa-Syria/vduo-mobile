import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/valor_tokens.dart';
import '../data/providers.dart';
import 'valor_button.dart';
import 'valor_widgets.dart';

/// Bottom sheet on the Signature surface (Figma 05b / 05c / 08d / 11a).
Future<T?> showValorSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xB3090811),
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    builder: (context) => _SheetFrame(child: builder(context)),
  );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        gradient: LinearGradient(begin: const Alignment(-0.6, -1), end: const Alignment(0.6, 1), colors: [context.tokens.signature1, context.tokens.signature2, context.tokens.signature3]),
        border: Border(top: BorderSide(color: t.accentStroke)),
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: t.glassStrokeStrong, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 18),
          Flexible(child: SingleChildScrollView(child: child)),
        ],
      ),
    );
  }
}

/// Overline + title + message, centred, for sheets.
class SheetHeading extends StatelessWidget {
  const SheetHeading({super.key, this.overline, required this.title, this.message, this.icon});

  final String? overline;
  final String title;
  final String? message;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        if (icon != null) ...[icon!, const SizedBox(height: 14)],
        if (overline != null) ...[Text(overline!.toUpperCase(), style: ValorText.overline.copyWith(color: t.accentText)), const SizedBox(height: 8)],
        Text(title, textAlign: TextAlign.center, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
        if (message != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(message!, textAlign: TextAlign.center, style: ValorText.body.copyWith(color: t.textSecondary)),
          ),
        ],
      ],
    );
  }
}

/// Green check medallion (success sheets).
class SuccessMark extends StatelessWidget {
  const SuccessMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: t.successText.withValues(alpha: 0.9), shape: BoxShape.circle, boxShadow: [BoxShadow(color: t.successText.withValues(alpha: 0.4), blurRadius: 24)]),
      child: Icon(Icons.check_rounded, color: const Color(0xFF0B1F18), size: size * 0.6),
    );
  }
}

/// "No credits left" (Figma 05c Challenge · 08d Voting). [type] is VOTING or CHALLENGE.
class NoCreditsSheet extends ConsumerWidget {
  const NoCreditsSheet({super.key, required this.type, required this.message, required this.note, required this.returnLabel});

  final String type;
  final String message;
  final String note;
  final String returnLabel;

  static Future<void> show(BuildContext context, {required String type, required String message, required String note, required String returnLabel}) {
    return showValorSheet<void>(context, builder: (_) => NoCreditsSheet(type: type, message: message, note: note, returnLabel: returnLabel));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final voting = type == 'VOTING';
    final wallet = ref.watch(walletProvider).value;
    final w = voting ? wallet?.voting : wallet?.challenge;
    final name = voting ? 'Voting' : 'Challenge';
    return Column(
      children: [
        SheetHeading(overline: '$name credits', title: voting ? 'No votes left' : 'No credits left', message: message),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
          decoration: BoxDecoration(color: const Color(0x73090811), borderRadius: BorderRadius.circular(24), border: Border.all(color: t.glassStroke)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Available $name Credits', style: ValorText.label.copyWith(color: t.textPrimary)),
                    const SizedBox(height: 2),
                    Text(w == null ? '—' : '${w.free} of ${w.dailyAllowance} free left today · ${w.purchased} purchased', style: ValorText.caption.copyWith(color: t.textSecondary)),
                  ],
                ),
              ),
              Text('${w?.total ?? 0}', style: ValorText.timer.copyWith(color: t.textPrimary)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(note, textAlign: TextAlign.center, style: ValorText.caption.copyWith(color: t.textMuted)),
        const SizedBox(height: 14),
        ValorButton(
          label: 'Get $name Credits',
          onPressed: () {
            Navigator.of(context).pop();
            context.push('/store?tab=${voting ? 'voting' : 'challenge'}');
          },
        ),
        const SizedBox(height: 4),
        ValorButton(label: returnLabel, variant: ValorButtonVariant.ghost, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// A field that looks like the Figma "Text Field · Select" and opens a list to pick from.
class SelectField extends StatelessWidget {
  const SelectField({super.key, required this.label, required this.value, required this.options, required this.onChanged, this.hint = 'Choose', this.helper, this.error});

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String hint;
  final String? helper;
  final String? error;

  Future<void> _open(BuildContext context) async {
    final picked = await showValorSheet<String>(
      context,
      builder: (context) {
        final t = context.tokens;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, textAlign: TextAlign.center, style: ValorText.sectionTitle.copyWith(color: t.textPrimary)),
            const SizedBox(height: 12),
            for (final o in options)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context).pop(o),
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: o == value ? t.accentTint : const Color(0x40090811),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: o == value ? t.accentStroke : t.glassStroke),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: Text(o, style: ValorText.body.copyWith(color: t.textPrimary))),
                      if (o == value) Icon(Icons.check_rounded, color: t.accentSecondary),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasError = error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: ValorText.label.copyWith(color: t.textSecondary)),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: '$label: ${value ?? hint}',
          excludeSemantics: true,
          child: InkWell(
            onTap: options.isEmpty ? null : () => _open(context),
            borderRadius: BorderRadius.circular(t.radiusControl),
            child: Container(
              height: 48,
              padding: const EdgeInsets.only(left: 16, right: 12),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(t.radiusControl),
                border: Border.all(color: hasError ? ValorTokens.error : t.borderControl, width: hasError ? 1.5 : 1),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(value ?? hint, style: ValorText.body.copyWith(color: value == null ? t.textMuted : t.textPrimary))),
                  Icon(Icons.keyboard_arrow_down_rounded, color: t.textSecondary),
                ],
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(padding: EdgeInsets.only(top: 1, right: 6), child: Icon(Icons.warning_amber_rounded, size: 15, color: ValorTokens.error)),
              Expanded(child: Text(error!, style: ValorText.caption.copyWith(color: ValorTokens.error))),
            ],
          ),
        ] else if (helper != null) ...[
          const SizedBox(height: 8),
          Text(helper!, style: ValorText.caption.copyWith(color: t.textMuted)),
        ],
      ],
    );
  }
}

/// Small pill used for criteria ("Weapon class · Sniper").
class InfoPill extends StatelessWidget {
  const InfoPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: t.borderSubtle)),
      child: Text(text, style: ValorText.secondary.copyWith(color: t.textPrimary)),
    );
  }
}

/// Status chip with a dot ("Searching", "Match found").
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.text, this.color, this.pulse = false});

  final String text;
  final Color? color;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = color ?? t.accentSecondary;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.withValues(alpha: 0.45))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          pulse ? _PulseDot(color: c) : Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(text, style: ValorText.label.copyWith(color: t.textPrimary)),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});
  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 12,
      height: 12,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 8 + 6 * _c.value,
              height: 8 + 6 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.45 * (1 - _c.value))),
            ),
            Container(width: 8, height: 8, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
          ],
        ),
      ),
    );
  }
}

/// Large page title with overline (Wallet, Store, History…).
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, this.overline, required this.title, this.subtitle, this.trailing});

  final String? overline;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (overline != null) ...[Text(overline!.toUpperCase(), style: ValorText.overline.copyWith(color: t.accentText)), const SizedBox(height: 6)],
              Text(title, style: ValorText.hero.copyWith(color: t.textPrimary)),
              if (subtitle != null) ...[const SizedBox(height: 6), Text(subtitle!, style: ValorText.body.copyWith(color: t.textSecondary))],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Underlined text tabs (All / Won / Lost, Voting Packs / Challenge Packs).
class TextTabs extends StatelessWidget {
  const TextTabs({super.key, required this.tabs, required this.index, required this.onChanged});

  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.borderSubtle))),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            Semantics(
              selected: i == index,
              button: true,
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: i == index ? t.accentSecondary : Colors.transparent, width: 3))),
                  child: Text(tabs[i], style: ValorText.label.copyWith(color: i == index ? t.textPrimary : t.textMuted)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shorthand: a full-width loading block for pages.
class PageLoading extends StatelessWidget {
  const PageLoading({super.key});

  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(40), child: CircularProgressIndicator(color: context.tokens.accentSecondary, strokeWidth: 2.5)));
}

/// Standard error view with retry.
class PageError extends StatelessWidget {
  const PageError({super.key, required this.error, required this.onRetry, this.title = 'Couldn’t load this'});

  final Object error;
  final VoidCallback onRetry;
  final String title;

  @override
  Widget build(BuildContext context) {
    final message = '$error'.contains('NETWORK_ERROR') ? 'Check your internet and try again.' : null;
    return StateMessage(icon: Icons.error_outline_rounded, title: message != null ? 'No connection' : title, message: message ?? _clean(error), actionLabel: 'Try again', onAction: onRetry);
  }

  static String _clean(Object e) {
    final s = '$e';
    final m = RegExp(r'ApiException\([A-Z_]+, (.*)\)$').firstMatch(s);
    return m?.group(1) ?? 'Something went wrong.';
  }
}
