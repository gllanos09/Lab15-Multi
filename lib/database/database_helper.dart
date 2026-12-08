import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/estudiante.dart';

/// Capa de acceso a datos (SQLite).
///
/// Patron Singleton: existe una sola instancia y una sola conexion abierta
/// a la base de datos durante toda la vida de la app.
///
///   final db = DatabaseHelper.instancia;
class DatabaseHelper {
  // ---------------------------------------------------------------------------
  // Singleton
  // ---------------------------------------------------------------------------
  DatabaseHelper._privado();
  static final DatabaseHelper instancia = DatabaseHelper._privado();

  static const String _nombreArchivo = 'estudiantes.db';
  static const int _version = 2;

  Database? _db;

  /// Ruta alternativa de la base de datos, solo para las pruebas.
  ///
  /// Cada archivo de test la apunta a `inMemoryDatabasePath` para quedar
  /// aislado: `flutter test` corre los archivos en paralelo y, si todos
  /// usaran el mismo .db, se borrarian los datos entre ellos.
  @visibleForTesting
  static String? rutaPersonalizada;

  /// Devuelve la conexion. La primera vez abre (o crea) el archivo .db.
  Future<Database> get database async {
    _db ??= await _abrirBaseDatos();
    return _db!;
  }

  Future<Database> _abrirBaseDatos() async {
    // getDatabasesPath() devuelve la carpeta privada de la app en el
    // dispositivo. join() arma la ruta de forma correcta en cada SO.
    final String rutaCompleta = rutaPersonalizada ??
        p.join(await getDatabasesPath(), _nombreArchivo);

    return openDatabase(
      rutaCompleta,
      version: _version,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Se ejecuta UNA sola vez: cuando el archivo .db todavia no existe.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute(
      'CREATE TABLE ${Estudiante.tabla} ('
      '  ${Estudiante.colId}            INTEGER PRIMARY KEY AUTOINCREMENT,'
      '  ${Estudiante.colApiId}         TEXT,'
      '  ${Estudiante.colNombre}        TEXT    NOT NULL,'
      '  ${Estudiante.colApellido}      TEXT    NOT NULL,'
      '  ${Estudiante.colCorreo}        TEXT    NOT NULL,'
      '  ${Estudiante.colCodigo}        TEXT    NOT NULL UNIQUE,'
      '  ${Estudiante.colCarrera}       TEXT    NOT NULL,'
      '  ${Estudiante.colFotoUrl}       TEXT,'
      '  ${Estudiante.colActivo}        INTEGER NOT NULL DEFAULT 1,'
      '  ${Estudiante.colFechaRegistro} TEXT    NOT NULL'
      ')',
    );

    // Indice para acelerar las busquedas por apellido.
    await db.execute(
      'CREATE INDEX idx_estudiante_apellido '
      'ON ${Estudiante.tabla} (${Estudiante.colApellido})',
    );
  }

  /// Se ejecuta cuando se sube el numero de [_version].
  ///
  /// Version 2: la app paso de guardar los datos solo en SQLite a tenerlos
  /// en una API REST. Se agrega `api_id` para recordar el id remoto de cada
  /// estudiante, que es el que identifica el registro en el servidor.
  Future<void> _onUpgrade(Database db, int anterior, int nuevo) async {
    if (anterior < 2) {
      await db.execute(
        'ALTER TABLE ${Estudiante.tabla} '
        'ADD COLUMN ${Estudiante.colApiId} TEXT',
      );
    }
  }

  // ===========================================================================
  //  C R E A T E
  // ===========================================================================

  /// Inserta un estudiante y devuelve el id generado por SQLite.
  /// Lanza [CodigoDuplicadoException] si el codigo ya existe (columna UNIQUE).
  Future<int> insertar(Estudiante estudiante) async {
    final Database db = await database;
    try {
      final Map<String, Object?> datos = estudiante.toMap()
        ..remove(Estudiante.colId); // dejamos que SQLite asigne el id
      return await db.insert(Estudiante.tabla, datos);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw CodigoDuplicadoException(estudiante.codigo);
      }
      rethrow;
    }
  }

