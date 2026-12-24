import 'package:material_ui/material_ui.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'package:nextfind/helpers/networking.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nextfind/page_moves.dart';

import 'dart:io';
import 'package:flutter/services.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor:
        Colors.transparent, // Makes status bar background transparent
    statusBarIconBrightness: Brightness.light, // White icons for Android
    statusBarBrightness: Brightness.dark, // White text/icons for iOS
  ));

  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Next Find',

      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        textSelectionTheme: TextSelectionThemeData(
          // Highlight fill behind selected text (often semi-transparent)
          selectionColor: AppColors.secondaryText.withValues(alpha: 0.4),
          // Teardrop / drag handles
          selectionHandleColor: AppColors.highlightText,
          // Blinking cursor color
          cursorColor: AppColors.highlightText,
        ),
        primaryColor: AppColors.primary,
        scaffoldBackgroundColor: AppColors.background,
        fontFamily: 'Montserrat',
        iconTheme: const IconThemeData(
          color: AppColors.text, // Changes back arrow color globally
        ),
        appBarTheme: const AppBarTheme(
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        tooltipTheme: TooltipThemeData(
          showDuration: const Duration(seconds: 3),
          decoration: BoxDecoration(
            color: AppColors.text, // Background color of the tooltip bubble
            borderRadius: BorderRadius.circular(8.0), // Rounded corners
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontFamily: "Montserrat",
            color: AppColors.background, // Text color inside the tooltip
            fontSize: 15.0, // Font size
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          preferBelow: false, // Decides whether it shows above or below the bar
        ),
      ),
      themeMode: ThemeMode.dark,
      // home: const HomePage(),
      routerConfig: router,
    );
  }
}


