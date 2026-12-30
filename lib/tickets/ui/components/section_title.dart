import 'package:material_ui/material_ui.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/ui/heroicons.dart';

class SectionTitle extends StatelessWidget {
  final HeroIcons icon;
  final String title;

  const SectionTitle({super.key, required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          HeroIcon(icon, size: 24, color: ColorConstants.gradient1),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: ColorConstants.title,
            ),
          ),
        ],
      ),
    );
  }
}
