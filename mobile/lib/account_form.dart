import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class AccountFormLayout extends StatelessWidget {
  const AccountFormLayout({
    super.key,
    required this.title,
    required this.description,
    required this.child,
    this.onBack,
  });

  final String title;
  final String description;
  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: colors.surface,
        body: ColoredBox(
          color: colors.primary,
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 12, 16, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (onBack != null)
                                    BackButton(
                                      color: colors.onPrimary,
                                      onPressed: onBack,
                                    ),
                                  Text(
                                    'CampusCare',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: colors.onPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    width: 32,
                                    height: 3,
                                    color: colors.secondary,
                                  ),
                                ],
                              ),
                            ),
                            Image.asset(
                              'assets/campus_welcome.webp',
                              width: 96,
                              height: 96,
                              excludeFromSemantics: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  description,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                child,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AccountPasswordField extends StatefulWidget {
  const AccountPasswordField({
    super.key,
    this.controller,
    this.label = 'Password',
    this.helperText,
    this.autofillHints,
    this.readOnly = false,
    this.onFieldSubmitted,
    required this.textInputAction,
    required this.validator,
  });

  final TextEditingController? controller;
  final String label;
  final String? helperText;
  final Iterable<String>? autofillHints;
  final bool readOnly;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String> validator;

  @override
  State<AccountPasswordField> createState() => _AccountPasswordFieldState();
}

class _AccountPasswordFieldState extends State<AccountPasswordField> {
  bool visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    readOnly: widget.readOnly,
    obscureText: !visible,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: widget.textInputAction,
    autofillHints: widget.autofillHints,
    onFieldSubmitted: widget.onFieldSubmitted,
    validator: widget.validator,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.helperText,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: visible
            ? 'Hide ${widget.label.toLowerCase()}'
            : 'Show ${widget.label.toLowerCase()}',
        onPressed: () => setState(() => visible = !visible),
        icon: Icon(
          visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
      ),
    ),
  );
}

class AccountSubmitButton extends StatelessWidget {
  const AccountSubmitButton({
    super.key,
    required this.label,
    required this.pendingLabel,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final String pendingLabel;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: busy ? null : onPressed,
    icon: busy
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.arrow_forward),
    label: Text(busy ? pendingLabel : label),
  );
}
