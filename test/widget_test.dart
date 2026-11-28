import 'package:crud_estudiantes/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prueba de widget: comprueba que el formulario de login valida antes
/// de dejar pasar al usuario (sesion S13).
void main() {
  testWidgets('el login muestra errores cuando los campos estan vacios',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: LoginScreen()),
    );

    // Al inicio no hay mensajes de error.
    expect(find.text('El correo es obligatorio'), findsNothing);

    // Se presiona Ingresar con los campos vacios.
    await tester.tap(find.widgetWithText(FilledButton, 'Ingresar'));
    await tester.pumpAndSettle();

    expect(find.text('El correo es obligatorio'), findsOneWidget);
    expect(find.text('La contrasena es obligatoria'), findsOneWidget);
  });

  testWidgets('el icono del ojo alterna la visibilidad de la contrasena',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: LoginScreen()),
    );

    // El campo de contrasena arranca oculto.
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_outlined), findsNothing);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();

    // Tras el toque, el icono cambia: la contrasena es visible.
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsNothing);
  });

  testWidgets('el boton de demostracion rellena las credenciales validas',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: LoginScreen()),
    );

    await tester.tap(
      find.widgetWithText(TextButton, 'Usar credenciales de demostracion'),
    );
    await tester.pumpAndSettle();

    // Se leen los controladores de los dos campos de texto.
    // (find.text no sirve aqui: el hintText del campo tiene el mismo valor).
    final List<EditableText> campos =
        tester.widgetList<EditableText>(find.byType(EditableText)).toList();

    expect(campos.length, 2);
    expect(campos[0].controller.text, 'docente@tecsup.edu.pe');
    expect(campos[1].controller.text, 'Tecsup2026');

    // Sin errores de validacion con estas credenciales.
    expect(find.text('Minimo 8 caracteres'), findsNothing);
    expect(find.text('El correo es obligatorio'), findsNothing);
  });
}