  /// Inserta muchos estudiantes en una sola transaccion (import desde la API).
  /// Usa `batch` para no abrir una transaccion por cada fila.
  /// Devuelve cuantos se insertaron realmente (ignora los codigos repetidos).
  Future<int> insertarVarios(List<Estudiante> estudiantes) async {
    final Database db = await database;
    final Batch lote = db.batch();

    for (final Estudiante e in estudiantes) {
      lote.insert(
        Estudiante.tabla,
        e.toMap()..remove(Estudiante.colId),
        conflictAlgorithm: ConflictAlgorithm.ignore, // salta duplicados
      );
    }

    final List<Object?> resultados = await lote.commit(noResult: false);
    // Con ConflictAlgorithm.ignore, una fila ignorada devuelve 0.
    return resultados.where((Object? r) => r is int && r > 0).length;
  }

  // ===========================================================================
  //  R E A D
  // ===========================================================================

  /// Lista los estudiantes. Si [filtro] no esta vacio, busca por nombre,
  /// apellido, codigo o correo usando LIKE.
  Future<List<Estudiante>> obtenerTodos({String filtro = ''}) async {
    final Database db = await database;
    final String texto = filtro.trim();

    final List<Map<String, Object?>> filas = await db.query(
      Estudiante.tabla,
      where: texto.isEmpty
          ? null
          : '${Estudiante.colNombre}   LIKE ? OR '
              '${Estudiante.colApellido} LIKE ? OR '
              '${Estudiante.colCodigo}   LIKE ? OR '
              '${Estudiante.colCorreo}   LIKE ?',
      // Los `?` evitan inyeccion SQL: nunca concatenar texto del usuario.
      whereArgs: texto.isEmpty ? null : List<String>.filled(4, '%$texto%'),
      orderBy: '${Estudiante.colApellido} ASC, ${Estudiante.colNombre} ASC',
    );

    return filas.map(Estudiante.fromMap).toList();
  }

