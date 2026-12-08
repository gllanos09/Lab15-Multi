import '../database/database_helper.dart';
import '../models/estudiante.dart';
import '../services/api_exception.dart';
import '../services/estudiantes_api.dart';
import '../services/randomuser_api.dart';

/// Resultado de una sincronizacion con la API.
class ResultadoSync {
  /// Cuantos estudiantes quedaron en la cache despues de sincronizar.
  final int descargados;

  /// Cuantos habia guardados localmente que la API ya no reconoce.
  /// Pasa cuando alguien los borro desde otro dispositivo.
  final int desaparecidos;

  const ResultadoSync({required this.descargados, required this.desaparecidos});
}

/// Coordina la API REST con la cache local de SQLite.
///
/// Regla del proyecto: **la API es la fuente de verdad**.
///  - Toda escritura (crear, actualizar, eliminar) va primero al servidor.
///    Si el servidor falla, la cache local no se toca y el error sube a la UI.
///  - SQLite guarda una copia para que la lista se vea al instante y siga
///    disponible sin internet, y sobre todo para recordar los `api_id`:
///    la API no permite listar los objetos propios sin conocer sus ids.
class EstudianteRepositorio {
  EstudianteRepositorio({
    DatabaseHelper? db,
    EstudiantesApi? api,
    RandomUserApi? generador,
  })  : _db = db ?? DatabaseHelper.instancia,
        _api = api ?? EstudiantesApi(),
        _generador = generador ?? RandomUserApi();

  final DatabaseHelper _db;
  final EstudiantesApi _api;
  final RandomUserApi _generador;

  // ===========================================================================
  //  Lectura
  // ===========================================================================

  /// Lee de la cache local. Es instantaneo y funciona sin red.
  Future<List<Estudiante>> listar({String filtro = ''}) {
    return _db.obtenerTodos(filtro: filtro);
  }

  Future<ResumenEstudiantes> resumen() => _db.obtenerResumen();

  Future<Map<String, int>> conteoPorCarrera() => _db.contarPorCarrera();

  /// Vuelve a pedirle a la API todos los registros que conocemos y
  /// reemplaza la cache con lo que responda.
  ///
  /// Los ids que la API ya no devuelve se consideran borrados y salen
  /// tambien de la cache local.
  Future<ResultadoSync> sincronizar() async {
    final List<String> ids = await _db.obtenerApiIds();
    if (ids.isEmpty) {
      return const ResultadoSync(descargados: 0, desaparecidos: 0);
    }

    final List<Estudiante> remotos = await _api.obtenerPorIds(ids);
    await _db.reemplazarCache(remotos);

    return ResultadoSync(
      descargados: remotos.length,
      desaparecidos: ids.length - remotos.length,
    );
  }

  // ===========================================================================
  //  Escritura: primero la API, despues la cache
  // ===========================================================================

  /// POST a la API y, si responde bien, guarda la copia local.
  Future<Estudiante> crear(Estudiante estudiante) async {
    final Estudiante creado = await _api.crear(estudiante);
    final int idLocal = await _db.insertar(creado);
    return creado.copyWith(id: idLocal);
  }

  /// PUT a la API y, si responde bien, actualiza la copia local.
  Future<void> actualizar(Estudiante estudiante) async {
    await _api.actualizar(estudiante);
    await _db.actualizar(estudiante);
  }

  /// DELETE en la API y, si responde bien, borra la copia local.
  ///
  /// Si el servidor contesta 404 el registro ya no existe alla, asi que
  /// tambien se limpia localmente en vez de dejar un huerfano.
  Future<void> eliminar(Estudiante estudiante) async {
    final String? apiId = estudiante.apiId;

    if (apiId != null) {
      try {
        await _api.eliminar(apiId);
      } on ApiException catch (e) {
        if (!e.noEncontrado) rethrow;
      }
    }
    if (estudiante.id != null) await _db.eliminar(estudiante.id!);
  }

  /// Cambia solo el estado activo/inactivo. Tambien pasa por la API.
  Future<void> cambiarEstado(Estudiante estudiante, {required bool activo}) {
    return actualizar(estudiante.copyWith(activo: activo));
  }

  /// Borra todo: primero en el servidor, despues la cache local.
  /// Devuelve cuantos se eliminaron.
  Future<int> eliminarTodos() async {
    final List<Estudiante> locales = await _db.obtenerTodos();
    for (final Estudiante e in locales) {
      if (e.apiId == null) continue;
      try {
        await _api.eliminar(e.apiId!);
      } on ApiException catch (ex) {
        if (!ex.noEncontrado) rethrow;
      }
    }
    return _db.eliminarTodos();
  }

  // ===========================================================================
  //  Datos de ejemplo
  // ===========================================================================

  /// Genera estudiantes con randomuser.me y los sube uno a uno a la API.
  /// Devuelve cuantos quedaron realmente creados.
  Future<int> importarDeEjemplo({int cantidad = 8}) async {
    final List<Estudiante> generados =
        await _generador.obtenerEstudiantes(cantidad: cantidad);

    int creados = 0;
    for (final Estudiante e in generados) {
      // Un codigo repetido rompe la restriccion UNIQUE de la cache local.
      if (await _db.existeCodigo(e.codigo)) continue;
      await crear(e);
      creados++;
    }
    return creados;
  }

  void cerrar() {
    _api.cerrar();
    _generador.cerrar();
  }
}
