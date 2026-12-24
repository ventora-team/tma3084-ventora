import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

const kInk = Color(0xFF2A1F1C);
const _rose = Color(0xFF8E3B50);

/// The cream card from the wireframes, with dark text inside.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.onTap,
    this.color = kCream,
    this.borderColor = Colors.transparent,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final buttons = Theme.of(context).filledButtonTheme;
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.light(
          primary: _rose,
          surface: kCream,
          onSurface: kInk,
          onSurfaceVariant: Color(0xFF6B5F5B),
        ),
        filledButtonTheme: buttons,
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: kInk,
            side: const BorderSide(color: kInk),
          ),
        ),
      ),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
  }
}
