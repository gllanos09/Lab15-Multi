import 'package:crud_estudiantes/database/database_helper.dart';
import 'package:crud_estudiantes/models/estudiante.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Pruebas del CRUD en SQLite (sesion S11).
///
/// En el escritorio, sqflite necesita el motor nativo `sqflite_common_ffi`.
/// Con `databaseFactory = databaseFactoryFfi` el mismo DatabaseHelper
/// funciona en los tests sin cambiar una sola linea del codigo de la app.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Base de datos en memoria: aisla este archivo de los demas,
    // porque flutter test corre los archivos en paralelo.
    DatabaseHelper.rutaPersonalizada = inMemoryDatabasePath;
  });

  final DatabaseHelper db = DatabaseHelper.instancia;

  /// Cada prueba arranca con la tabla vacia.
  setUp(() async {
    await db.eliminarTodos();
  });

  tearDownAll(() async {
    await db.cerrar();
  });

  Estudiante nuevoEstudiante({
    String codigo = '2026000001',
    String nombre = 'Angel',
    String apellido = 'Llanos',
    bool activo = true,
  }) {
    return Estudiante(
      nombre: nombre,
      apellido: apellido,
      correo: 'prueba.$codigo@tecsup.edu.pe',
      codigo: codigo,
      carrera: 'Diseno y Desarrollo de Software',
      activo: activo,
      fechaRegistro: DateTime(2026, 3, 15),
    );
  }

  // ===========================================================================

  group('CREATE', () {
    test('insertar devuelve un id mayor que cero', () async {
      final int id = await db.insertar(nuevoEstudiante());
      expect(id, greaterThan(0));
    });

    test('insertar un codigo repetido lanza CodigoDuplicadoException',
        () async {
      await db.insertar(nuevoEstudiante(codigo: '2026000123'));

      expect(
        () => db.insertar(nuevoEstudiante(codigo: '2026000123')),
        throwsA(isA<CodigoDuplicadoException>()),
      );
    });

    test('insertarVarios omite los codigos ya existentes', () async {
      await db.insertar(nuevoEstudiante(codigo: '2026000001'));

      final int insertados = await db.insertarVarios(<Estudiante>[
        nuevoEstudiante(codigo: '2026000001'), // repetido -> se ignora
        nuevoEstudiante(codigo: '2026000002'),
        nuevoEstudiante(codigo: '2026000003'),
      ]);

      expect(insertados, 2);
      final List<Estudiante> todos = await db.obtenerTodos();
      expect(todos.length, 3);
    });
  });

  group('READ', () {
    test('obtenerTodos devuelve la lista ordenada por apellido', () async {
      await db.insertar(
        nuevoEstudiante(codigo: '2026000001', apellido: 'Zamora'),
      );
      await db.insertar(
        nuevoEstudiante(codigo: '2026000002', apellido: 'Alvarez'),
      );

      final List<Estudiante> lista = await db.obtenerTodos();

      expect(lista.first.apellido, 'Alvarez');
      expect(lista.last.apellido, 'Zamora');
    });

    test('obtenerTodos con filtro busca por nombre, codigo o correo',
        () async {
      await db.insertar(
        nuevoEstudiante(codigo: '2026000001', nombre: 'Mariana'),
      );
      await db.insertar(
        nuevoEstudiante(codigo: '2026000002', nombre: 'Carlos'),
      );

      expect((await db.obtenerTodos(filtro: 'mari')).length, 1);
      expect((await db.obtenerTodos(filtro: '2026000002')).length, 1);
      expect((await db.obtenerTodos(filtro: 'tecsup')).length, 2);
      expect((await db.obtenerTodos(filtro: 'nadie')).length, 0);
    });

    test('obtenerPorId devuelve null cuando el id no existe', () async {
      expect(await db.obtenerPorId(99999), isNull);
    });

    test('los campos sobreviven el viaje de ida y vuelta a SQLite', () async {
      final int id = await db.insertar(nuevoEstudiante(activo: false));
      final Estudiante? guardado = await db.obtenerPorId(id);

      expect(guardado, isNotNull);
      expect(guardado!.nombre, 'Angel');
      expect(guardado.activo, isFalse); // INTEGER 0 -> bool false
      expect(guardado.fechaRegistro, DateTime(2026, 3, 15));
    });

    test('existeCodigo ignora al propio registro cuando se edita', () async {
      final int id = await db.insertar(nuevoEstudiante(codigo: '2026000777'));

      expect(await db.existeCodigo('2026000777'), isTrue);
      expect(await db.existeCodigo('2026000777', excluirId: id), isFalse);
    });

    test('contarPorCarrera agrupa correctamente', () async {
      await db.insertar(nuevoEstudiante(codigo: '2026000001'));
      await db.insertar(nuevoEstudiante(codigo: '2026000002'));

      final Map<String, int> conteo = await db.contarPorCarrera();

      expect(conteo['Diseno y Desarrollo de Software'], 2);
    });

    test('obtenerResumen cuenta totales, activos e inactivos', () async {
      await db.insertar(nuevoEstudiante(codigo: '2026000001'));
      await db.insertar(nuevoEstudiante(codigo: '2026000002', activo: false));

      final ResumenEstudiantes resumen = await db.obtenerResumen();

      expect(resumen.total, 2);
      expect(resumen.activos, 1);
      expect(resumen.inactivos, 1);
    });
  });

  group('UPDATE', () {
    test('actualizar cambia los datos guardados', () async {
      final int id = await db.insertar(nuevoEstudiante());
      final Estudiante original = (await db.obtenerPorId(id))!;

      final int filas = await db.actualizar(
        original.copyWith(nombre: 'Angela', carrera: 'Electronica Industrial'),
      );

      expect(filas, 1);
      final Estudiante actualizado = (await db.obtenerPorId(id))!;
      expect(actualizado.nombre, 'Angela');
      expect(actualizado.carrera, 'Electronica Industrial');
      expect(actualizado.codigo, original.codigo); // lo demas no cambia
    });

    test('cambiarEstado alterna el campo activo', () async {
      final int id = await db.insertar(nuevoEstudiante());

      await db.cambiarEstado(id, activo: false);
      expect((await db.obtenerPorId(id))!.activo, isFalse);

      await db.cambiarEstado(id, activo: true);
      expect((await db.obtenerPorId(id))!.activo, isTrue);
    });
  });

  group('DELETE', () {
    test('eliminar borra solo el registro indicado', () async {
      final int id1 = await db.insertar(nuevoEstudiante(codigo: '2026000001'));
      await db.insertar(nuevoEstudiante(codigo: '2026000002'));

      final int filas = await db.eliminar(id1);

      expect(filas, 1);
      expect(await db.obtenerPorId(id1), isNull);
      expect((await db.obtenerTodos()).length, 1);
    });

    test('eliminar un id inexistente no borra nada', () async {
      expect(await db.eliminar(99999), 0);
    });

    test('eliminarTodos vacia la tabla', () async {
      await db.insertar(nuevoEstudiante(codigo: '2026000001'));
      await db.insertar(nuevoEstudiante(codigo: '2026000002'));

      final int borrados = await db.eliminarTodos();

      expect(borrados, 2);
      expect((await db.obtenerTodos()).isEmpty, isTrue);
    });
  });
}