  /// Busca un estudiante por su id. Devuelve null si no existe.
  Future<Estudiante?> obtenerPorId(int id) async {
    final Database db = await database;
    final List<Map<String, Object?>> filas = await db.query(
      Estudiante.tabla,
      where: '${Estudiante.colId} = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return Estudiante.fromMap(filas.first);
  }

  /// Valida que el codigo no este repetido antes de guardar.
  /// [excluirId] se usa al editar, para no compararse consigo mismo.
  Future<bool> existeCodigo(String codigo, {int? excluirId}) async {
    final Database db = await database;
    final List<Map<String, Object?>> filas = await db.query(
      Estudiante.tabla,
      columns: <String>[Estudiante.colId],
      where: excluirId == null
          ? '${Estudiante.colCodigo} = ?'
          : '${Estudiante.colCodigo} = ? AND ${Estudiante.colId} <> ?',
      whereArgs:
          excluirId == null ? <Object?>[codigo] : <Object?>[codigo, excluirId],
      limit: 1,
    );
    return filas.isNotEmpty;
  }

  /// Devuelve los ids remotos guardados, para pedirselos a la API.
  Future<List<String>> obtenerApiIds() async {
    final Database db = await database;
    final List<Map<String, Object?>> filas = await db.query(
      Estudiante.tabla,
      columns: <String>[Estudiante.colApiId],
      where: '${Estudiante.colApiId} IS NOT NULL',
      orderBy: '${Estudiante.colId} ASC',
    );
    return filas
        .map((Map<String, Object?> f) => f[Estudiante.colApiId] as String)
        .toList();
  }

  /// Reemplaza por completo la cache local con lo que respondio la API.
  ///
  /// Va dentro de una transaccion: si algo falla a mitad, la tabla queda
  /// como estaba y nunca se ve una lista a medio escribir.
  Future<void> reemplazarCache(List<Estudiante> estudiantes) async {
    final Database db = await database;
    await db.transaction((Transaction txn) async {
      await txn.delete(Estudiante.tabla);
      for (final Estudiante e in estudiantes) {
        await txn.insert(
          Estudiante.tabla,
          e.toMap()..remove(Estudiante.colId),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  /// Elimina la copia local de un registro usando su id remoto.
  Future<int> eliminarPorApiId(String apiId) async {
    final Database db = await database;
    return db.delete(
      Estudiante.tabla,
      where: '${Estudiante.colApiId} = ?',
      whereArgs: <Object?>[apiId],
    );
  }

  /// Cuenta cuantos estudiantes hay por carrera (GROUP BY).
  /// Devuelve un mapa { carrera: cantidad } ordenado de mayor a menor.
  Future<Map<String, int>> contarPorCarrera() async {
    final Database db = await database;
    final List<Map<String, Object?>> filas = await db.rawQuery(
      'SELECT ${Estudiante.colCarrera} AS carrera, COUNT(*) AS total '
      'FROM ${Estudiante.tabla} '
      'GROUP BY ${Estudiante.colCarrera} '
      'ORDER BY total DESC, carrera ASC',
    );

    return <String, int>{
      for (final Map<String, Object?> f in filas)
        (f['carrera'] as String? ?? 'Sin carrera'): (f['total'] as int? ?? 0),
    };
  }

  /// Total de estudiantes y cuantos estan activos (para la cabecera).
  Future<ResumenEstudiantes> obtenerResumen() async {
    final Database db = await database;
    final List<Map<String, Object?>> filas = await db.rawQuery(
      'SELECT COUNT(*) AS total, '
      'SUM(CASE WHEN ${Estudiante.colActivo} = 1 THEN 1 ELSE 0 END) AS activos '
      'FROM ${Estudiante.tabla}',
    );

    final Map<String, Object?> fila = filas.first;
    return ResumenEstudiantes(
      total: (fila['total'] as int?) ?? 0,
      activos: (fila['activos'] as int?) ?? 0,
    );
  }

  // ===========================================================================
  //  U P D A T E
  // ===========================================================================

  /// Actualiza un estudiante existente. Devuelve cuantas filas cambiaron.
  Future<int> actualizar(Estudiante estudiante) async {
    assert(estudiante.id != null, 'No se puede actualizar sin id');
    final Database db = await database;
    try {
      return await db.update(
        Estudiante.tabla,
        estudiante.toMap(),
        where: '${Estudiante.colId} = ?',
        whereArgs: <Object?>[estudiante.id],
      );
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw CodigoDuplicadoException(estudiante.codigo);
      }
      rethrow;
    }
  }

  /// Cambia solo el estado activo/inactivo (para el Switch de la tarjeta).
  Future<int> cambiarEstado(int id, {required bool activo}) async {
    final Database db = await database;
    return db.update(
      Estudiante.tabla,
      <String, Object?>{Estudiante.colActivo: activo ? 1 : 0},
      where: '${Estudiante.colId} = ?',
      whereArgs: <Object?>[id],
    );
  }

  // ===========================================================================
  //  D E L E T E
  // ===========================================================================

  /// Elimina un estudiante por id. Devuelve cuantas filas se borraron.
  Future<int> eliminar(int id) async {
    final Database db = await database;
    return db.delete(
      Estudiante.tabla,
      where: '${Estudiante.colId} = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Vacia la tabla completa (opcion "Borrar todo" del menu).
  Future<int> eliminarTodos() async {
    final Database db = await database;
    return db.delete(Estudiante.tabla);
  }

  /// Cierra la conexion. Util en los tests.
  Future<void> cerrar() async {
    await _db?.close();
    _db = null;
  }
}

/// Resultado de [DatabaseHelper.obtenerResumen].
class ResumenEstudiantes {
  final int total;
  final int activos;
  const ResumenEstudiantes({required this.total, required this.activos});

  int get inactivos => total - activos;
}

/// Error de negocio: el codigo de estudiante ya esta registrado.
class CodigoDuplicadoException implements Exception {
  final String codigo;
  const CodigoDuplicadoException(this.codigo);

  @override
  String toString() => 'El codigo $codigo ya esta registrado.';
}
