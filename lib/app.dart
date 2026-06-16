import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme.dart';
import 'core/app_state.dart';
import 'screens/onboarding_screen.dart';

class SmartFlowApp extends ConsumerWidget {
  const SmartFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);

    return MaterialApp(
      title: 'SmartFlow',
      theme: AppTheme.lightTheme,      
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      debugShowCheckedModeBanner: false,
      home: const OnboardingScreen(),
    );
  }
}