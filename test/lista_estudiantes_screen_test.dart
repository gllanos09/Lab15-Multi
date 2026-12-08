import 'dart:convert';

import 'package:crud_estudiantes/data/estudiante_repositorio.dart';
import 'package:crud_estudiantes/database/database_helper.dart';
import 'package:crud_estudiantes/models/estudiante.dart';
import 'package:crud_estudiantes/screens/lista_estudiantes_screen.dart';
import 'package:crud_estudiantes/widgets/estudiante_card.dart';
import 'package:flutter/material.dart';
import 'package:crud_estudiantes/services/estudiantes_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Pruebas de la pantalla principal: verifican que la UI y SQLite
/// esten bien conectados (listar, expandir la tarjeta y eliminar).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    // En los tests de widgets el reloj esta simulado, asi que hay que usar
    // el factory que NO abre un isolate aparte (si no, la prueba se cuelga).
    databaseFactory = databaseFactoryFfiNoIsolate;
    // Base de datos en memoria: aisla este archivo de los demas,
    // porque flutter test corre los archivos en paralelo.
    DatabaseHelper.rutaPersonalizada = inMemoryDatabasePath;
  });

  final DatabaseHelper db = DatabaseHelper.instancia;

  setUp(() async {
    await db.eliminarTodos();
  });

  tearDownAll(() async {
    await db.cerrar();
  });

  Estudiante estudiante(String codigo, String nombre, String apellido) {
    return Estudiante(
      // Ya existen en la API: sin apiId no se podrian editar ni sincronizar.
      apiId: 'remoto-$codigo',
      nombre: nombre,
      apellido: apellido,
      correo: '$nombre.$apellido@tecsup.edu.pe'.toLowerCase(),
      codigo: codigo,
      carrera: 'Diseno y Desarrollo de Software',
      fechaRegistro: DateTime(2026, 3, 15),
    );
  }

  /// Lee el numero que muestra el chip contador de esa etiqueta.
  /// Dentro del chip, el primer Text es el numero y el segundo la etiqueta.
  String valorContador(WidgetTester tester, String etiqueta) {
    final Finder chip = find
        .ancestor(of: find.text(etiqueta), matching: find.byType(Column))
        .first;
    final Finder numero =
        find.descendant(of: chip, matching: find.byType(Text)).first;
    return tester.widget<Text>(numero).data!;
  }

  /// Repositorio con una API simulada: las escrituras "funcionan" sin red.
  EstudianteRepositorio repoFalso() {
    return EstudianteRepositorio(
      db: db,
      api: EstudiantesApi(
        cliente: MockClient((http.Request r) async {
          return http.Response.bytes(
            utf8.encode(jsonEncode(<String, dynamic>{'id': 'remoto-1'})),
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }),
      ),
    );
  }

  /// Monta la pantalla y espera a que termine la carga inicial.
  Future<void> abrirPantalla(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ListaEstudiantesScreen(repositorio: repoFalso())),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('muestra el estado vacio cuando no hay registros',
      (WidgetTester tester) async {
    await abrirPantalla(tester);

    expect(find.text('Todavia no hay estudiantes'), findsOneWidget);
    expect(find.byType(EstudianteCard), findsNothing);
  });

  testWidgets('lista los estudiantes guardados y actualiza los contadores',
      (WidgetTester tester) async {
    await db.insertar(estudiante('2026000001', 'Mariana', 'Alvarez'));
    await db.insertar(estudiante('2026000002', 'Carlos', 'Zamora'));

    await abrirPantalla(tester);

    expect(find.byType(EstudianteCard), findsNWidgets(2));
    expect(find.text('Mariana Alvarez'), findsOneWidget);
    expect(find.text('Carlos Zamora'), findsOneWidget);
    expect(find.text('Codigo 2026000001'), findsOneWidget);

    // Los tres chips contadores de la cabecera.
    expect(valorContador(tester, 'Total'), '2');
    expect(valorContador(tester, 'Activos'), '2');
    expect(valorContador(tester, 'Inactivos'), '0');
  });

  testWidgets('al tocar la tarjeta se expande y muestra el correo',
      (WidgetTester tester) async {
    await db.insertar(estudiante('2026000001', 'Mariana', 'Alvarez'));
    await abrirPantalla(tester);

    // Plegada: el correo no esta en el arbol.
    expect(find.text('mariana.alvarez@tecsup.edu.pe'), findsNothing);

    await tester.tap(find.byType(EstudianteCard));
    await tester.pumpAndSettle(); // deja correr la animacion

    expect(find.text('mariana.alvarez@tecsup.edu.pe'), findsOneWidget);
    expect(find.text('Diseno y Desarrollo de Software'), findsOneWidget);
  });

  testWidgets('eliminar pide confirmacion y borra el registro de SQLite',
      (WidgetTester tester) async {
    await db.insertar(estudiante('2026000001', 'Mariana', 'Alvarez'));
    await abrirPantalla(tester);

    // Se expande la tarjeta para alcanzar los botones de accion.
    await tester.tap(find.byType(EstudianteCard));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    // Aparece el AlertDialog de confirmacion (S12).
    expect(find.text('Eliminar estudiante'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();

    // La tarjeta desaparecio de la UI...
    expect(find.byType(EstudianteCard), findsNothing);
    // ...y el registro ya no esta en la base de datos.
    expect((await db.obtenerTodos()).isEmpty, isTrue);
  });

  testWidgets('cancelar la confirmacion no borra nada',
      (WidgetTester tester) async {
    await db.insertar(estudiante('2026000001', 'Mariana', 'Alvarez'));
    await abrirPantalla(tester);

    await tester.tap(find.byType(EstudianteCard));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();

    expect(find.byType(EstudianteCard), findsOneWidget);
    expect((await db.obtenerTodos()).length, 1);
  });

  testWidgets('el switch de la tarjeta marca al estudiante como inactivo',
      (WidgetTester tester) async {
    final int id =
        await db.insertar(estudiante('2026000001', 'Mariana', 'Alvarez'));
    await abrirPantalla(tester);

    await tester.tap(find.byType(EstudianteCard));
    await tester.pumpAndSettle();

    expect(find.text('Activo'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect((await db.obtenerPorId(id))!.activo, isFalse);
  });
}
