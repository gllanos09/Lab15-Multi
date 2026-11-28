import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/estudiante.dart';
import '../utils/constantes.dart';

/// Tarjeta de un estudiante que se EXPANDE al tocarla (sesion S14).
///
/// Widgets animados usados:
///  - [AnimatedContainer] : decoracion de la tarjeta y tamano del avatar
///  - [AnimatedSize]      : revela el detalle sin saltos bruscos
///  - [AnimatedRotation]  : gira la flecha indicadora
class EstudianteCard extends StatefulWidget {
  const EstudianteCard({
    super.key,
    required this.estudiante,
    required this.onEditar,
    required this.onEliminar,
    required this.onCambiarEstado,
  });

  final Estudiante estudiante;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;
  final ValueChanged<bool> onCambiarEstado;

  @override
  State<EstudianteCard> createState() => _EstudianteCardState();
}

class _EstudianteCardState extends State<EstudianteCard> {
  bool _expandido = false;

  /// Duracion y curva compartidas: asi todas las animaciones van "a la vez".
  static const Duration _duracion = Duration(milliseconds: 300);
  static const Curve _curva = Curves.easeInOut;

  void _alternarExpansion() {
    setState(() => _expandido = !_expandido);
  }

  @override
  Widget build(BuildContext context) {
    final Estudiante e = widget.estudiante;
    final Color colorCarrera = AppColores.porCarrera(e.carrera);
    final ThemeData tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: _alternarExpansion,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          // ------------------------------------------------------------------
          // AnimatedContainer #1: la tarjeta cambia de fondo, borde y sombra
          // ------------------------------------------------------------------
          duration: _duracion,
          curve: _curva,
          padding: EdgeInsets.all(_expandido ? 16 : 12),
          decoration: BoxDecoration(
            color: _expandido
                ? colorCarrera.withValues(alpha: 0.08)
                : tema.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _expandido
                  ? colorCarrera
                  : tema.colorScheme.outlineVariant,
              width: _expandido ? 2 : 1,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: colorCarrera.withValues(alpha: _expandido ? 0.25 : 0.06),
                blurRadius: _expandido ? 14 : 4,
                offset: Offset(0, _expandido ? 6 : 2),
              ),
            ],
          ),
          child: AnimatedSize(
            // ----------------------------------------------------------------
            // AnimatedSize: anima el alto cuando aparece/desaparece el detalle
            // ----------------------------------------------------------------
            duration: _duracion,
            curve: _curva,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _construirCabecera(e, colorCarrera, tema),
                // El detalle solo existe en el arbol cuando esta expandido.
                if (_expandido) _construirDetalle(e, colorCarrera, tema),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  //  Cabecera: avatar + nombre + codigo + flecha
  // ===========================================================================

  Widget _construirCabecera(
    Estudiante e,
    Color colorCarrera,
    ThemeData tema,
  ) {
    return Row(
      children: <Widget>[
        _construirAvatar(e, colorCarrera),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                e.nombreCompleto,
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  // El nombre se tacha cuando el estudiante esta inactivo.
                  decoration: e.activo ? null : TextDecoration.lineThrough,
                  color: e.activo ? null : tema.disabledColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'Codigo ${e.codigo}',
                style: tema.textTheme.bodySmall?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (!e.activo)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(
              Icons.person_off_outlined,
              size: 18,
              color: tema.disabledColor,
            ),
          ),
        AnimatedRotation(
          // AnimatedRotation: media vuelta (0.5) al expandir.
          turns: _expandido ? 0.5 : 0,
          duration: _duracion,
          curve: _curva,
          child: Icon(Icons.expand_more, color: colorCarrera),
        ),
      ],
    );
  }

  /// Avatar que CRECE al expandir (segundo AnimatedContainer).
  Widget _construirAvatar(Estudiante e, Color colorCarrera) {
    final double lado = _expandido ? 64 : 48;

    return AnimatedContainer(
      duration: _duracion,
      curve: _curva,
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorCarrera,
        border: Border.all(color: colorCarrera.withValues(alpha: 0.35), width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: e.tieneFoto
          ? Image.network(
              e.fotoUrl!,
              fit: BoxFit.cover,
              // Mientras descarga la foto, se muestran las iniciales.
              loadingBuilder: (_, Widget hijo, ImageChunkEvent? progreso) {
                if (progreso == null) return hijo;
                return _iniciales(e);
              },
              // Si la URL falla (sin internet), tambien las iniciales.
              errorBuilder: (_, _, _) => _iniciales(e),
            )
          : _iniciales(e),
    );
  }

  Widget _iniciales(Estudiante e) {
    return Center(
      child: Text(
        e.iniciales,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: _expandido ? 22 : 17,
        ),
      ),
    );
  }

  // ===========================================================================
  //  Detalle: datos completos + acciones (editar / eliminar / activo)
  // ===========================================================================

  Widget _construirDetalle(
    Estudiante e,
    Color colorCarrera,
    ThemeData tema,
  ) {
    final String fecha = DateFormat('dd/MM/yyyy').format(e.fechaRegistro);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 14),
        Divider(color: colorCarrera.withValues(alpha: 0.3), height: 1),
        const SizedBox(height: 12),

        _filaDato(Icons.school_outlined, 'Carrera', e.carrera, tema),
        _filaDato(Icons.alternate_email, 'Correo', e.correo, tema),
        _filaDato(Icons.event_outlined, 'Registrado', fecha, tema),

        const SizedBox(height: 8),

        // --- Acciones -------------------------------------------------------
        Row(
          children: <Widget>[
            // Switch para activar / desactivar (UPDATE parcial).
            Switch.adaptive(
              value: e.activo,
              activeThumbColor: colorCarrera,
              onChanged: widget.onCambiarEstado,
            ),
            Text(
              e.activo ? 'Activo' : 'Inactivo',
              style: tema.textTheme.bodySmall,
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Editar',
              onPressed: widget.onEditar,
              icon: const Icon(Icons.edit_outlined),
              color: AppColores.primario,
            ),
            IconButton(
              tooltip: 'Eliminar',
              onPressed: widget.onEliminar,
              icon: const Icon(Icons.delete_outline),
              color: AppColores.peligro,
            ),
          ],
        ),
      ],
    );
  }

  Widget _filaDato(
    IconData icono,
    String etiqueta,
    String valor,
    ThemeData tema,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icono, size: 18, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          SizedBox(
            width: 80,
            child: Text(
              etiqueta,
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(valor, style: tema.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
