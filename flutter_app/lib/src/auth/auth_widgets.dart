import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../theme/palettes.g.dart';
import '../theme/zk_theme.dart';

/// The title of a door's card (the site's `h1 text-xl font-semibold`): the theme's title face (Reem Kufi where the theme wears it), with the site's
/// wider word gap for titles — Reem Kufi's own space is so narrow that a title runs its words together.
TextStyle doorTitle(BuildContext context, ZkColors c) =>
    Theme.of(context).textTheme.headlineSmall!.copyWith(fontSize: 20, height: 1.4, fontWeight: FontWeight.w600, wordSpacing: 20 * 0.18, color: c.fg);

class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.shown,
    this.onToggle,
    this.action = TextInputAction.next,
    this.onSubmitted,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String label;
  final bool shown;
  final VoidCallback? onToggle;
  final TextInputAction action;
  final VoidCallback? onSubmitted;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) => TextField(
        key: fieldKey,
        controller: controller,
        obscureText: !shown,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: action,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: onToggle == null
              ? null
              : IconButton(
                  tooltip: tr(shown ? 'appshell.hide_password' : 'appshell.show_password'),
                  icon: Icon(shown ? Icons.visibility_off : Icons.visibility),
                  onPressed: onToggle,
                ),
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.text, required this.enabled, required this.busy, required this.onPressed});
  final String text;
  final bool enabled;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: FilledButton(
          onPressed: enabled && !busy ? onPressed : null,
          child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : Text(text),
        ),
      );
}

/// Why a step was refused: a solid note (`surface-2`, the danger colour on it) under the fields. Solid, not glass: the danger colour was measured on the
/// theme's surfaces, not on glass (docs/flutter/GLASS.md). A reader hears it the moment it appears.
class ErrorLine extends ConsumerWidget {
  const ErrorLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          key: const Key('error-note'),
          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(text, key: const Key('error-line'), style: TextStyle(color: c.danger)),
          ),
        ),
      ),
    );
  }
}
