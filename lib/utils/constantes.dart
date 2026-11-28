import 'package:flutter/material.dart';

/// Constantes de la aplicacion.
/// Centralizar estos valores evita "magic strings" repartidos por el codigo.
class AppConstantes {
  AppConstantes._(); // Constructor privado: esta clase no se instancia.

  static const String nombreApp = 'Registro de Estudiantes';
  static const String dominioInstitucional = '@tecsup.edu.pe';

  /// Carreras disponibles para el campo Dropdown del formulario.
  static const List<String> carreras = <String>[
    'Diseno y Desarrollo de Software',
    'Big Data y Ciencia de Datos',
    'Redes y Comunicaciones de Datos',
    'Administracion de Redes y Comunicaciones',
    'Electronica Industrial',
    'Mecatronica Industrial',
    'Gestion y Mantenimiento de Maquinaria',
    'Produccion y Gestion Industrial',
  ];

  /// Credenciales del demo de login (solo para la clase).
  /// En una app real esto llega de una API de autenticacion.
  static const String correoDemo = 'docente@tecsup.edu.pe';
  static const String passwordDemo = 'Tecsup2026';
}

/// Colores asignados por carrera para pintar el avatar de cada estudiante.
class AppColores {
  AppColores._();

  static const Color primario = Color(0xFF00529B);
  static const Color secundario = Color(0xFF00A3E0);
  static const Color exito = Color(0xFF2E7D32);
  static const Color peligro = Color(0xFFC62828);
  static const Color advertencia = Color(0xFFEF6C00);

  static const List<Color> paletaCarreras = <Color>[
    Color(0xFF00529B),
    Color(0xFF6A1B9A),
    Color(0xFF00695C),
    Color(0xFFAD1457),
    Color(0xFFEF6C00),
    Color(0xFF4527A0),
    Color(0xFF00838F),
    Color(0xFF558B2F),
  ];

  /// Devuelve siempre el mismo color para la misma carrera.
  static Color porCarrera(String carrera) {
    if (carrera.isEmpty) return primario;
    final int indice = carrera.hashCode.abs() % paletaCarreras.length;
    return paletaCarreras[indice];
  }
}
