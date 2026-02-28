import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/dashboard_screen.dart';

import 'services/api_service.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [Provider(create: (_) => ApiService())],
      child: const SketchColorApp(),
    ),
  );
}

class SketchColorApp extends StatelessWidget {
  const SketchColorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sketch Color App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/dashboard': (context) => const DashboardScreen(),
        // '/coloring': (context) => const ColoringScreen(),
      },
      debugShowCheckedModeBanner: false,
    );
  }
}
