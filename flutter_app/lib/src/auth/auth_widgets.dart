import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';

/// The width of a form on any screen: it never stretches across a tablet.
const double formWidth = 420;

class AuthColumn extends StatelessWidget {
  const AuthColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: formWidth),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        ),
      );
}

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

class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(text, key: const Key('error-line'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );
}
