// Visual language from the WRS section 6 mock-ups: white surfaces,
// near-black text, one blue accent, monospace uppercase section labels.

import 'package:material_ui/material_ui.dart';

class TheiaColors {
  static const blue = Color(0xFF1A56DB);
  static const blueSoft = Color(0xFFE6EEFC); // selected drawer item
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF5F6368);
  static const border = Color(0xFFC9CDD2);
  static const divider = Color(0xFFE3E5E8);

  // Map
  static const mapFloor = Color(0xFFE2E8E1);
  static const mapGrid = Color(0xFFD3DBD2);
  static const mapRoom = Color(0xFFC9D3C6);
  static const mapRoomEdge = Color(0xFFA5B1A2);
  static const mapHall = Color(0xFFF2F5F1);
  static const route = Color(0xFF5B8DEF);
  static const hazard = Color(0xFFE07B00);
  static const closure = Color(0xFFC62828);
}

/// Bold, letter-spaced uppercase titles ("ROUTE", "CONTACTS").
const TextStyle kTitleStyle = TextStyle(
  fontSize: 17,
  fontWeight: FontWeight.w800,
  letterSpacing: 2.4,
  color: TheiaColors.ink,
);

/// Small monospace uppercase labels ("CURRENT INSTRUCTIONS", "PRIMARY").
const TextStyle kLabelStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 11,
  letterSpacing: 1.4,
  fontWeight: FontWeight.w600,
  color: TheiaColors.muted,
);

/// Button heights for the Small / Medium / Large setting (all >= 48 dp).
const List<double> kButtonHeights = [48, 56, 68];
const List<double> kButtonFont = [15, 16, 20];
const List<String> kButtonSizeNames = ['Small', 'Medium', 'Large'];

ThemeData buildTheme({int buttonSize = 1}) {
  final s = buttonSize.clamp(0, 2);
  final height = kButtonHeights[s];
  final font = kButtonFont[s];
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));

  final scheme = ColorScheme.fromSeed(
    seedColor: TheiaColors.blue,
    primary: TheiaColors.blue,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: TheiaColors.ink,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    canvasColor: Colors.white,
    dividerColor: TheiaColors.divider,
    dividerTheme: const DividerThemeData(
      color: TheiaColors.divider,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: TheiaColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: kTitleStyle,
      shape: Border(bottom: BorderSide(color: TheiaColors.divider)),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: TheiaColors.blue,
        foregroundColor: Colors.white,
        minimumSize: Size(48, height),
        shape: shape,
        textStyle: TextStyle(fontSize: font, fontWeight: FontWeight.w600),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: TheiaColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: Size(48, height),
        shape: shape,
        textStyle: TextStyle(fontSize: font, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: TheiaColors.blue,
        side: const BorderSide(color: TheiaColors.blue),
        minimumSize: Size(48, height),
        shape: shape,
        textStyle: TextStyle(fontSize: font, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: TheiaColors.blue,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: TheiaColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: TheiaColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)),
        borderSide: BorderSide(color: TheiaColors.blue, width: 2),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: TheiaColors.ink,
      textColor: TheiaColors.ink,
      minVerticalPadding: 12,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
