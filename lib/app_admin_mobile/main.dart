import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:oenigma/app_admin_mobile/features/auth/screens/creator_auth_wrapper.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/config/env_config.dart';
import 'package:oenigma/core/utils/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR', null);
  await EnvConfig.initializeParse(storagePrefix: 'creator_');
  runApp(const ProviderScope(child: StudioCreatorApp()));
}

class StudioCreatorApp extends StatelessWidget {
  const StudioCreatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'O Enigma • Studio Creator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        primaryColor: AppColors.verdeVale,
        scaffoldBackgroundColor: EnigmaStudioTokens.bg,
        cardColor: EnigmaStudioTokens.surface,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.verdeVale,
          secondary: AppColors.amareloVale,
          surface: EnigmaStudioTokens.surface,
          onPrimary: Colors.white,
          onSecondary: Colors.black,
          onSurface: Colors.white,
        ),
        textTheme: GoogleFonts.interTextTheme(
          ThemeData.dark().textTheme,
        ).apply(bodyColor: Colors.white, displayColor: Colors.white),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: GoogleFonts.cinzel(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: Colors.white,
            letterSpacing: 0.8,
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.amareloVale,
          foregroundColor: Colors.black,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.verdeVale,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: GoogleFonts.cinzel(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ),
      home: const CreatorAuthWrapper(),
    );
  }
}
