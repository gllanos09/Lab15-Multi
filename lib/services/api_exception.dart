/// Error de la capa de red, con un mensaje listo para mostrar al usuario.
///
/// Toda la app captura este tipo en lugar de los errores crudos de `http`,
/// para que las pantallas nunca tengan que interpretar un SocketException.
class ApiException implements Exception {
  final String mensaje;

  /// Codigo HTTP cuando el servidor respondio; null si fallo antes de llegar.
  final int? codigo;

  const ApiException(this.mensaje, {this.codigo});

  /// true cuando el recurso ya no existe en el servidor (404).
  bool get noEncontrado => codigo == 404;

  @override
  String toString() => mensaje;
}
