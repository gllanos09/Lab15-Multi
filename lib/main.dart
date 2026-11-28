import 'package:flutter/material.dart';

import 'database/inicializar_db.dart';
import 'screens/login_screen.dart';
import 'utils/constantes.dart';

Future<void> main() async {
  // Necesario antes de usar plugins (sqflite) dentro de main().
  WidgetsFlutterBinding.ensureInitialized();

  // Configura el motor de SQLite de la plataforma actual.
  await inicializarBaseDatos();

  runApp(const CrudEstudiantesApp());
}

class CrudEstudiantesApp extends StatelessWidget {
  const CrudEstudiantesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstantes.nombreApp,
      debugShowCheckedModeBanner: false,
      theme: _construirTema(Brightness.light),
      darkTheme: _construirTema(Brightness.dark),
      home: const LoginScreen(),
    );
  }

  /// Un solo metodo genera el tema claro y el oscuro.
  ThemeData _construirTema(Brightness brillo) {
    final ColorScheme esquema = ColorScheme.fromSeed(
      seedColor: AppColores.primario,
      brightness: brillo,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColores.primario,
        foregroundColor: Colors.white,
        elevation: 2,
        centerTitle: false,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColores.primario,
        foregroundColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
