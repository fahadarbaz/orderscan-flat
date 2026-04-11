import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/voice_screen.dart';
import 'screens/edit_sheet_screen.dart';
import 'screens/verification_screen.dart';
import 'screens/settings_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const OrderScanApp());
}

class OrderScanApp extends StatelessWidget {
  const OrderScanApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OrderScan Verify',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      initialRoute: '/',
      routes: {
        '/': (ctx) => const HomeScreen(),
        '/scan': (ctx) => const ScanScreen(),
        '/voice': (ctx) => const VoiceScreen(),
        '/edit-ocr': (ctx) => const EditSheetScreen(source: 'ocr'),
        '/edit-voice': (ctx) => const EditSheetScreen(source: 'voice'),
        '/verify': (ctx) => const VerificationScreen(),
        '/settings': (ctx) => const SettingsScreen(),
      },
    );
  }

  ThemeData _buildTheme() {
    const gold = Color(0xFFF0C040);
    const bg = Color(0xFF0E0E0E);
    const bg2 = Color(0xFF141414);
    const surface = Color(0xFF1A1A1A);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(primary: gold, secondary: Color(0xFF50D2A0), surface: bg2, error: Color(0xFFFF5252)),
      appBarTheme: const AppBarTheme(backgroundColor: bg, foregroundColor: Colors.white, elevation: 0, centerTitle: true,
        titleTextStyle: TextStyle(fontFamily: 'monospace', fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.5)),
      cardTheme: CardTheme(color: surface, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFF222222)))),
      elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: gold, foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'monospace', fontSize: 14))),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF2A2A2A))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFF2A2A2A))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: gold, width: 1.5)),
        labelStyle: const TextStyle(color: Color(0xFF888888)), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
    );
  }
}
