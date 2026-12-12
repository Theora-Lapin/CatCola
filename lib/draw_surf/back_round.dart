import 'package:catcola/theme/image_theme.dart';
import 'package:material_ui/material_ui.dart';

class Background extends StatelessWidget {
  const Background({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: appImage('assets/background.jpg'),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Container(
            // ignore: deprecated_member_use
            color: const Color.fromARGB(255, 255, 255, 255).withOpacity(0.5),
          ),
        ),
      ],
    );
  }
}