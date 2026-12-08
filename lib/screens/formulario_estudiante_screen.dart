import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/estudiante_repositorio.dart';
import '../database/database_helper.dart';
import '../models/estudiante.dart';
import '../services/api_exception.dart';
import '../utils/constantes.dart';
import '../utils/validadores.dart';
import '../widgets/dialogos.dart';

/// Pantalla de alta y edicion (sesion S13: Form, TextFormField, validadores).
///
/// Si [estudiante] es null -> modo CREAR.
/// Si trae un valor        -> modo EDITAR.
///
/// Devuelve `true` con Navigator.pop cuando se guardo algo, para que la
/// lista sepa que debe recargarse.
class FormularioEstudianteScreen extends StatefulWidget {
  const FormularioEstudianteScreen({super.key, this.estudiante});

  final Estudiante? estudiante;

  bool get esEdicion => estudiante != null;

  @override
  State<FormularioEstudianteScreen> createState() =>
      _FormularioEstudianteScreenState();
}

class _FormularioEstudianteScreenState
    extends State<FormularioEstudianteScreen> {
  // La llave da acceso al estado del Form para llamar validate() y save().
  final GlobalKey<FormState> _claveFormulario = GlobalKey<FormState>();

  final DatabaseHelper _db = DatabaseHelper.instancia;
  final EstudianteRepositorio _repo = EstudianteRepositorio();

  // Un controlador por campo de texto.
  late final TextEditingController _ctrlNombre;
  late final TextEditingController _ctrlApellido;
  late final TextEditingController _ctrlCorreo;
  late final TextEditingController _ctrlCodigo;

  String? _carreraSeleccionada;
  bool _activo = true;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final Estudiante? e = widget.estudiante;

    // En modo edicion los campos arrancan con los datos actuales.
    _ctrlNombre = TextEditingController(text: e?.nombre ?? '');
    _ctrlApellido = TextEditingController(text: e?.apellido ?? '');
    _ctrlCorreo = TextEditingController(text: e?.correo ?? '');
    _ctrlCodigo = TextEditingController(text: e?.codigo ?? '');
    _carreraSeleccionada = e?.carrera;
    _activo = e?.activo ?? true;
  }

  @override
  void dispose() {
    // Importante: liberar los controladores para no filtrar memoria.
    _ctrlNombre.dispose();
    _ctrlApellido.dispose();
    _ctrlCorreo.dispose();
    _ctrlCodigo.dispose();
    _repo.cerrar();
    super.dispose();
  }

  // ===========================================================================
  //  Guardar
  // ===========================================================================

  Future<void> _guardar() async {
    // 1) Validacion local: dispara el validator de cada TextFormField.
    final bool formularioValido =
        _claveFormulario.currentState?.validate() ?? false;
    if (!formularioValido) {
      Dialogos.snack(context, 'Revisa los campos marcados', esError: true);
      return;
    }

    setState(() => _guardando = true);

    final NavigatorState navegador = Navigator.of(context);

    try {
      final String codigo = _ctrlCodigo.text.trim();

      // 2) Validacion contra la base de datos: el codigo es UNIQUE.
      final bool repetido = await _db.existeCodigo(
        codigo,
        excluirId: widget.estudiante?.id,
      );
      if (repetido) {
        if (!mounted) return;
        setState(() => _guardando = false);
        await Dialogos.informar(
          context,
          titulo: 'Codigo duplicado',
          mensaje: 'Ya existe un estudiante con el codigo $codigo.',
          esError: true,
        );
        return;
      }

      // 3) Armamos el objeto a persistir.
      final Estudiante aGuardar = Estudiante(
        id: widget.estudiante?.id,
        apiId: widget.estudiante?.apiId,
        nombre: _ctrlNombre.text.trim(),
        apellido: _ctrlApellido.text.trim(),
        correo: _ctrlCorreo.text.trim().toLowerCase(),
        codigo: codigo,
        carrera: _carreraSeleccionada!,
        fotoUrl: widget.estudiante?.fotoUrl,
        activo: _activo,
        fechaRegistro: widget.estudiante?.fechaRegistro ?? DateTime.now(),
      );

      // 4) La escritura va a la API REST; el repositorio actualiza
      //    despues la copia local solo si el servidor respondio bien.
      if (widget.esEdicion) {
        await _repo.actualizar(aGuardar);
      } else {
        await _repo.crear(aGuardar);
      }

      if (!mounted) return;
      navegador.pop(true); // avisa a la lista que hubo cambios
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      await Dialogos.informar(
        context,
        titulo: 'No se pudo guardar en la API',
        mensaje: e.mensaje,
        esError: true,
      );
    } on CodigoDuplicadoException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      await Dialogos.informar(
        context,
        titulo: 'Codigo duplicado',
        mensaje: e.toString(),
        esError: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      await Dialogos.informar(
        context,
        titulo: 'No se pudo guardar',
        mensaje: 'Ocurrio un error inesperado: $e',
        esError: true,
      );
    }
  }

  /// Sugiere el correo institucional a partir del nombre y el apellido.
  void _sugerirCorreo() {
    final String nombre = _limpiar(_ctrlNombre.text);
    final String apellido = _limpiar(_ctrlApellido.text);

    if (nombre.isEmpty || apellido.isEmpty) {
      Dialogos.snack(
        context,
        'Escribe primero el nombre y el apellido',
        esError: true,
      );
      return;
    }

    _ctrlCorreo.text = '$nombre.$apellido${AppConstantes.dominioInstitucional}';
    // Revalida el campo para que desaparezca el error anterior.
    _claveFormulario.currentState?.validate();
  }

  String _limpiar(String texto) => texto
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Pregunta antes de salir si ya se escribio algo (S12: AlertDialog).
  Future<bool> _confirmarSalida() async {
    final bool hayCambios = _ctrlNombre.text.isNotEmpty ||
        _ctrlApellido.text.isNotEmpty ||
        _ctrlCorreo.text.isNotEmpty ||
        _ctrlCodigo.text.isNotEmpty;

    if (!hayCambios || _guardando) return true;

    return Dialogos.confirmar(
      context,
      titulo: 'Descartar cambios',
      mensaje: 'Si sales ahora se perdera lo que escribiste. Continuar?',
      textoAceptar: 'Salir sin guardar',
      textoCancelar: 'Seguir editando',
      esDestructivo: true,
    );
  }

  // ===========================================================================
  //  UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // canPop: false + onPopInvoked permite interceptar el boton "atras".
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? resultado) async {
        if (didPop) return;
        // Se guarda el navegador ANTES del await: asi no se usa un
        // BuildContext despues de una operacion asincrona.
        final NavigatorState navegador = Navigator.of(context);
        final bool puedeSalir = await _confirmarSalida();
        if (!puedeSalir || !mounted) return;
        navegador.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.esEdicion ? 'Editar estudiante' : 'Nuevo estudiante',
          ),
        ),
        body: Form(
          key: _claveFormulario,
          // Valida en cuanto el usuario interactua, no solo al presionar guardar.
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: <Widget>[
              _encabezado(),
              const SizedBox(height: 20),

              // ---------------- Nombre ----------------
              TextFormField(
                controller: _ctrlNombre,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'Angel',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (String? v) =>
                    Validadores.nombre(v, campo: 'El nombre'),
              ),
              const SizedBox(height: 16),

              // ---------------- Apellido ----------------
              TextFormField(
                controller: _ctrlApellido,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Apellido *',
                  hintText: 'Llanos',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (String? v) =>
                    Validadores.nombre(v, campo: 'El apellido'),
              ),
              const SizedBox(height: 16),

              // ---------------- Codigo (solo digitos) ----------------
              TextFormField(
                controller: _ctrlCodigo,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                // inputFormatters: bloquea la entrada invalida al teclear.
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Codigo de estudiante *',
                  hintText: '2026123456',
                  helperText: 'Exactamente 10 digitos',
                  prefixIcon: Icon(Icons.numbers),
                  border: OutlineInputBorder(),
                ),
                validator: Validadores.codigo,
              ),
              const SizedBox(height: 16),

              // ---------------- Correo institucional ----------------
              TextFormField(
                controller: _ctrlCorreo,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'Correo institucional *',
                  hintText: 'angel.llanos${AppConstantes.dominioInstitucional}',
                  helperText:
                      'Debe terminar en ${AppConstantes.dominioInstitucional}',
                  prefixIcon: const Icon(Icons.alternate_email),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Sugerir correo',
                    icon: const Icon(Icons.auto_fix_high),
                    onPressed: _sugerirCorreo,
                  ),
                ),
                validator: Validadores.correoInstitucional,
              ),
              const SizedBox(height: 16),

              // ---------------- Carrera (Dropdown) ----------------
              DropdownButtonFormField<String>(
                initialValue: _carreraSeleccionada,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Carrera *',
                  prefixIcon: Icon(Icons.school_outlined),
                  border: OutlineInputBorder(),
                ),
                items: AppConstantes.carreras
                    .map(
                      (String c) => DropdownMenuItem<String>(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (String? valor) {
                  setState(() => _carreraSeleccionada = valor);
                },
                validator: Validadores.carrera,
              ),
              const SizedBox(height: 8),

              // ---------------- Estado activo ----------------
              Card(
                margin: EdgeInsets.zero,
                child: SwitchListTile.adaptive(
                  title: const Text('Estudiante activo'),
                  subtitle: Text(
                    _activo
                        ? 'Aparece como matriculado'
                        : 'Quedara marcado como inactivo',
                  ),
                  value: _activo,
                  secondary: Icon(
                    _activo ? Icons.how_to_reg : Icons.person_off_outlined,
                  ),
                  onChanged: (bool v) => setState(() => _activo = v),
                ),
              ),
            ],
          ),
        ),

        // ---------------- Boton guardar ----------------
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: _guardando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _guardando
                    ? 'Guardando...'
                    : (widget.esEdicion ? 'Actualizar' : 'Guardar'),
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _encabezado() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColores.primario.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColores.primario.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.info_outline, color: AppColores.primario),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.esEdicion
                  ? 'Modifica los datos y presiona Actualizar.'
                  : 'Los campos con * son obligatorios.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
