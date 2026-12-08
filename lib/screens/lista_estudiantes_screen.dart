import 'dart:async';

import 'package:flutter/material.dart';
import 'package:universal_platform/universal_platform.dart';

import '../data/estudiante_repositorio.dart';
import '../database/database_helper.dart';
import '../models/estudiante.dart';
import '../services/api_exception.dart';
import '../utils/constantes.dart';
import '../widgets/dialogos.dart';
import '../widgets/estudiante_card.dart';
import 'formulario_estudiante_screen.dart';
import 'login_screen.dart';

/// Pantalla principal del CRUD.
///
/// Las cuatro operaciones viajan a la API REST a traves del repositorio;
/// lo que se dibuja en pantalla sale de la cache local de SQLite, que se
/// refresca al sincronizar o al deslizar hacia abajo.
class ListaEstudiantesScreen extends StatefulWidget {
  const ListaEstudiantesScreen({super.key, this.repositorio});

  /// Repositorio a usar. En la app queda null y la pantalla crea el suyo;
  /// las pruebas inyectan uno con una API simulada.
  final EstudianteRepositorio? repositorio;

  @override
  State<ListaEstudiantesScreen> createState() => _ListaEstudiantesScreenState();
}

class _ListaEstudiantesScreenState extends State<ListaEstudiantesScreen> {
  late final EstudianteRepositorio _repo =
      widget.repositorio ?? EstudianteRepositorio();

  /// Solo se cierra el repositorio si lo creo esta pantalla.
  bool get _repoEsPropio => widget.repositorio == null;

  final TextEditingController _ctrlBusqueda = TextEditingController();

  List<Estudiante> _estudiantes = <Estudiante>[];
  ResumenEstudiantes _resumen = const ResumenEstudiantes(total: 0, activos: 0);

  bool _cargando = true;
  String _filtro = '';

