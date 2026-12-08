import 'dart:convert';

import 'package:crud_estudiantes/data/estudiante_repositorio.dart';
import 'package:crud_estudiantes/database/database_helper.dart';
import 'package:crud_estudiantes/models/estudiante.dart';
import 'package:crud_estudiantes/services/api_exception.dart';
import 'package:crud_estudiantes/services/estudiantes_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Pruebas del repositorio: comprueban la regla del proyecto, que es
/// **la API manda**. Si el servidor falla, la cache local no debe cambiar.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    DatabaseHelper.rutaPersonalizada = inMemoryDatabasePath;
  });

  final DatabaseHelper db = DatabaseHelper.instancia;

  setUp(() async => db.eliminarTodos());
  tearDownAll(() async => db.cerrar());

  Estudiante demo({String codigo = '2026000001', String nombre = 'Angel'}) =>
      Estudiante(
        nombre: nombre,
        apellido: 'Llanos',
        correo: 'prueba.$codigo@tecsup.edu.pe',
        codigo: codigo,
        carrera: 'Diseno y Desarrollo de Software',
        fechaRegistro: DateTime(2026, 3, 15),
      );

  /// Repositorio con una API simulada por un manejador a medida.
  EstudianteRepositorio repoCon(
    Future<http.Response> Function(http.Request) manejador,
  ) {
    return EstudianteRepositorio(
      db: db,
      api: EstudiantesApi(cliente: MockClient(manejador)),
    );
  }

  http.Response json(Object o, [int codigo = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(o)), codigo,
          headers: {'content-type': 'application/json; charset=utf-8'});

  // ===========================================================================

  group('crear', () {
    test('guarda en la cache el apiId que devolvio el servidor', () async {
      final repo = repoCon((_) async => json({'id': 'remoto-1'}));

      await repo.crear(demo());

      final List<Estudiante> cache = await db.obtenerTodos();
      expect(cache.length, 1);
      expect(cache.single.apiId, 'remoto-1');
      expect(cache.single.sincronizado, isTrue);
    });

    test('si la API falla, NO deja nada en la cache local', () async {
      final repo = repoCon((_) async => json({'error': 'boom'}, 500));

      await expectLater(repo.crear(demo()), throwsA(isA<ApiException>()));

      expect(await db.obtenerTodos(), isEmpty);
    });
  });

  group('actualizar', () {
    test('si la API falla, la cache conserva el valor anterior', () async {
      // Primero se crea con exito.
      final repoOk = repoCon((_) async => json({'id': 'r1'}));
      await repoOk.crear(demo(nombre: 'Angel'));
      final Estudiante guardado = (await db.obtenerTodos()).single;

      // Ahora el servidor rechaza la actualizacion.
      final repoMal = repoCon((_) async => json({'error': 'no'}, 500));
      await expectLater(
        repoMal.actualizar(guardado.copyWith(nombre: 'Angela')),
        throwsA(isA<ApiException>()),
      );

      expect((await db.obtenerTodos()).single.nombre, 'Angel');
    });
  });

  group('eliminar', () {
    test('borra en la API y luego en la cache', () async {
      String? verbo;
      final repo = repoCon((http.Request r) async {
        verbo = r.method;
        return json({'id': 'r1'});
      });

      await repo.crear(demo());
      final Estudiante guardado = (await db.obtenerTodos()).single;
      await repo.eliminar(guardado);

      expect(verbo, 'DELETE');
      expect(await db.obtenerTodos(), isEmpty);
    });

    test('un 404 tambien limpia la copia local (ya no existe alla)', () async {
      final repoOk = repoCon((_) async => json({'id': 'r1'}));
      await repoOk.crear(demo());
      final Estudiante guardado = (await db.obtenerTodos()).single;

      final repo404 = repoCon((_) async => json({'error': 'no existe'}, 404));
      await repo404.eliminar(guardado);

      expect(await db.obtenerTodos(), isEmpty);
    });
  });

  group('sincronizar', () {
    test('reemplaza la cache con lo que responde la API', () async {
      // Se crean dos registros.
      int n = 0;
      final repoAlta = repoCon((_) async => json({'id': 'r${++n}'}));
      await repoAlta.crear(demo(codigo: '2026000001'));
      await repoAlta.crear(demo(codigo: '2026000002'));
      expect((await db.obtenerTodos()).length, 2);

      // La API ahora solo reconoce uno: el otro fue borrado en el servidor.
      final repoSync = repoCon((_) async => json([
            {
              'id': 'r1',
              'name': 'Angel Llanos',
              'data': {
                'nombre': 'Angel',
                'apellido': 'Llanos',
                'codigo': '2026000001',
                'carrera': 'Redes y Comunicaciones de Datos',
              },
            },
          ]));

      final ResultadoSync r = await repoSync.sincronizar();

      expect(r.descargados, 1);
      expect(r.desaparecidos, 1);

      final List<Estudiante> cache = await db.obtenerTodos();
      expect(cache.length, 1);
      // Y se queda con los datos del servidor, no con los locales.
      expect(cache.single.carrera, 'Redes y Comunicaciones de Datos');
    });

    test('sin ids guardados no llama a la API', () async {
      final repo = repoCon((_) async => fail('no debio llamar a la red'));
      final ResultadoSync r = await repo.sincronizar();
      expect(r.descargados, 0);
    });
  });
}
