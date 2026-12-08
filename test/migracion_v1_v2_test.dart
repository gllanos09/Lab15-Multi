import 'dart:io';

import 'package:crud_estudiantes/database/database_helper.dart';
import 'package:crud_estudiantes/models/estudiante.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Prueba de la migracion de la base de datos (version 1 -> version 2).
///
/// Es el caso real de este laboratorio: un usuario que ya tenia la app del
/// Lab 15 instalada actualiza a la version que usa la API. Su base existente
/// no tiene la columna `api_id` y NO debe perder los datos al actualizarse.
void main() {
  late Directory carpeta;
  late String ruta;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    carpeta = await Directory.systemTemp.createTemp('migracion_test');
    ruta = p.join(carpeta.path, 'estudiantes.db');

    // --- Se fabrica una base con el esquema EXACTO de la version 1 -------
    final Database v1 = await databaseFactory.openDatabase(
      ruta,
      options: OpenDatabaseOptions(version: 1, onCreate: (Database d, int _) async {
        await d.execute(
          'CREATE TABLE estudiantes ('
          '  id             INTEGER PRIMARY KEY AUTOINCREMENT,'
          '  nombre         TEXT    NOT NULL,'
          '  apellido       TEXT    NOT NULL,'
          '  correo         TEXT    NOT NULL,'
          '  codigo         TEXT    NOT NULL UNIQUE,'
          '  carrera        TEXT    NOT NULL,'
          '  foto_url       TEXT,'
          '  activo         INTEGER NOT NULL DEFAULT 1,'
          '  fecha_registro TEXT    NOT NULL'
          ')',
        );
      }),
    );
    await v1.insert('estudiantes', <String, Object?>{
      'nombre': 'Angel',
      'apellido': 'Llanos',
      'correo': 'angel.llanos@tecsup.edu.pe',
      'codigo': '2026000001',
      'carrera': 'Diseno y Desarrollo de Software',
      'activo': 1,
      'fecha_registro': DateTime(2026, 3, 15).toIso8601String(),
    });
    await v1.close();

    DatabaseHelper.rutaPersonalizada = ruta;
  });

  tearDown(() async {
    await DatabaseHelper.instancia.cerrar();
    DatabaseHelper.rutaPersonalizada = null;
    if (carpeta.existsSync()) carpeta.deleteSync(recursive: true);
  });

  test('al abrir con la version 2 se agrega la columna api_id', () async {
    final Database db = await DatabaseHelper.instancia.database;

    expect(await db.getVersion(), 2);

    final List<Map<String, Object?>> columnas =
        await db.rawQuery('PRAGMA table_info(${Estudiante.tabla})');
    final List<String> nombres =
        columnas.map((c) => c['name'] as String).toList();

    expect(nombres, contains(Estudiante.colApiId));
  });

  test('los datos que ya existian NO se pierden', () async {
    final List<Estudiante> lista =
        await DatabaseHelper.instancia.obtenerTodos();

    expect(lista.length, 1);
    expect(lista.single.codigo, '2026000001');
    expect(lista.single.nombreCompleto, 'Angel Llanos');
    // El registro viejo todavia no vive en la API: api_id queda nulo.
    expect(lista.single.apiId, isNull);
    expect(lista.single.sincronizado, isFalse);
  });

  test('tras migrar se puede guardar un api_id en el registro antiguo',
      () async {
    final DatabaseHelper db = DatabaseHelper.instancia;
    final Estudiante viejo = (await db.obtenerTodos()).single;

    await db.actualizar(viejo.copyWith(apiId: 'remoto-123'));

    expect((await db.obtenerTodos()).single.apiId, 'remoto-123');
  });
}