  // Espera a que el usuario deje de teclear antes de consultar SQLite.
  Timer? _temporizadorBusqueda;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _temporizadorBusqueda?.cancel();
    _ctrlBusqueda.dispose();
    if (_repoEsPropio) _repo.cerrar();
    super.dispose();
  }

  // ===========================================================================
  //  READ: cargar la lista y el resumen
  // ===========================================================================

  Future<void> _cargarDatos() async {
    setState(() => _cargando = true);
    try {
      // Las dos consultas se lanzan en paralelo.
      final List<Object> resultados = await Future.wait(<Future<Object>>[
        _repo.listar(filtro: _filtro),
        _repo.resumen(),
      ]);

      if (!mounted) return;
      setState(() {
        _estudiantes = resultados[0] as List<Estudiante>;
        _resumen = resultados[1] as ResumenEstudiantes;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);
      Dialogos.snack(context, 'Error al leer la cache local: $e',
          esError: true);
    }
  }

  void _alBuscar(String texto) {
    // Redibuja de inmediato para mostrar u ocultar el boton de limpiar.
    setState(() {});

    _temporizadorBusqueda?.cancel();
    _temporizadorBusqueda = Timer(const Duration(milliseconds: 350), () {
      _filtro = texto;
      _cargarDatos();
    });
  }

  // ===========================================================================
  //  CREATE / UPDATE: abrir el formulario
  // ===========================================================================

  Future<void> _abrirFormulario({Estudiante? estudiante}) async {
    final bool? seGuardo = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => FormularioEstudianteScreen(estudiante: estudiante),
      ),
    );

    if (!mounted || seGuardo != true) return;

    await _cargarDatos();
    if (!mounted) return;
    Dialogos.snack(
      context,
      estudiante == null ? 'Estudiante registrado' : 'Estudiante actualizado',
    );
  }

  /// UPDATE desde el Switch de la tarjeta: PUT a la API y luego la cache.
  Future<void> _cambiarEstado(Estudiante e, bool activo) async {
    try {
      await _repo.cambiarEstado(e, activo: activo);
      await _cargarDatos();
    } on ApiException catch (ex) {
      if (!mounted) return;
      await _cargarDatos(); // devuelve el switch a su valor real
      if (!mounted) return;
      Dialogos.snack(context, ex.mensaje, esError: true);
    }
  }

  // ===========================================================================
  //  DELETE: con confirmacion (S12) y opcion de deshacer
  // ===========================================================================

  Future<void> _eliminar(Estudiante e) async {
    final bool confirmado = await Dialogos.confirmar(
      context,
      titulo: 'Eliminar estudiante',
      mensaje:
          'Se eliminara a ${e.nombreCompleto} (codigo ${e.codigo}).\n\n'
          'Esta accion no se puede deshacer despues de cerrar el aviso.',
      textoAceptar: 'Eliminar',
      esDestructivo: true,
    );

    if (!confirmado || !mounted) return;

    try {
      await _repo.eliminar(e);
    } on ApiException catch (ex) {
      if (!mounted) return;
      await Dialogos.informar(context,
          titulo: 'No se pudo eliminar', mensaje: ex.mensaje, esError: true);
      return;
    }
    await _cargarDatos();
    if (!mounted) return;

    // SnackBar con accion "Deshacer": vuelve a insertar el registro.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${e.nombreCompleto} eliminado'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Deshacer',
          // Se vuelve a crear en la API: el servidor le asigna un id nuevo.
          onPressed: () async {
            try {
              await _repo.crear(e.copyWith(id: null, apiId: ''));
              await _cargarDatos();
            } on ApiException catch (ex) {
              if (!mounted) return;
              Dialogos.snack(context, ex.mensaje, esError: true);
            }
          },
        ),
      ),
    );
  }

  Future<void> _eliminarTodos() async {
    if (_resumen.total == 0) {
      Dialogos.snack(context, 'No hay nada que borrar', esError: true);
      return;
    }

    final bool confirmado = await Dialogos.confirmar(
      context,
      titulo: 'Vaciar la base de datos',
      mensaje: 'Se eliminaran los ${_resumen.total} registros guardados. '
          'Seguro que quieres continuar?',
      textoAceptar: 'Si, borrar todo',
      esDestructivo: true,
    );

    if (!confirmado || !mounted) return;

    final NavigatorState nav = Navigator.of(context, rootNavigator: true);
    Dialogos.mostrarCargando(context, 'Eliminando en la API...');
    try {
      final int borrados = await _repo.eliminarTodos();
      nav.pop();
      await _cargarDatos();
      if (!mounted) return;
      Dialogos.snack(context, '$borrados registros eliminados');
    } on ApiException catch (ex) {
      nav.pop();
      if (!mounted) return;
      await Dialogos.informar(context,
          titulo: 'No se pudo borrar todo', mensaje: ex.mensaje, esError: true);
    }
  }

  // ===========================================================================
  //  CONSUMO DE API: descargar e insertar en SQLite
  // ===========================================================================

  /// Genera estudiantes de ejemplo y los SUBE a la API con POST.
  Future<void> _importarDesdeApi() async {
    // Se captura el navegador ANTES del await para cerrar el dialogo
    // sin usar un BuildContext que podria haber quedado invalido.
    final NavigatorState navegador = Navigator.of(context, rootNavigator: true);

    Dialogos.mostrarCargando(context, 'Creando estudiantes en la API...');

    try {
      final int creados = await _repo.importarDeEjemplo(cantidad: 8);

      navegador.pop(); // cierra el dialogo de carga
      await _cargarDatos();
      if (!mounted) return;

      Dialogos.snack(
        context,
        creados == 0
            ? 'No se creo ninguno: los codigos generados ya existian'
            : '$creados estudiantes creados en la API',
      );
    } on ApiException catch (e) {
      navegador.pop();
      if (!mounted) return;
      await Dialogos.informar(
        context,
        titulo: 'Error al escribir en la API',
        mensaje: e.mensaje,
        esError: true,
      );
    } catch (e) {
      navegador.pop();
      if (!mounted) return;
      await Dialogos.informar(
        context,
        titulo: 'Error inesperado',
        mensaje: '$e',
        esError: true,
      );
    }
  }

  /// READ contra la API: vuelve a pedir todos los registros conocidos
  /// y reemplaza la cache local con lo que responda el servidor.
  Future<void> _sincronizar({bool silencioso = false}) async {
    try {
      final ResultadoSync r = await _repo.sincronizar();
      await _cargarDatos();
      if (!mounted || silencioso) return;

      Dialogos.snack(
        context,
        r.desaparecidos == 0
            ? '${r.descargados} estudiantes sincronizados desde la API'
            : '${r.descargados} sincronizados · ${r.desaparecidos} '
                'ya no existian en el servidor',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      Dialogos.snack(context, e.mensaje, esError: true);
    }
  }

  // ===========================================================================
  //  Resumen por carrera (GROUP BY)
  // ===========================================================================

  Future<void> _mostrarResumenPorCarrera() async {
    final Map<String, int> conteo = await _repo.conteoPorCarrera();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        final ThemeData tema = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Estudiantes por carrera',
                  style: tema.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Consulta SQL con GROUP BY',
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                if (conteo.isEmpty)
                  const Text('Todavia no hay estudiantes registrados.')
                else
                  // Flexible evita desbordes si hay muchas carreras.
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: conteo.entries.map((MapEntry<String, int> fila) {
                        final Color color = AppColores.porCarrera(fila.key);
                        final double proporcion =
                            _resumen.total == 0 ? 0 : fila.value / _resumen.total;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      fila.key,
                                      style: tema.textTheme.bodyMedium,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${fila.value}',
                                    style: tema.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: proporcion,
                                  minHeight: 8,
                                  backgroundColor:
                                      color.withValues(alpha: 0.15),
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(color),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _cerrarSesion() async {
    final bool confirmado = await Dialogos.confirmar(
      context,
      titulo: 'Cerrar sesion',
      mensaje: 'Volveras a la pantalla de ingreso.',
      textoAceptar: 'Cerrar sesion',
    );
    if (!confirmado || !mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  // ===========================================================================
  //  UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstantes.nombreApp),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sincronizar con la API',
            icon: const Icon(Icons.sync),
            onPressed: _sincronizar,
          ),
          IconButton(
            tooltip: 'Crear estudiantes de ejemplo en la API',
            icon: const Icon(Icons.cloud_upload_outlined),
            onPressed: _importarDesdeApi,
          ),
          PopupMenuButton<String>(
            tooltip: 'Mas opciones',
            onSelected: (String opcion) {
              switch (opcion) {
                case 'sincronizar':
                  _sincronizar();
                case 'resumen':
                  _mostrarResumenPorCarrera();
                case 'borrar':
                  _eliminarTodos();
                case 'salir':
                  _cerrarSesion();
              }
            },
            itemBuilder: (_) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'sincronizar',
                child: ListTile(
                  leading: Icon(Icons.sync),
                  title: Text('Sincronizar con la API'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem<String>(
                value: 'resumen',
                child: ListTile(
                  leading: Icon(Icons.bar_chart),
                  title: Text('Resumen por carrera'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem<String>(
                value: 'borrar',
                child: ListTile(
                  leading: Icon(Icons.delete_sweep_outlined),
                  title: Text('Borrar todo'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'salir',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Cerrar sesion'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),

      body: Column(
        children: <Widget>[
          _barraSuperior(),
          Expanded(
            child: RefreshIndicator(
              // Deslizar hacia abajo vuelve a leer desde la API.
              onRefresh: _sincronizar,
              child: _construirCuerpo(),
            ),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Nuevo'),
      ),
    );
  }

  /// Buscador + contadores.
  Widget _barraSuperior() {
    final ThemeData tema = Theme.of(context);

    return Container(
      color: tema.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: <Widget>[
          TextField(
            controller: _ctrlBusqueda,
            onChanged: _alBuscar,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar por nombre, codigo o correo',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
              suffixIcon: _ctrlBusqueda.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _ctrlBusqueda.clear();
                        _alBuscar('');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _chipContador(
                Icons.groups_outlined,
                'Total',
                _resumen.total,
                AppColores.primario,
              ),
              const SizedBox(width: 8),
              _chipContador(
                Icons.how_to_reg,
                'Activos',
                _resumen.activos,
                AppColores.exito,
              ),
              const SizedBox(width: 8),
              _chipContador(
                Icons.person_off_outlined,
                'Inactivos',
                _resumen.inactivos,
                AppColores.advertencia,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chipContador(IconData icono, String etiqueta, int valor, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.30)),
        ),
        child: Column(
          children: <Widget>[
            Icon(icono, color: color, size: 20),
            const SizedBox(height: 2),
            Text(
              '$valor',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                color: color,
              ),
            ),
            Text(etiqueta, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _construirCuerpo() {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_estudiantes.isEmpty) {
      return _estadoVacio();
    }

    return ListView.builder(
      // physics explicito: mantiene activo el RefreshIndicator.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 4, bottom: 90),
      itemCount: _estudiantes.length,
      itemBuilder: (BuildContext ctx, int indice) {
        final Estudiante e = _estudiantes[indice];
        return EstudianteCard(
          // La key ayuda a Flutter a reusar el estado correcto de cada tarjeta.
          key: ValueKey<int>(e.id!),
          estudiante: e,
          onEditar: () => _abrirFormulario(estudiante: e),
          onEliminar: () => _eliminar(e),
          onCambiarEstado: (bool activo) => _cambiarEstado(e, activo),
        );
      },
    );
  }

  Widget _estadoVacio() {
    final bool buscando = _filtro.trim().isNotEmpty;
    final ThemeData tema = Theme.of(context);

    // ListView (y no Column) para que el "pull to refresh" siga funcionando.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 72, 32, 32),
          child: Column(
            children: <Widget>[
              Icon(
                buscando ? Icons.search_off : Icons.groups_outlined,
                size: 76,
                color: tema.colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                buscando
                    ? 'Sin resultados para "$_filtro"'
                    : 'Todavia no hay estudiantes',
                textAlign: TextAlign.center,
                style: tema.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                buscando
                    ? 'Prueba con otro nombre, codigo o correo.'
                    : 'Registra uno con el boton Nuevo, o crea una lista '
                        'de ejemplo directamente en la API.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              if (!buscando)
                OutlinedButton.icon(
                  onPressed: _importarDesdeApi,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Crear ejemplos en la API'),
                ),
              const SizedBox(height: 28),
              // S15: el pie de pagina cambia segun la plataforma.
              Text(
                'Ejecutando en ${_nombrePlataforma()}',
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: tema.colorScheme.outline),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Sesion S15: UniversalPlatform para detectar donde corre la app.
  String _nombrePlataforma() {
    if (UniversalPlatform.isAndroid) return 'Android';
    if (UniversalPlatform.isIOS) return 'iOS';
    if (UniversalPlatform.isWeb) return 'Web';
    if (UniversalPlatform.isWindows) return 'Windows';
    if (UniversalPlatform.isMacOS) return 'macOS';
    if (UniversalPlatform.isLinux) return 'Linux';
    return 'una plataforma desconocida';
  }
}
