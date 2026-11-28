import 'package:crud_estudiantes/utils/validadores.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pruebas de los validadores del formulario (sesion S13).
/// Un validador devuelve `null` cuando el dato es correcto.
void main() {
  group('Validadores.correoInstitucional', () {
    test('acepta un correo del dominio institucional', () {
      expect(
        Validadores.correoInstitucional('angel.llanos@tecsup.edu.pe'),
        isNull,
      );
    });

    test('rechaza un dominio distinto', () {
      expect(
        Validadores.correoInstitucional('angel.llanos@gmail.com'),
        isNotNull,
      );
    });

    test('rechaza un texto sin arroba', () {
      expect(Validadores.correoInstitucional('angel.llanos'), isNotNull);
    });

    test('rechaza vacio', () {
      expect(Validadores.correoInstitucional(''), isNotNull);
    });
  });

  group('Validadores.codigo', () {
    test('acepta exactamente 10 digitos', () {
      expect(Validadores.codigo('2026123456'), isNull);
    });

    test('rechaza 9 digitos', () {
      expect(Validadores.codigo('202612345'), isNotNull);
    });

    test('rechaza 11 digitos', () {
      expect(Validadores.codigo('20261234567'), isNotNull);
    });

    test('rechaza letras', () {
      expect(Validadores.codigo('20261234AB'), isNotNull);
    });
  });

  group('Validadores.password', () {
    test('acepta mayuscula, minuscula y numero con 8+ caracteres', () {
      expect(Validadores.password('Tecsup2026'), isNull);
    });

    test('rechaza menos de 8 caracteres', () {
      expect(Validadores.password('Abc123'), isNotNull);
    });

    test('rechaza sin mayuscula', () {
      expect(Validadores.password('tecsup2026'), isNotNull);
    });

    test('rechaza sin numero', () {
      expect(Validadores.password('TecsupAula'), isNotNull);
    });
  });

  group('Validadores.nombre', () {
    test('acepta nombres con tildes y espacios', () {
      expect(Validadores.nombre('José María'), isNull);
    });

    test('rechaza numeros', () {
      expect(Validadores.nombre('Angel3'), isNotNull);
    });

    test('rechaza una sola letra', () {
      expect(Validadores.nombre('A'), isNotNull);
    });
  });

  group('Validadores.carrera', () {
    test('rechaza null', () {
      expect(Validadores.carrera(null), isNotNull);
    });

    test('rechaza una carrera que no esta en la lista', () {
      expect(Validadores.carrera('Gastronomia Molecular'), isNotNull);
    });
  });
}
