# Registro de Estudiantes — CRUD con SQLite + consumo de API

Aplicaciones Móviles Multiplataforma · Flutter 3.47 · Dart 3.13

Elemento de capacidad: **Consumir API en Flutter**
Indicación: **CRUD con SQLite**

La app resuelve las dos cosas a la vez: el CRUD completo trabaja contra una base
de datos **SQLite local**, y además **consume una API REST pública** para
importar una lista de estudiantes de prueba a esa base de datos.

---

## 1. Qué hace

| Operación | Dónde se ve en la app | Método del `DatabaseHelper` |
|---|---|---|
| **C**reate | Botón *Nuevo* → formulario | `insertar()` |
| **R**ead | Lista principal + buscador | `obtenerTodos()`, `obtenerPorId()` |
| **U**pdate | Icono lápiz + switch Activo | `actualizar()`, `cambiarEstado()` |
| **D**elete | Icono papelera (con confirmación y *Deshacer*) | `eliminar()`, `eliminarTodos()` |
| Consumo de API | Icono nube en la barra superior | `EstudianteApiService` + `insertarVarios()` |
| Agrupación SQL | Menú → *Resumen por carrera* | `contarPorCarrera()` (`GROUP BY`) |

**API usada:** `https://randomuser.me/api/` — pública, sin API key.
Entrega nombres y fotos reales; la app genera a partir de ellos el correo
institucional `@tecsup.edu.pe` y un código de 10 dígitos, para que los datos
importados cumplan **las mismas validaciones** que el formulario manual.

---

## 2. Cómo cada sesión de clase está representada

| Sesión | Tema de clase | Dónde está en el código |
|---|---|---|
| **S11** | SQLite II | `lib/database/database_helper.dart` |
| **S12** | Alertas y Cupertino Dialog | `lib/widgets/dialogos.dart` |
| **S13** | TextFormField, email, password | `lib/screens/formulario_estudiante_screen.dart`, `lib/screens/login_screen.dart`, `lib/utils/validadores.dart` |
| **S14** | Container y AnimatedContainer | `lib/widgets/estudiante_card.dart` |
| **S15** | UniversalPlatform | `lib/widgets/dialogos.dart`, `lib/database/inicializar_db.dart` |

---

## 3. Estructura del proyecto

```
lib/
├── main.dart                          Punto de entrada y tema
├── models/
│   └── estudiante.dart                Modelo + conversión SQLite <-> Dart
├── database/
│   ├── database_helper.dart           ★ Todo el CRUD de SQLite (S11)
│   └── inicializar_db.dart            Motor de SQLite según plataforma (S15)
├── services/
│   └── estudiante_api_service.dart    ★ Consumo de la API REST
├── screens/
│   ├── login_screen.dart              Email + password (S13)
│   ├── lista_estudiantes_screen.dart  Pantalla principal del CRUD
│   └── formulario_estudiante_screen.dart  Alta y edición (S13)
├── widgets/
│   ├── estudiante_card.dart           Tarjeta con AnimatedContainer (S14)
│   └── dialogos.dart                  AlertDialog / CupertinoDialog (S12 + S15)
└── utils/
    ├── constantes.dart                Carreras, colores, textos
    └── validadores.dart               Validadores reutilizables (S13)

test/                                  51 pruebas automatizadas
```

---

## 4. Cómo ejecutarla

```bash
flutter pub get
flutter run            # con un emulador Android abierto
```

**Credenciales del login (demo):**

```
Correo:     docente@tecsup.edu.pe
Contraseña: Tecsup2026
```

El botón *"Usar credenciales de demostración"* las rellena solo — útil
durante la presentación para no teclear en vivo.

### Primer arranque

La base de datos empieza vacía. Dos formas de llenarla:

1. Botón **Nuevo** → registrar un estudiante a mano (muestra las validaciones).
2. Icono de **nube** arriba a la derecha → importa 10 estudiantes de la API.

---

## 5. Pruebas

```bash
flutter test       # 51 pruebas
flutter analyze    # sin advertencias
```

| Archivo | Qué cubre |
|---|---|
| `database_helper_test.dart` | Las 4 operaciones CRUD contra SQLite real, código duplicado, `GROUP BY`, conversión bool/fecha |
| `estudiante_api_service_test.dart` | Mapeo del JSON de la API y manejo de errores (500, JSON inválido, lista vacía), con cliente HTTP simulado |
| `lista_estudiantes_screen_test.dart` | Flujos de la UI: listar, expandir tarjeta, eliminar con confirmación, cancelar, switch |
| `validadores_test.dart` | Reglas de correo, código, contraseña, nombre y carrera |
| `widget_test.dart` | Validación del formulario de login |

---

## 6. Detalles técnicos que vale la pena mencionar en clase

**SQLite no tiene booleanos ni fechas.** En `estudiante.dart`, `activo` se
guarda como `INTEGER` (1/0) y `fecha_registro` como `TEXT` en ISO-8601. La
conversión vive en `toMap()` / `fromMap()`.

