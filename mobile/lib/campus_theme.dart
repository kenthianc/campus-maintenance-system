import 'package:material_ui/material_ui.dart';

const _primary = Color(0xff14213d);
const _accent = Color(0xfffca311);
const _canvas = Color(0xffe5e5e5);
const _surface = Color(0xffffffff);
const _text = Color(0xff000000);
const _muted = Color(0xff39445a);
const _outline = Color(0xff52627b);
const _line = Color(0xffb7bec9);

ThemeData campusTheme() {
  final colors = ColorScheme.fromSeed(seedColor: _primary).copyWith(
    primary: _primary,
    onPrimary: _surface,
    secondary: _accent,
    onSecondary: _text,
    primaryContainer: _accent,
    onPrimaryContainer: _text,
    surface: _surface,
    onSurface: _text,
    onSurfaceVariant: _muted,
    outline: _outline,
    outlineVariant: _line,
    error: const Color(0xff991b1b),
    errorContainer: const Color(0xfffee2e2),
    onErrorContainer: const Color(0xff991b1b),
  );
  final theme = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: _canvas,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: const AppBarTheme(
      backgroundColor: _canvas,
      foregroundColor: _text,
    ),
    cardTheme: const CardThemeData(
      margin: EdgeInsets.zero,
      color: _surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: _line),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: _surface,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: _outline),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
  );
  return theme.copyWith(
    textTheme: theme.textTheme.copyWith(
      headlineSmall: theme.textTheme.headlineSmall?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 36 / 28,
      ),
      titleMedium: theme.textTheme.titleMedium?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      bodyLarge: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
      bodyMedium: theme.textTheme.bodyMedium?.copyWith(height: 20 / 14),
    ),
  );
}

String requestLabel(String value) => switch (value) {
  'under_review' => 'Under review',
  'in_progress' => 'In progress',
  'on_hold' => 'On hold',
  '' => 'Unknown',
  _ => value[0].toUpperCase() + value.substring(1).replaceAll('_', ' '),
};

bool validateCampusForm(FormState form) {
  final invalid = form.validateGranularly();
  if (invalid.isEmpty) return true;
  Scrollable.ensureVisible(invalid.first.context, alignment: 0.2);
  return false;
}

class RequestBadge extends StatelessWidget {
  const RequestBadge({super.key, required this.value, this.label});

  final String value;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (foreground, background) = switch (value) {
      'submitted' || 'assigned' => (0xff164e63, 0xffe0f2fe),
      'under_review' || 'in_progress' => (0xff3730a3, 0xffeef2ff),
      'on_hold' || 'high' => (0xff78350f, 0xfffef3c7),
      'resolved' => (0xff166534, 0xffdcfce7),
      'urgent' => (0xff991b1b, 0xfffee2e2),
      _ => (0xff334155, 0xfff1f5f9),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color(background),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Text(
          label ?? requestLabel(value),
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: Color(foreground)),
        ),
      ),
    );
  }
}

class RequestNotice extends StatelessWidget {
  const RequestNotice({
    super.key,
    required this.title,
    required this.message,
    this.action,
    this.isError = false,
  });

  final String title;
  final String message;
  final Widget? action;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: isError ? theme.colorScheme.errorContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: isError,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(message),
                ],
              ),
            ),
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        ),
      ),
    );
  }
}

class CampusContent extends StatelessWidget {
  const CampusContent({super.key, required this.child, this.maxWidth = 680});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    ),
  );
}
