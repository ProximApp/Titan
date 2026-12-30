import 'package:material_ui/material_ui.dart';
import 'package:titan/login/ui/web/left_panel.dart';
import 'package:titan/login/ui/web/right_panel.dart';
import 'package:titan/tools/functions.dart';

class WebSignIn extends StatelessWidget {
  const WebSignIn({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SizedBox.expand(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Narrower, the pictures would squeeze the sign in and the
            // backdrop would lie under its texts. Taller, the backdrop would
            // not reach the white title of the pictures
            final hasPictures =
                constraints.maxWidth >= 900 &&
                constraints.maxWidth >= constraints.maxHeight * 1.2;
            return Stack(
              children: [
                if (hasPictures)
                  Container(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: AssetImage(
                          'assets/${getBaseSchoolName()}/back.webp',
                        ),
                        fit: BoxFit.cover,
                        // Cut on the right, which keeps its shape clear of
                        // the sign in when the window is not wide
                        alignment: Alignment.centerLeft,
                      ),
                    ),
                  )
                else
                  const SizedBox.expand(),
                Row(
                  children: [
                    const Expanded(child: LeftPanel()),
                    if (hasPictures) const Expanded(child: RightPanel()),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