**Nunca se concatena texto del usuario en el SQL.** Todas las consultas usan
parámetros `?` con `whereArgs`, que es lo que evita la inyección SQL:

```dart
where: 'codigo = ?',
whereArgs: <Object?>[codigo],
```

**El código de estudiante es `UNIQUE` en la tabla.** La app valida dos veces:
antes de guardar (`existeCodigo()`) y capturando la excepción de SQLite
(`isUniqueConstraintError()`), que se traduce a `CodigoDuplicadoException`.

**La importación usa `batch`.** Insertar 10 filas una por una abriría 10
transacciones; `insertarVarios()` las manda en un solo lote con
`ConflictAlgorithm.ignore` para saltar los códigos repetidos.

**No se usa un `BuildContext` después de un `await`.** Antes de cada operación
asíncrona se guarda el `NavigatorState` en una variable, y después se comprueba
`mounted`. Es el error más común al mezclar `async` con diálogos.

**El cliente HTTP es inyectable.** `EstudianteApiService({http.Client? cliente})`
permite pasar un cliente falso en las pruebas, por eso los tests de la API
corren sin internet.

---

## 7. Guion sugerido para la presentación (~10 min)

| Min | Qué mostrar | Archivo a abrir |
|---|---|---|
| 0–1 | Login, validaciones en vivo (correo sin `@`, contraseña corta) | — |
| 1–2 | Importar 10 estudiantes desde la API | — |
| 2–3 | El JSON y el mapeo a objetos Dart | `estudiante_api_service.dart` |
| 3–4 | La tabla `CREATE TABLE` y el singleton | `database_helper.dart` (arriba) |
| 4–6 | Los 4 métodos CRUD, uno por uno | `database_helper.dart` (secciones) |
| 6–7 | Crear un estudiante a mano; código duplicado a propósito | `formulario_estudiante_screen.dart` |
| 7–8 | Tocar una tarjeta: `AnimatedContainer` (S14) | `estudiante_card.dart` |
| 8–9 | Eliminar: diálogo de confirmación + *Deshacer* (S12) | `dialogos.dart` |
| 9–10 | Menú → Resumen por carrera (`GROUP BY`) y `flutter test` | `database_helper.dart` |

**Preparación previa:** importa los estudiantes **antes** de empezar, para no
depender del wifi del aula. Si la API falla en vivo, la app muestra un diálogo
de error claro y el CRUD manual sigue funcionando.

---

## 8. Plataformas

| Plataforma | Estado |
|---|---|
| **Android** | Destino principal. `sqflite` usa el SQLite nativo del sistema. |
| **iOS** | Soportado por el mismo código. |
| **Web** | Compila, y `inicializar_db.dart` carga SQLite compilado a WebAssembly. Los archivos `web/sqflite_sw.js` y `web/sqlite3.wasm` se instalan con `dart run sqflite_common_ffi_web:setup`. |

---

## 9. Cómo abrir la base de datos y ver los datos

En Android el archivo vive en una carpeta privada de la app:

```
/data/data/pe.edu.tecsup.crud_estudiantes/databases/estudiantes.db
```

### Opción A — sacarlo con adb (comandos verificados)

Funciona sin root porque el build de debug es *debuggable*:

```bash
# Ver qué archivos hay
adb shell "run-as pe.edu.tecsup.crud_estudiantes ls -l databases"

# Copiarlo a la carpeta db_export/ del proyecto
adb exec-out run-as pe.edu.tecsup.crud_estudiantes cat databases/estudiantes.db > db_export/estudiantes.db
```

Luego se abre con **DB Browser for SQLite** o con la extensión **SQLite** de VS Code.

> sqflite en Android usa modo *journal*, no WAL. El archivo
> `estudiantes.db-journal` queda en 0 bytes cuando no hay transacción
> pendiente, así que **basta con copiar el `.db`**: ya contiene todo.

### Opción B — Android Studio Device Explorer

**View → Tool Windows → Device Explorer**, navegar a
`data/data/pe.edu.tecsup.crud_estudiantes/databases/`, clic derecho →
*Save As*.

### En la versión web NO hay archivo

`sqflite` web guarda la base dentro de **IndexedDB** del navegador, como
bloques binarios del sistema de archivos virtual de WebAssembly. No existe
ningún `.db` que abrir, y DevTools solo muestra blobs ilegibles. Para
inspeccionar datos con SQL hay que usar Android.

> ⚠️ Cuidado con un falso positivo: al correr `flutter test`, sqflite crea
> un archivo en `.dart_tool/sqflite_common_ffi/databases/estudiantes.db`.
> **Ese no es el de la app** — son datos de prueba. Los tests de este
> proyecto ya usan base de datos en memoria para no generarlo.

---

> El permiso `INTERNET` está declarado en
> `android/app/src/main/AndroidManifest.xml`. Flutter solo lo agrega
> automáticamente al build de *debug*, así que sin esa línea la app
> compilada en *release* no podría consumir la API.
