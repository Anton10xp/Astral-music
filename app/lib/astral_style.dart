import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

const astralBlue = Color(0xffa6bbff);
const astralGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff642bbb), Color(0xff243d9c), Color(0xff0b153c)],
);

ThemeData astralTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff4740bd),
    brightness: Brightness.dark,
    primary: astralBlue,
    onPrimary: const Color(0xff10152e),
    primaryContainer: const Color(0xff303080),
    onPrimaryContainer: Colors.white,
    secondary: const Color(0xffc8afff),
    surface: const Color(0xff0b0c18),
    onSurface: const Color(0xfff5f3ff),
    surfaceContainerHigh: const Color(0xff19192d),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: BorderSide.none,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 20,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 23,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: const Color(0x334e68cf),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : const Color(0xffb9bbce),
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? astralBlue
              : const Color(0xffb9bbce),
          size: 25,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0x991d1f36),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: astralBlue, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xff4944b5),
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      iconColor: astralBlue,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0x99202238),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xff151528),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

class AstralBackdrop extends StatelessWidget {
  final Widget child;
  const AstralBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: Color(0xff05060c)),
    child: Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.9, -1.0),
                radius: 1.25,
                colors: [Color(0xff32205e), Color(0x0021113f)],
                stops: [0, 0.85],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(1.2, 0.7),
                radius: 1.2,
                colors: [Color(0xff101c42), Color(0x000c1228)],
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

class AstralScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  const AstralScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
  });
  @override
  Widget build(BuildContext context) => AstralBackdrop(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: appBar,
      body: body,
      bottomNavigationBar: bottomNavigationBar,
    ),
  );
}

class AstralMark extends StatelessWidget {
  final double size;
  const AstralMark({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Astral music',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _AstralMarkPainter()),
    ),
  );
}

class _AstralMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final orbit = Path()
      ..moveTo(19, 66)
      ..cubicTo(9, 49, 80, 27, 84, 41)
      ..cubicTo(91, 56, 26, 82, 19, 66);
    canvas.drawPath(
      orbit,
      Paint()
        ..color = const Color(0xffb9a2ff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8,
    );
    final a = Path()
      ..moveTo(32, 70)
      ..lineTo(49, 29)
      ..quadraticBezierTo(50, 27, 52, 30)
      ..lineTo(70, 70)
      ..moveTo(40, 54)
      ..lineTo(60, 54);
    canvas.drawPath(
      a,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      const Offset(80, 48),
      3,
      Paint()..color = const Color(0xffa6d8ff),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AstralCover extends StatelessWidget {
  final File? file;
  final double size;
  final IconData? icon;
  const AstralCover({super.key, this.file, this.size = 56, this.icon});
  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(gradient: astralGradient),
      child: Center(
        child: icon == null
            ? AstralMark(size: size * 0.72)
            : Icon(icon, size: size * 0.4, color: Colors.white),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size > 100 ? 28 : 18),
        child: file == null
            ? fallback
            : Image.file(
                file!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
