import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:universal_platform/universal_platform.dart';

import '../utils/constantes.dart';

/// Dialogos y avisos de la app.
///
/// Combina dos temas de clase:
///  - S12: AlertDialog y CupertinoAlertDialog
///  - S15: UniversalPlatform, para mostrar el dialogo nativo de cada
///         plataforma sin duplicar la logica en cada pantalla.
class Dialogos {
  Dialogos._();

  /// `true` cuando conviene usar los widgets de estilo iOS.
  static bool get _usarEstiloCupertino =>
      UniversalPlatform.isIOS || UniversalPlatform.isMacOS;

  // ===========================================================================
  //  Dialogo de confirmacion  (devuelve true si el usuario acepta)
  // ===========================================================================

  static Future<bool> confirmar(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    String textoAceptar = 'Aceptar',
    String textoCancelar = 'Cancelar',
    bool esDestructivo = false,
  }) async {
    final bool? respuesta = _usarEstiloCupertino
        ? await _confirmarCupertino(
            context,
            titulo: titulo,
            mensaje: mensaje,
            textoAceptar: textoAceptar,
            textoCancelar: textoCancelar,
            esDestructivo: esDestructivo,
          )
        : await _confirmarMaterial(
            context,
            titulo: titulo,
            mensaje: mensaje,
            textoAceptar: textoAceptar,
            textoCancelar: textoCancelar,
            esDestructivo: esDestructivo,
          );

    // showDialog devuelve null si el usuario toca fuera del dialogo.
    return respuesta ?? false;
  }

  /// Version Android / Web / Windows: AlertDialog de Material.
  static Future<bool?> _confirmarMaterial(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    required String textoAceptar,
    required String textoCancelar,
    required bool esDestructivo,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext ctx) => AlertDialog(
        icon: Icon(
          esDestructivo ? Icons.warning_amber_rounded : Icons.help_outline,
          color: esDestructivo ? AppColores.peligro : AppColores.primario,
          size: 36,
        ),
        title: Text(titulo),
        content: Text(mensaje),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: <Widget>[
          TextButton(
            // pop(false) = el usuario cancelo
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(textoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: esDestructivo
                ? FilledButton.styleFrom(backgroundColor: AppColores.peligro)
                : null,
            child: Text(textoAceptar),
          ),
        ],
      ),
    );
  }

  /// Version iOS / macOS: CupertinoAlertDialog.
  static Future<bool?> _confirmarCupertino(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    required String textoAceptar,
    required String textoCancelar,
    required bool esDestructivo,
  }) {
    return showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: Text(titulo),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(mensaje),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(textoCancelar),
          ),
          CupertinoDialogAction(
            isDestructiveAction: esDestructivo,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(textoAceptar),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  //  Dialogo informativo (un solo boton)
  // ===========================================================================

  static Future<void> informar(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    bool esError = false,
  }) {
    if (_usarEstiloCupertino) {
      return showCupertinoDialog<void>(
        context: context,
        builder: (BuildContext ctx) => CupertinoAlertDialog(
          title: Text(titulo),
          content: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(mensaje),
          ),
          actions: <Widget>[
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    }

    return showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        icon: Icon(
          esError ? Icons.error_outline : Icons.info_outline,
          color: esError ? AppColores.peligro : AppColores.primario,
          size: 36,
        ),
        title: Text(titulo),
        content: Text(mensaje),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  //  Dialogo de carga (bloquea la pantalla mientras se consulta la API)
  // ===========================================================================

  static void mostrarCargando(BuildContext context, String mensaje) {
    showDialog<void>(
      context: context,
      barrierDismissible: false, // no se puede cerrar tocando fuera
      builder: (BuildContext ctx) => AlertDialog(
        content: Row(
          children: <Widget>[
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 20),
            Expanded(child: Text(mensaje)),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  //  SnackBar
  // ===========================================================================

  static void snack(
    BuildContext context,
    String mensaje, {
    bool esError = false,
  }) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: <Widget>[
            Icon(
              esError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(mensaje)),
          ],
        ),
        backgroundColor: esError ? AppColores.peligro : AppColores.exito,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: esError ? 4 : 2),
      ),
    );
  }
}
