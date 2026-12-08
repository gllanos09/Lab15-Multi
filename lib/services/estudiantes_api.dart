import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/estudiante.dart';
import 'api_exception.dart';

/// CRUD completo contra una API REST.
///
/// API usada: https://api.restful-api.dev/objects  (publica, sin API key)
///
///   | Operacion | Verbo HTTP | Ruta                  |
///   |-----------|------------|-----------------------|
///   | Crear     | POST       | /objects              |
///   | Leer      | GET        | /objects?id=..&id=..  |
///   | Leer uno  | GET        | /objects/{id}         |
///   | Actualizar| PUT        | /objects/{id}         |
///   | Eliminar  | DELETE     | /objects/{id}         |
///
/// La API guarda objetos genericos con la forma `{name, data:{...}}`, asi que
/// un estudiante se envia con el nombre completo en `name` y el resto de los
/// campos dentro de `data`.
///
/// Importante: `GET /objects` sin parametros devuelve solo los 13 objetos de
/// ejemplo de la API, no los que creamos nosotros. Por eso la app guarda
/// localmente el id que devuelve cada POST y los pide con `?id=..&id=..`.
class EstudiantesApi {
  EstudiantesApi({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  static const String _host = 'api.restful-api.dev';
  static const String _ruta = '/objects';
  static const Duration _tiempoLimite = Duration(seconds: 20);

  static const Map<String, String> _cabeceras = <String, String>{
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  // ===========================================================================
  //  C R E A T E   ->   POST /objects
  // ===========================================================================

  /// Envia el estudiante a la API y devuelve una copia con el `apiId`
  /// que asigno el servidor.
  Future<Estudiante> crear(Estudiante estudiante) async {
    final Uri url = Uri.https(_host, _ruta);

    final Map<String, dynamic> json = await _pedir(
      () => _cliente.post(
        url,
        headers: _cabeceras,
        body: jsonEncode(_aJsonApi(estudiante)),
      ),
      descripcion: 'crear el estudiante',
    );

    final String? id = json['id']?.toString();
    if (id == null || id.isEmpty) {
      throw const ApiException('La API no devolvio el id del nuevo registro.');
    }
    return estudiante.copyWith(apiId: id);
  }

  // ===========================================================================
  //  R E A D   ->   GET /objects?id=..  y  GET /objects/{id}
  // ===========================================================================

  /// Descarga varios estudiantes por su id remoto.
  ///
  /// Los ids que ya no existen en el servidor simplemente no vienen en la
  /// respuesta; quien llama puede comparar para detectar los borrados.
  Future<List<Estudiante>> obtenerPorIds(List<String> apiIds) async {
    if (apiIds.isEmpty) return <Estudiante>[];

    // Uri.https admite varios valores para la misma clave: ?id=a&id=b
    final Uri url = Uri.https(_host, _ruta, <String, List<String>>{
      'id': apiIds,
    });

    final dynamic json = await _pedir(
      () => _cliente.get(url, headers: _cabeceras),
      descripcion: 'leer los estudiantes',
      esperaLista: true,
    );

    return (json as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(_desdeJsonApi)
        .toList();
  }

  /// Descarga un estudiante por su id remoto.
  Future<Estudiante> obtenerUno(String apiId) async {
    final Uri url = Uri.https(_host, '$_ruta/$apiId');

    final Map<String, dynamic> json = await _pedir(
      () => _cliente.get(url, headers: _cabeceras),
      descripcion: 'leer el estudiante',
    );
    return _desdeJsonApi(json);
  }

  // ===========================================================================
  //  U P D A T E   ->   PUT /objects/{id}
  // ===========================================================================

  Future<Estudiante> actualizar(Estudiante estudiante) async {
    final String? apiId = estudiante.apiId;
    if (apiId == null) {
      throw const ApiException(
        'Este estudiante todavia no existe en la API, no se puede actualizar.',
      );
    }

    final Uri url = Uri.https(_host, '$_ruta/$apiId');

    await _pedir(
      () => _cliente.put(
        url,
        headers: _cabeceras,
        body: jsonEncode(_aJsonApi(estudiante)),
      ),
      descripcion: 'actualizar el estudiante',
    );
    return estudiante;
  }

  // ===========================================================================
  //  D E L E T E   ->   DELETE /objects/{id}
  // ===========================================================================

  Future<void> eliminar(String apiId) async {
    final Uri url = Uri.https(_host, '$_ruta/$apiId');

    await _pedir(
      () => _cliente.delete(url, headers: _cabeceras),
      descripcion: 'eliminar el estudiante',
    );
  }

  // ===========================================================================
  //  Infraestructura comun
  // ===========================================================================

  /// Ejecuta la peticion, valida el codigo HTTP y decodifica el JSON.
  ///
  /// Centralizar esto evita repetir el mismo try/catch en cada operacion.
  Future<dynamic> _pedir(
    Future<http.Response> Function() peticion, {
    required String descripcion,
    bool esperaLista = false,
  }) async {
    try {
      final http.Response r = await peticion().timeout(_tiempoLimite);

      if (r.statusCode < 200 || r.statusCode >= 300) {
        throw ApiException(
          r.statusCode == 404
              ? 'El registro ya no existe en el servidor.'
              : 'No se pudo $descripcion: la API respondio ${r.statusCode}.',
          codigo: r.statusCode,
        );
      }

      if (r.bodyBytes.isEmpty) return esperaLista ? <dynamic>[] : <String, dynamic>{};

      // utf8.decode explicito para no romper tildes ni enies.
      final dynamic cuerpo = jsonDecode(utf8.decode(r.bodyBytes));

      if (esperaLista && cuerpo is! List) {
        throw const ApiException('La API devolvio un formato inesperado.');
      }
      if (!esperaLista && cuerpo is! Map) {
        throw const ApiException('La API devolvio un formato inesperado.');
      }
      return cuerpo;
    } on SocketException {
      throw ApiException(
        'Sin conexion a internet. No se pudo $descripcion.',
      );
    } on TimeoutException {
      throw ApiException(
        'La API tardo demasiado en responder al $descripcion (mas de 20 s).',
      );
    } on FormatException {
      throw const ApiException('La respuesta de la API no es un JSON valido.');
    }
  }

  /// Estudiante -> cuerpo JSON que entiende la API.
  Map<String, dynamic> _aJsonApi(Estudiante e) {
    return <String, dynamic>{
      'name': e.nombreCompleto,
      'data': <String, dynamic>{
        'nombre': e.nombre,
        'apellido': e.apellido,
        'codigo': e.codigo,
        'correo': e.correo,
        'carrera': e.carrera,
        'activo': e.activo,
        'fotoUrl': e.fotoUrl,
        'fechaRegistro': e.fechaRegistro.toIso8601String(),
      },
    };
  }

  /// Respuesta JSON de la API -> Estudiante.
  Estudiante _desdeJsonApi(Map<String, dynamic> json) {
    final Map<String, dynamic> data =
        (json['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    // Si `data` viniera vacio, se parte el `name` para no perder el nombre.
    final List<String> partes = (json['name'] as String? ?? '').split(' ');

    return Estudiante(
      apiId: json['id']?.toString(),
      nombre: data['nombre'] as String? ?? (partes.isNotEmpty ? partes.first : ''),
      apellido: data['apellido'] as String? ??
          (partes.length > 1 ? partes.sublist(1).join(' ') : ''),
      codigo: data['codigo'] as String? ?? '',
      correo: data['correo'] as String? ?? '',
      carrera: data['carrera'] as String? ?? '',
      fotoUrl: data['fotoUrl'] as String?,
      activo: data['activo'] as bool? ?? true,
      fechaRegistro:
          DateTime.tryParse(data['fechaRegistro'] as String? ?? '') ??
              DateTime.now(),
    );
  }

  void cerrar() => _cliente.close();
}
