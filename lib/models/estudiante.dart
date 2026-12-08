/// Modelo de dominio: representa una fila de la tabla `estudiantes`.
///
/// Es inmutable (todos los campos son `final`). Para "modificar" un
/// estudiante se usa [copyWith], que devuelve una copia nueva.
class Estudiante {
  final int? id; // null cuando el estudiante aun no se ha guardado en SQLite.

  /// Id que le asigno la API REST. Es la identidad real del registro:
  /// SQLite solo guarda una copia local para poder listar sin red.
  final String? apiId;
  final String nombre;
  final String apellido;
  final String correo;
  final String codigo;
  final String carrera;
  final String? fotoUrl;
  final bool activo;
  final DateTime fechaRegistro;

  const Estudiante({
    this.id,
    this.apiId,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.codigo,
    required this.carrera,
    this.fotoUrl,
    this.activo = true,
    required this.fechaRegistro,
  });

  // ---------------------------------------------------------------------------
  // Propiedades calculadas (no se guardan en la base de datos)
  // ---------------------------------------------------------------------------

  String get nombreCompleto => '$nombre $apellido';

  /// Iniciales para mostrar en el avatar cuando no hay foto.
  String get iniciales {
    final String a = nombre.isNotEmpty ? nombre[0] : '';
    final String b = apellido.isNotEmpty ? apellido[0] : '';
    return '$a$b'.toUpperCase();
  }

  bool get tieneFoto => fotoUrl != null && fotoUrl!.trim().isNotEmpty;

  /// true cuando el registro ya existe en la API REST.
  bool get sincronizado => apiId != null && apiId!.isNotEmpty;

  // ---------------------------------------------------------------------------
  // Conversion SQLite  <->  objeto Dart
  // ---------------------------------------------------------------------------

  /// Nombres de las columnas, usados por el DatabaseHelper.
  static const String tabla = 'estudiantes';
  static const String colId = 'id';
  static const String colApiId = 'api_id';
  static const String colNombre = 'nombre';
  static const String colApellido = 'apellido';
  static const String colCorreo = 'correo';
  static const String colCodigo = 'codigo';
  static const String colCarrera = 'carrera';
  static const String colFotoUrl = 'foto_url';
  static const String colActivo = 'activo';
  static const String colFechaRegistro = 'fecha_registro';

  /// Convierte el objeto a un Map para `insert` / `update`.
  ///
  /// SQLite no tiene tipo booleano ni DateTime:
  ///  - `activo` se guarda como INTEGER (1 / 0)
  ///  - `fecha_registro` se guarda como TEXT en formato ISO-8601
  Map<String, Object?> toMap() {
    return <String, Object?>{
      colId: id, // si es null, SQLite genera el id (AUTOINCREMENT)
      colApiId: apiId,
      colNombre: nombre,
      colApellido: apellido,
      colCorreo: correo,
      colCodigo: codigo,
      colCarrera: carrera,
      colFotoUrl: fotoUrl,
      colActivo: activo ? 1 : 0,
      colFechaRegistro: fechaRegistro.toIso8601String(),
    };
  }

  /// Reconstruye un Estudiante a partir de una fila devuelta por `query`.
  factory Estudiante.fromMap(Map<String, Object?> map) {
    return Estudiante(
      id: map[colId] as int?,
      apiId: map[colApiId] as String?,
      nombre: (map[colNombre] as String?) ?? '',
      apellido: (map[colApellido] as String?) ?? '',
      correo: (map[colCorreo] as String?) ?? '',
      codigo: (map[colCodigo] as String?) ?? '',
      carrera: (map[colCarrera] as String?) ?? '',
      fotoUrl: map[colFotoUrl] as String?,
      activo: (map[colActivo] as int? ?? 1) == 1,
      fechaRegistro:
          DateTime.tryParse(map[colFechaRegistro] as String? ?? '') ??
              DateTime.now(),
    );
  }

  /// Devuelve una copia cambiando solo los campos indicados.
  Estudiante copyWith({
    int? id,
    String? apiId,
    String? nombre,
    String? apellido,
    String? correo,
    String? codigo,
    String? carrera,
    String? fotoUrl,
    bool? activo,
    DateTime? fechaRegistro,
  }) {
    return Estudiante(
      id: id ?? this.id,
      apiId: apiId ?? this.apiId,
      nombre: nombre ?? this.nombre,
      apellido: apellido ?? this.apellido,
      correo: correo ?? this.correo,
      codigo: codigo ?? this.codigo,
      carrera: carrera ?? this.carrera,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      activo: activo ?? this.activo,
      fechaRegistro: fechaRegistro ?? this.fechaRegistro,
    );
  }

  @override
  String toString() =>
      'Estudiante(id: $id, apiId: $apiId, codigo: $codigo, '
      'nombre: $nombreCompleto)';
}
