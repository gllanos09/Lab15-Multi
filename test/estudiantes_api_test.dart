import 'dart:convert';

import 'package:crud_estudiantes/models/estudiante.dart';
import 'package:crud_estudiantes/services/api_exception.dart';
import 'package:crud_estudiantes/services/estudiantes_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Pruebas del CRUD contra la API REST.
///
/// Se inyecta un [MockClient] que imita a api.restful-api.dev: asi se
/// comprueba que la app usa el verbo HTTP correcto, que arma bien la URL
/// y que traduce los errores, todo sin tocar la red.
void main() {
  Estudiante demo({String? apiId}) => Estudiante(
        apiId: apiId,
        nombre: 'Angel',
        apellido: 'Llanos',
        correo: 'angel.llanos@tecsup.edu.pe',
        codigo: '2026000001',
        carrera: 'Diseno y Desarrollo de Software',
        fechaRegistro: DateTime(2026, 3, 15),
      );

  /// Guarda la peticion que hizo la app para poder inspeccionarla.
  late http.Request ultima;

  EstudiantesApi apiQueResponde(String cuerpo, {int codigo = 200}) {
    return EstudiantesApi(
      cliente: MockClient((http.Request r) async {
        ultima = r;
        return http.Response.bytes(utf8.encode(cuerpo), codigo, headers: {
          'content-type': 'application/json; charset=utf-8',
        });
      }),
    );
  }

  // ===========================================================================

  group('CREATE (POST)', () {
    test('usa POST sobre /objects y devuelve el estudiante con su apiId',
        () async {
      final api = apiQueResponde(jsonEncode({
        'id': 'ff80818',
        'name': 'Angel Llanos',
        'data': {'codigo': '2026000001'},
      }));

      final Estudiante creado = await api.crear(demo());

      expect(ultima.method, 'POST');
      expect(ultima.url.path, '/objects');
      expect(creado.apiId, 'ff80818');
      expect(creado.sincronizado, isTrue);
    });

    test('envia el nombre completo y los campos dentro de data', () async {
      final api = apiQueResponde(jsonEncode({'id': 'x1'}));
      await api.crear(demo());

      final Map<String, dynamic> body =
          jsonDecode(ultima.body) as Map<String, dynamic>;

      expect(body['name'], 'Angel Llanos');
      final data = body['data'] as Map<String, dynamic>;
      expect(data['codigo'], '2026000001');
      expect(data['correo'], 'angel.llanos@tecsup.edu.pe');
      expect(data['activo'], isTrue);
    });

    test('falla si la API no devuelve id', () {
      final api = apiQueResponde(jsonEncode({'name': 'sin id'}));
      expect(() => api.crear(demo()), throwsA(isA<ApiException>()));
    });
  });

  group('READ (GET)', () {
    test('pide varios ids en una sola URL con ?id=..&id=..', () async {
      final api = apiQueResponde(jsonEncode([
        {
          'id': 'a1',
          'name': 'Ana Perez',
          'data': {'nombre': 'Ana', 'apellido': 'Perez', 'codigo': '1'},
        },
        {
          'id': 'b2',
          'name': 'Luis Diaz',
          'data': {'nombre': 'Luis', 'apellido': 'Diaz', 'codigo': '2'},
        },
      ]));

      final List<Estudiante> lista = await api.obtenerPorIds(['a1', 'b2']);

      expect(ultima.method, 'GET');
      expect(ultima.url.queryParametersAll['id'], ['a1', 'b2']);
      expect(lista.length, 2);
      expect(lista.first.nombreCompleto, 'Ana Perez');
      expect(lista.first.apiId, 'a1');
    });

    test('con la lista de ids vacia no llama a la red', () async {
      final api = EstudiantesApi(
        cliente: MockClient((_) async => fail('no debio llamar a la API')),
      );
      expect(await api.obtenerPorIds([]), isEmpty);
    });

    test('reconstruye el nombre desde "name" si falta data', () async {
      final api = apiQueResponde(jsonEncode({
        'id': 'z9',
        'name': 'Maria Fernanda Rojas',
      }));

      final Estudiante e = await api.obtenerUno('z9');

      expect(e.nombre, 'Maria');
      expect(e.apellido, 'Fernanda Rojas');
    });
  });

  group('UPDATE (PUT)', () {
    test('usa PUT sobre /objects/{id}', () async {
      final api = apiQueResponde(jsonEncode({'id': 'k7'}));
      await api.actualizar(demo(apiId: 'k7').copyWith(nombre: 'Angela'));

      expect(ultima.method, 'PUT');
      expect(ultima.url.path, '/objects/k7');
      final body = jsonDecode(ultima.body) as Map<String, dynamic>;
      expect(body['name'], 'Angela Llanos');
    });

    test('se niega a actualizar un estudiante sin apiId', () {
      final api = apiQueResponde('{}');
      expect(() => api.actualizar(demo()), throwsA(isA<ApiException>()));
    });
  });

  group('DELETE', () {
    test('usa DELETE sobre /objects/{id}', () async {
      final api = apiQueResponde(jsonEncode({'message': 'borrado'}));
      await api.eliminar('m3');

      expect(ultima.method, 'DELETE');
      expect(ultima.url.path, '/objects/m3');
    });
  });

  group('Errores', () {
    test('un 404 marca noEncontrado', () async {
      final api = apiQueResponde('{"error":"no existe"}', codigo: 404);

      await expectLater(
        api.obtenerUno('nope'),
        throwsA(isA<ApiException>()
            .having((e) => e.noEncontrado, 'noEncontrado', isTrue)
            .having((e) => e.codigo, 'codigo', 404)),
      );
    });

    test('un 500 se traduce a un mensaje legible', () async {
      final api = apiQueResponde('boom', codigo: 500);

      await expectLater(
        api.crear(demo()),
        throwsA(isA<ApiException>()
            .having((e) => e.mensaje, 'mensaje', contains('500'))),
      );
    });

    test('un JSON invalido no revienta la app', () {
      final api = apiQueResponde('esto no es json');
      expect(() => api.obtenerUno('x'), throwsA(isA<ApiException>()));
    });
  });
}
