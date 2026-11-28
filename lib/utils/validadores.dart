import 'constantes.dart';

/// Validadores reutilizables para los `TextFormField` (sesion S13).
///
/// Cada metodo devuelve `null` cuando el valor es valido, o el mensaje de
/// error que Flutter mostrara debajo del campo.
class Validadores {
  Validadores._();

  // Un correo con formato razonable: algo@algo.algo
  static final RegExp _formatoCorreo = RegExp(
    r'^[\w.!#$%&*+/=?^`{|}~-]+@[\w-]+(\.[\w-]+)+$',
  );

  // Exactamente 10 digitos.
  static final RegExp _formatoCodigo = RegExp(r'^\d{10}$');

  // Letras (con tildes), espacios, apostrofes y guiones.
  static final RegExp _formatoNombre = RegExp(
    r"^[a-zA-ZáéíóúÁÉÍÓÚñÑüÜ' -]+$",
  );

  /// Campo de texto obligatorio generico.
  static String? requerido(String? valor, {String campo = 'Este campo'}) {
    if (valor == null || valor.trim().isEmpty) {
      return '$campo es obligatorio';
    }
    return null;
  }

  /// Nombre o apellido: obligatorio, 2-40 caracteres, solo letras.
  static String? nombre(String? valor, {String campo = 'El nombre'}) {
    final String texto = (valor ?? '').trim();

    if (texto.isEmpty) return '$campo es obligatorio';
    if (texto.length < 2) return '$campo debe tener al menos 2 letras';
    if (texto.length > 40) return '$campo no puede pasar de 40 caracteres';
    if (!_formatoNombre.hasMatch(texto)) {
      return '$campo solo admite letras';
    }
    return null;
  }

  /// Correo institucional: debe terminar en @tecsup.edu.pe
  static String? correoInstitucional(String? valor) {
    final String texto = (valor ?? '').trim().toLowerCase();

    if (texto.isEmpty) return 'El correo es obligatorio';
    if (!_formatoCorreo.hasMatch(texto)) {
      return 'Formato de correo invalido';
    }
    if (!texto.endsWith(AppConstantes.dominioInstitucional)) {
      return 'Debe ser un correo ${AppConstantes.dominioInstitucional}';
    }
    return null;
  }

  /// Correo con formato valido, sin exigir dominio (pantalla de login).
  static String? correo(String? valor) {
    final String texto = (valor ?? '').trim().toLowerCase();

    if (texto.isEmpty) return 'El correo es obligatorio';
    if (!_formatoCorreo.hasMatch(texto)) return 'Formato de correo invalido';
    return null;
  }

  /// Codigo de estudiante: exactamente 10 digitos numericos.
  static String? codigo(String? valor) {
    final String texto = (valor ?? '').trim();

    if (texto.isEmpty) return 'El codigo es obligatorio';
    if (!_formatoCodigo.hasMatch(texto)) {
      return 'El codigo debe tener exactamente 10 digitos';
    }
    return null;
  }

  /// Contrasena: minimo 8 caracteres, con mayuscula, minuscula y numero.
  static String? password(String? valor) {
    final String texto = valor ?? '';

    if (texto.isEmpty) return 'La contrasena es obligatoria';
    if (texto.length < 8) return 'Minimo 8 caracteres';
    if (!texto.contains(RegExp(r'[A-Z]'))) {
      return 'Debe incluir al menos una mayuscula';
    }
    if (!texto.contains(RegExp(r'[a-z]'))) {
      return 'Debe incluir al menos una minuscula';
    }
    if (!texto.contains(RegExp(r'\d'))) {
      return 'Debe incluir al menos un numero';
    }
    return null;
  }

  /// Dropdown de carrera: debe haber una seleccion valida.
  static String? carrera(String? valor) {
    if (valor == null || valor.isEmpty) return 'Selecciona una carrera';
    if (!AppConstantes.carreras.contains(valor)) {
      return 'Carrera no reconocida';
    }
    return null;
  }
}
