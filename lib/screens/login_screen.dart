import 'package:flutter/material.dart';

import '../utils/constantes.dart';
import '../utils/validadores.dart';
import '../widgets/dialogos.dart';
import 'lista_estudiantes_screen.dart';

/// Pantalla de acceso (sesion S13: campos de email y password).
///
/// Es una validacion local de demostracion: no hay servidor de autenticacion.
/// Su objetivo es mostrar el uso de `TextFormField` con `obscureText`,
/// el icono para mostrar/ocultar la contrasena y los validadores.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _claveFormulario = GlobalKey<FormState>();

  final TextEditingController _ctrlCorreo = TextEditingController();
  final TextEditingController _ctrlPassword = TextEditingController();

  bool _ocultarPassword = true;
  bool _verificando = false;

  @override
  void dispose() {
    _ctrlCorreo.dispose();
    _ctrlPassword.dispose();
    super.dispose();
  }

  Future<void> _iniciarSesion() async {
    if (!(_claveFormulario.currentState?.validate() ?? false)) return;

    setState(() => _verificando = true);

    // Simula la espera de una peticion de red.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final bool credencialesOk =
        _ctrlCorreo.text.trim().toLowerCase() == AppConstantes.correoDemo &&
            _ctrlPassword.text == AppConstantes.passwordDemo;

    setState(() => _verificando = false);

    if (!credencialesOk) {
      await Dialogos.informar(
        context,
        titulo: 'Acceso denegado',
        mensaje: 'El correo o la contrasena no son correctos.',
        esError: true,
      );
      return;
    }

    if (!mounted) return;
    // pushReplacement: ya no se puede volver al login con el boton atras.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => const ListaEstudiantesScreen(),
      ),
    );
  }

  /// Rellena las credenciales del demo (comodidad para la presentacion).
  void _usarDemo() {
    _ctrlCorreo.text = AppConstantes.correoDemo;
    _ctrlPassword.text = AppConstantes.passwordDemo;
    _claveFormulario.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              // Limita el ancho para que no se estire en tablet o web.
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _claveFormulario,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: 20),
                    _logo(),
                    const SizedBox(height: 28),
                    Text(
                      AppConstantes.nombreApp,
                      textAlign: TextAlign.center,
                      style: tema.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColores.primario,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ingresa con tu cuenta institucional',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // ---------------- Campo correo ----------------
                    TextFormField(
                      controller: _ctrlCorreo,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Correo',
                        hintText: 'docente@tecsup.edu.pe',
                        prefixIcon: Icon(Icons.alternate_email),
                        border: OutlineInputBorder(),
                      ),
                      validator: Validadores.correo,
                    ),
                    const SizedBox(height: 16),

                    // ---------------- Campo contrasena ----------------
                    TextFormField(
                      controller: _ctrlPassword,
                      // obscureText oculta el texto con puntos.
                      obscureText: _ocultarPassword,
                      textInputAction: TextInputAction.done,
                      // Enter en el teclado tambien envia el formulario.
                      onFieldSubmitted: (_) {
                        if (!_verificando) _iniciarSesion();
                      },
                      decoration: InputDecoration(
                        labelText: 'Contrasena',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _ocultarPassword ? 'Mostrar' : 'Ocultar',
                          icon: Icon(
                            _ocultarPassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _ocultarPassword = !_ocultarPassword,
                          ),
                        ),
                      ),
                      validator: Validadores.password,
                    ),
                    const SizedBox(height: 28),

                    // ---------------- Boton ingresar ----------------
                    FilledButton.icon(
                      onPressed: _verificando ? null : _iniciarSesion,
                      icon: _verificando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.login),
                      label: Text(
                        _verificando ? 'Verificando...' : 'Ingresar',
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _verificando ? null : _usarDemo,
                      icon: const Icon(Icons.bolt, size: 18),
                      label: const Text('Usar credenciales de demostracion'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logo() {
    // Center evita que crossAxisAlignment.stretch estire el cuadrado.
    return Center(
      child: Container(
        width: 88,
        height: 88,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColores.primario,
          borderRadius: BorderRadius.circular(24),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppColores.primario.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Icon(Icons.school, color: Colors.white, size: 46),
      ),
    );
  }
}
