import 'package:material_ui/material_ui.dart';
import 'package:titan/tools/ui/heroicons.dart';

class CustomButton extends StatelessWidget {
  final VoidCallback onTap;
  final Color textColor;
  final Color? color;
  final List<Color>? colors;
  final String text;
  final HeroIcons icon;
  const CustomButton({
    super.key,
    required this.onTap,
    this.textColor = Colors.white,
    this.color = Colors.black,
    this.text = 'Admin',
    this.colors,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final useColors = colors != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: useColors
              ? RadialGradient(
                  colors: colors!,
                  center: Alignment.topLeft,
                  radius: 2,
                )
              : null,
          color: color,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: (useColors ? colors!.last : color)!.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HeroIcon(icon, color: textColor),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
