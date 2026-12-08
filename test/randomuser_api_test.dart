import 'dart:convert';

import 'package:crud_estudiantes/models/estudiante.dart';
import 'package:crud_estudiantes/services/api_exception.dart';
import 'package:crud_estudiantes/services/randomuser_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Pruebas del generador de estudiantes de ejemplo (randomuser.me).
///
/// No se llama al servidor real: se inyecta un [MockClient] que devuelve
/// una respuesta fija. Asi las pruebas son rapidas y funcionan sin internet.
void main() {
  /// Respuesta de ejemplo con la misma forma que devuelve randomuser.me.
  String respuestaFalsa() {
    return jsonEncode(<String, Object>{
      'results': <Object>[
        <String, Object>{
          'name': <String, String>{'first': 'maëva', 'last': "o'brien"},
          'email': 'maeva@example.com',
          'picture': <String, String>{
            'large': 'https://randomuser.me/api/portraits/women/1.jpg',
            'medium': 'https://randomuser.me/api/portraits/med/women/1.jpg',
          },
        },
        <String, Object>{
          'name': <String, String>{'first': 'JOSE', 'last': 'Núñez'},
          'email': 'jose@example.com',
          'picture': <String, String>{
            'large': 'https://randomuser.me/api/portraits/men/2.jpg',
            'medium': 'https://randomuser.me/api/portraits/med/men/2.jpg',
          },
        },
      ],
    });
  }

  RandomUserApi servicioQueResponde(
    String cuerpo, {
    int codigo = 200,
  }) {
    return RandomUserApi(
      cliente: MockClient((http.Request _) async {
        // utf8 explicito: el cuerpo trae tildes y dieresis.
        return http.Response.bytes(utf8.encode(cuerpo), codigo);
      }),
    );
  }

  group('obtenerEstudiantes', () {
    test('convierte la respuesta de la API en objetos Estudiante', () async {
      final List<Estudiante> lista =
          await servicioQueResponde(respuestaFalsa()).obtenerEstudiantes();

      expect(lista.length, 2);
    });

    test('capitaliza nombres y apellidos', () async {
      final List<Estudiante> lista =
          await servicioQueResponde(respuestaFalsa()).obtenerEstudiantes();

      expect(lista[0].nombre, 'Maëva');
      expect(lista[1].nombre, 'Jose'); // venia en mayusculas
      expect(lista[1].apellido, 'Núñez');
    });

    test('genera un correo institucional sin tildes ni apostrofes', () async {
      final List<Estudiante> lista =
          await servicioQueResponde(respuestaFalsa()).obtenerEstudiantes();

      // maëva o'brien  ->  maeva.obrien####@tecsup.edu.pe
      expect(lista[0].correo, startsWith('maeva.obrien'));
      expect(lista[0].correo, endsWith('@tecsup.edu.pe'));

      expect(lista[1].correo, startsWith('jose.nunez'));
      expect(lista[1].correo, endsWith('@tecsup.edu.pe'));
    });

    test('genera codigos de exactamente 10 digitos', () async {
      final List<Estudiante> lista =
          await servicioQueResponde(respuestaFalsa()).obtenerEstudiantes();

      for (final Estudiante e in lista) {
        expect(e.codigo, matches(RegExp(r'^\d{10}$')));
      }
    });

    test('toma la foto grande de la API', () async {
      final List<Estudiante> lista =
          await servicioQueResponde(respuestaFalsa()).obtenerEstudiantes();

      expect(lista[0].tieneFoto, isTrue);
      expect(lista[0].fotoUrl, contains('portraits/women/1.jpg'));
    });

    test('un nombre en alfabeto no latino usa el codigo en el correo',
        () async {
      // La API puede devolver nombres en persa, cirilico, etc. Al quitarles
      // los caracteres no validos para un correo no queda ninguna letra.
      final String json = jsonEncode(<String, Object>{
        'results': <Object>[
          <String, Object>{
            'name': <String, String>{'first': 'پارمیس', 'last': 'پارسا'},
            'picture': <String, String>{'large': 'https://x/y.jpg'},
          },
        ],
      });

      final List<Estudiante> lista =
          await servicioQueResponde(json).obtenerEstudiantes();
      final Estudiante e = lista.single;

      // No debe quedar un correo generico tipo "usuario.usuario@...".
      expect(e.correo, isNot(contains('usuario.usuario')));
      expect(e.correo, 'estudiante${e.codigo}@tecsup.edu.pe');
      expect(e.nombre, 'پارمیس'); // el nombre real se conserva intacto
    });

    test('todos los importados quedan activos', () async {
      final List<Estudiante> lista =
          await servicioQueResponde(respuestaFalsa()).obtenerEstudiantes();

      expect(lista.every((Estudiante e) => e.activo), isTrue);
    });
  });

  group('manejo de errores', () {
    test('lanza ApiException si el servidor responde 500', () {
      expect(
        () => servicioQueResponde('{}', codigo: 500).obtenerEstudiantes(),
        throwsA(
          isA<ApiException>().having(
            (ApiException e) => e.mensaje,
            'mensaje',
            contains('500'),
          ),
        ),
      );
    });

    test('lanza ApiException si el JSON esta mal formado', () {
      expect(
        () => servicioQueResponde('esto no es json').obtenerEstudiantes(),
        throwsA(isA<ApiException>()),
      );
    });

    test('lanza ApiException si la lista de resultados viene vacia', () {
      expect(
        () => servicioQueResponde('{"results": []}').obtenerEstudiantes(),
        throwsA(isA<ApiException>()),
      );
    });

    test('lanza ApiException si falta la clave results', () {
      expect(
        () => servicioQueResponde('{"info": {}}').obtenerEstudiantes(),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
