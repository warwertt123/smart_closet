import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';

import 'auth/auth_gate.dart';
import 'firebase_options.dart';
import 'pages.dart';
import 'repository.dart';
import 'services/auth_service.dart';
import 'services/chat_service.dart';
import 'services/social_service.dart';
import 'weather_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const EClosetApp());
}

class EClosetApp extends StatelessWidget {
  const EClosetApp({super.key});

  @override
  Widget build(BuildContext context) {
    const brandSeed = Color(0xFF0A6C74);
    const brandDark = Color(0xFF084E54);
    const ink = Color(0xFF1B1E25);
    const muted = Color(0xFF5C636B);
    const surface = Color(0xFFF8F3ED);
    const surfaceAlt = Color(0xFFF1ECE6);
    const outline = Color(0xFFE4DDD4);
    return MultiProvider(
      providers: [
        Provider(
          create: (_) => AuthService(),
        ),
        Provider(
          create: (_) => SocialService(),
        ),
        Provider(
          create: (_) => ChatService(),
        ),
        ChangeNotifierProvider(
          create: (_) => AppState()..seedDemoData(),
        ),
        Provider(
          create: (_) => WeatherService(),
        ),
      ],
      child: MaterialApp(
        title: '電子衣櫃 Demo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: brandSeed,
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          scaffoldBackgroundColor: surface,
          fontFamily: 'NotoSansTC',
          textTheme: const TextTheme(
            displaySmall: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: ink,
              height: 1.1,
            ),
            headlineSmall: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
            titleLarge: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
            titleMedium: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
            bodyLarge: TextStyle(
              fontSize: 15,
              color: ink,
            ),
            bodyMedium: TextStyle(
              fontSize: 13,
              color: muted,
            ),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: false,
            surfaceTintColor: Colors.transparent,
            titleTextStyle: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          cardTheme: CardTheme(
            elevation: 10,
            shadowColor: const Color(0x1A000000),
            surfaceTintColor: Colors.transparent,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: outline),
            ),
            margin: const EdgeInsets.symmetric(vertical: 8),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            hintStyle: const TextStyle(color: muted),
            labelStyle: const TextStyle(color: muted),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: brandSeed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                vertical: 14,
                horizontal: 20,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: brandDark,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                vertical: 14,
                horizontal: 18,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: outline),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: brandDark,
              padding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 18,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              side: const BorderSide(color: outline),
            ),
          ),
          floatingActionButtonTheme: FloatingActionButtonThemeData(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Color(0xFFF7F2EC),
            indicatorColor: Color(0x260A6C74),
            labelTextStyle: MaterialStatePropertyAll(
              TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          snackBarTheme: const SnackBarThemeData(
            backgroundColor: Color(0xFF1F272E),
            contentTextStyle: TextStyle(color: Colors.white),
            behavior: SnackBarBehavior.floating,
          ),
        ),
        home: const AuthGate(),
      ),
    );
  }
}
