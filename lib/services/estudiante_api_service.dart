import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/estudiante.dart';
import '../utils/constantes.dart';

/// Servicio que CONSUME UNA API REST y devuelve objetos [Estudiante].
///
/// API usada: https://randomuser.me/api/  (publica, sin API key)
/// La API entrega nombres y fotos reales; a partir de ellos generamos
/// el correo institucional y el codigo de estudiante, para que los datos
/// importados cumplan las mismas validaciones que el formulario manual.
class EstudianteApiService {
  EstudianteApiService({http.Client? cliente})
      : _cliente = cliente ?? http.Client();

  // Se inyecta el cliente para poder hacer pruebas con un cliente falso.
  final http.Client _cliente;

  static const String _host = 'randomuser.me';
  static const String _ruta = '/api/';
  static const Duration _tiempoLimite = Duration(seconds: 15);

  final Random _aleatorio = Random();

  /// Descarga [cantidad] estudiantes desde la API.
  ///
  /// Lanza [ApiException] con un mensaje listo para mostrar al usuario.
  Future<List<Estudiante>> obtenerEstudiantes({int cantidad = 10}) async {
    // Uri.https arma la URL y codifica los parametros correctamente.
    final Uri url = Uri.https(_host, _ruta, <String, String>{
      'results': cantidad.toString(),
      'inc': 'name,email,picture,nat',
      // Nacionalidades de alfabeto latino. Sin esto la API tambien devuelve
      // nombres en persa, cirilico, etc., que al quitarles los caracteres
      // no validos para un correo quedarian vacios. Ademas, nombres en
      // espanol y portugues son mas realistas para un instituto peruano.
      'nat': 'es,mx,br',
      'noinfo': '',
    });

    try {
      final http.Response respuesta =
          await _cliente.get(url).timeout(_tiempoLimite);

      if (respuesta.statusCode != 200) {
        throw ApiException(
          'La API respondio con el codigo ${respuesta.statusCode}.',
        );
      }

      // utf8.decode evita que se rompan las tildes y la enie.
      final Map<String, dynamic> cuerpo =
          jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;

      final List<dynamic>? resultados = cuerpo['results'] as List<dynamic>?;
      if (resultados == null || resultados.isEmpty) {
        throw const ApiException('La API no devolvio resultados.');
      }

      return resultados
          .cast<Map<String, dynamic>>()
          .map(_mapearAEstudiante)
          .toList();
    } on SocketException {
      throw const ApiException(
        'Sin conexion a internet. Revisa tu red e intenta de nuevo.',
      );
    } on TimeoutException {
      throw const ApiException(
        'La API tardo demasiado en responder (mas de 15 s).',
      );
    } on FormatException {
      throw const ApiException('La respuesta de la API no es un JSON valido.');
    }
  }

  /// Convierte un elemento del JSON de la API en un [Estudiante].
  Estudiante _mapearAEstudiante(Map<String, dynamic> json) {
    final Map<String, dynamic> nombreJson =
        (json['name'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic> fotoJson =
        (json['picture'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    final String nombre = _capitalizar(nombreJson['first'] as String? ?? 'Sin');
    final String apellido =
        _capitalizar(nombreJson['last'] as String? ?? 'Nombre');
    final String codigo = _generarCodigo();

    return Estudiante(
      nombre: nombre,
      apellido: apellido,
      // Construimos el correo institucional en lugar de usar el de la API,
      // para que pase el validador de dominio @tecsup.edu.pe.
      correo: _generarCorreoInstitucional(nombre, apellido, codigo),
      codigo: codigo,
      carrera: AppConstantes
          .carreras[_aleatorio.nextInt(AppConstantes.carreras.length)],
      fotoUrl: fotoJson['large'] as String? ?? fotoJson['medium'] as String?,
      activo: true,
      fechaRegistro: DateTime.now(),
    );
  }

  /// nombre.apellido1234@tecsup.edu.pe  (sin tildes ni espacios)
  ///
  /// Si el nombre viene en un alfabeto no latino, al normalizarlo no queda
  /// ninguna letra usable. En ese caso se arma el correo con el codigo del
  /// estudiante, que siempre es unico, en vez de un literal repetido.
  String _generarCorreoInstitucional(
    String nombre,
    String apellido,
    String codigo,
  ) {
    final String n = _normalizar(nombre);
    final String a = _normalizar(apellido);

    if (n.isEmpty || a.isEmpty) {
      return 'estudiante$codigo${AppConstantes.dominioInstitucional}';
    }

    final int sufijo = 1000 + _aleatorio.nextInt(9000);
    return '$n.$a$sufijo${AppConstantes.dominioInstitucional}';
  }

  /// Codigo de 10 digitos: anio de ingreso + 6 digitos aleatorios.
  String _generarCodigo() {
    final int anio = DateTime.now().year; // 4 digitos
    final String resto =
        _aleatorio.nextInt(999999).toString().padLeft(6, '0'); // 6 digitos
    return '$anio$resto';
  }

  /// Tabla de equivalencias para quitar tildes y caracteres especiales.
  static const Map<String, String> _acentos = <String, String>{
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    'ñ': 'n', 'ç': 'c',
  };

  /// Quita tildes y espacios, y pasa todo a minusculas.
  String _normalizar(String texto) {
    String salida = texto.toLowerCase().trim();

    _acentos.forEach((String acentuada, String simple) {
      salida = salida.replaceAll(acentuada, simple);
    });

    // Deja solo letras y numeros (fuera apostrofes, guiones y espacios).
    // Un nombre en otro alfabeto queda vacio: lo resuelve quien llama.
    return salida.replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  String _capitalizar(String texto) {
    final String limpio = texto.trim();
    if (limpio.isEmpty) return limpio;
    return limpio[0].toUpperCase() + limpio.substring(1).toLowerCase();
  }

  /// Libera el cliente HTTP.
  void cerrar() => _cliente.close();
}

/// Error de la capa de red, con mensaje apto para el usuario.
class ApiException implements Exception {
  final String mensaje;
  const ApiException(this.mensaje);

  @override
  String toString() => mensaje;
}
