import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:universal_platform/universal_platform.dart';

/// Prepara el motor de SQLite segun la plataforma (sesion S15).
///
/// - Android / iOS : `sqflite` ya trae el motor nativo, no hay nada que hacer.
/// - Web           : el navegador no tiene SQLite, asi que se usa una version
///                   compilada a WebAssembly (`sqlite3.wasm`) que corre dentro
///                   de un Web Worker.
///
/// Debe llamarse en `main()` ANTES de `runApp`.
Future<void> inicializarBaseDatos() async {
  if (UniversalPlatform.isWeb) {
    // Los archivos sqflite_sw.js y sqlite3.wasm viven en la carpeta web/.
    // Se instalan con:  dart run sqflite_common_ffi_web:setup
    databaseFactory = databaseFactoryFfiWeb;
  }
  // En Android y iOS no se cambia nada: sqflite usa el SQLite del sistema.
}
