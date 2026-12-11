import 'package:flutter/material.dart';
import 'pages/connexion_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SiraSanteApp());
}

class SiraSanteApp extends StatelessWidget {
  const SiraSanteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SiraSanté',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087F5B),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      home: const ConnexionPage(),
    );
  }
}