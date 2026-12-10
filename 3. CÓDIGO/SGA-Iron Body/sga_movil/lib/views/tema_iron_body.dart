import 'package:flutter/material.dart';

const oroIron = Color(0xffffc12e);
const _borde = Color(0xff353535);

ThemeData temaIronBody() {
  final base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: oroIron,
      onPrimary: Color(0xff171007),
      surface: Color(0xff171717),
      onSurface: Color(0xfff5f4ef),
      secondary: oroIron,
      error: Color(0xffff8a8a),
    ),
    scaffoldBackgroundColor: const Color(0xff101010),
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xff101010),
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: const Color(0xff1c1c1c),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _borde),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xff181818),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xff222222),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _borde),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium!.copyWith(
        fontWeight: FontWeight.w800,
      ),
      titleLarge: base.textTheme.titleLarge!.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class MarcaIronBody extends StatelessWidget {
  const MarcaIronBody({super.key});

  @override
  Widget build(BuildContext context) => const Text.rich(
    TextSpan(
      text: 'IRON ',
      children: [
        TextSpan(
          text: 'BODY',
          style: TextStyle(color: oroIron),
        ),
      ],
    ),
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w900,
      letterSpacing: 3,
    ),
    semanticsLabel: 'Iron Body Gym',
  );
}
