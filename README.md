# Shifto

<!-- AUTO:START:META -->
![Versión](https://img.shields.io/badge/versión-1.0.0%2B8-E5A93B?style=flat-square)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square)
![Privacidad](https://img.shields.io/badge/100%25%20Offline-Sin%20servidores-5C8D73?style=flat-square)
![SQLite](https://img.shields.io/badge/SQLite-Esquema%20v5-4A6FA5?style=flat-square)

> **Estado del proyecto:** `v1.0.0+8` · **Archivos Dart:** `14` · **Última actualización:** `2026-12-26`
<!-- AUTO:END:META -->

**Shifto** es una aplicación móvil de calendario de turnos diseñada para trabajadores a turnos rotativos, sanitarios, industria, seguridad y parejas que necesitan cuadrar su vida sin lidiar con interfaces recargadas, anuncios ni cuentas en la nube.

Su filosofía se apoya en tres pilares: **velocidad al pintar turnos**, **diseño limpio con revelación progresiva** (inspiración Editorial Suizo) y **privacidad total 100 % local y offline**.

---

## Tabla de contenidos

1. [Funcionalidades principales](#funcionalidades-principales)
2. [Ediciones y estilos visuales](#ediciones-y-estilos-visuales)
3. [Arquitectura del proyecto](#arquitectura-del-proyecto)
4. [Modelo de datos y capa nativa](#modelo-de-datos-y-capa-nativa)
5. [Compilación y variantes (Feature Flags)](#compilación-y-variantes-feature-flags)
6. [Seguridad y privacidad](#seguridad-y-privacidad)
7. [Hoja de ruta](#hoja-de-ruta)
8. [Historial reciente](#historial-reciente)

---

## Funcionalidades principales

### Calendario y edición ultrarrápida
* **Vista mensual limpia:** cabecera de una sola línea, cambio de mes por gesto horizontal (*swipe*), selector rápido de mes/año, botón **Hoy**, fines de semana diferenciados y columna opcional de número de semana ISO (`S01–S53`).
* **Modo Pintar por arrastre:** activa el pincel, elige un turno y desliza el dedo sobre los días para rellenar semanas enteras en segundos.
* **Patrones largos y ciclos:** aplica plantillas predefinidas (`5M·2L·5T·2L·5N·2L`, `6×4`, `4×2`) o secuencias personalizadas sobre 1, 3, 6 o 12 meses sin sobrescribir festivos ni notas.
* **Turnos personalizables:** crea, edita y colorea tus propios turnos (sigla de 1 a 3 caracteres, nombre, horario, duración en horas y hora de despertador sugerida).
* **Vista anual panorámica:** los 12 meses en 2 columnas con cada día coloreado, indicador de notas, franja de pareja y salto directo al mes tocando sobre él.

### Productividad, nómina y seguimiento diario
* **Múltiples notas por día (checklist):** añade tantos recordatorios como necesites por fecha, márcalos como completados o elimínalos uno a uno. Cada casilla muestra indicadores visuales (`•`, `••`, `•••`, `•••+`).
* **Alarmas nativas en el móvil:** crea la alarma directamente en la app Reloj del teléfono (`AlarmClock.ACTION_SET_ALARM`) usando la hora sugerida de cada turno para evitar que el ahorro de batería bloquee el despertador.
* **Control de cambios de turno (`⇄`):** anota en cualquier día con qué compañero has cambiado el turno (*se lo hago yo* / *me lo hace él*). La casilla marca `⇄` y la pestaña **Resumen** calcula el balance neto por compañero (*Te debe X / Le debes Y / En paz*).
* **Festivos y horas extra:** marca festivos manualmente o carga los 10 festivos nacionales de España de cualquier año en 1 toque (cálculo algorítmico offline, incluido Viernes Santo). Registra `+Xh extra` por día para contrastar la nómina.
* **Estadísticas y buscador:** totales por **Mes**, **Año** o **Rango (Desde / Hasta)**, base de cálculo de 5 o 7 días/semana, casilla **Global** para incluir o excluir turnos (ej. vacaciones o bajas), bloque de **Notas cercanas (30 días)** y **Buscador global de notas**.

### Modo Pareja y exportación
* **Modo Pareja sin servidores:** comparte tu cuadrante por código **QR**, archivo `.shifto` o texto copiado (nunca se exportan tus notas privadas). Al cargar el de tu pareja aparece su franja bajo cada día y se resaltan los días libres en común.
* **Buscador «¿Cuándo libramos juntos?»:** analiza los próximos 6 meses entre ambos cuadrantes, agrupa rachas libres y destaca los fines de semana completos coincidentes.
* **Tarjeta PNG «Compartir mes»:** genera una imagen limpia en alta resolución (`1080×1360`) con leyenda de turnos, sin notas privadas y sin barras del sistema, lista para enviar por WhatsApp.

### Migración y respaldo local
* **Importador de calendarios:** lee en modo solo lectura los calendarios locales de Android (Google Calendar, Samsung Calendar o Shifter sincronizado) o archivos estándar `.ics`, con un asistente que agrupa los títulos para mapear cada uno a un turno, a nota o ignorarlo.
* **Copia de seguridad completa (`.shiftobackup`):** exporta y restaura turnos personalizados, calendario, festivos, horas extra, cambios y notas en un archivo comprimido con verificación de integridad.
* **Widgets de inicio Android (4×1 y 4×4):** muestran el turno actual y el mes directamente en el escritorio del móvil.

---

## Ediciones y estilos visuales

Shifto incluye **6 diseños visuales** (todos con soporte para **Modo claro** y **Modo oscuro**) y admite **vista previa** de las funciones Pro antes de desbloquearlas:

| Función / Diseño | Versión Gratuita | Versión Pro |
| :--- | :---: | :---: |
| Calendario completo, arrastre, patrones, notas, alarmas, festivos, cambios y estadísticas | ✅ | ✅ |
| Importador (Google Calendar / `.ics`), tarjeta PNG y copia `.shiftobackup` | ✅ | ✅ |
| Enviar mi cuadrante a mi pareja (QR / `.shifto`) | ✅ | ✅ |
| Cargar capa de pareja + buscador «¿Cuándo libramos juntos?» | Vista previa | ✅ |
| Widgets de pantalla de inicio (4×1 y 4×4) | — | ✅ |
| Diseño **Editorial Suizo** (claro y oscuro) | ✅ | ✅ |
| 5 diseños adicionales (*Nativo Táctil*, *Industrial Técnico*, *Bloque Sólido*, *Minimal Zen*, *Agenda Barra*) | Vista previa | ✅ |

---

## Arquitectura del proyecto

<!-- AUTO:START:TREE -->
```text
lib/
├── main.dart  # Entrada principal, estado global, navegacion y pantallas (Mes, Año, Resumen, Ajustes)
├── data/
│   ├── backup_codec.dart  # Codificador/decodificador .shiftobackup con zlib y checksum FNV-1a
│   ├── billing_service.dart  # Google Play Billing (compra unica Pro, restauracion y cache offline)
│   ├── calendar_importer.dart  # Parser RFC 5545 para archivos .ics y agrupacion inteligente de eventos
│   ├── db_helper.dart  # Base de datos SQLite local, migraciones, festivos offline y copias de seguridad
│   ├── month_card_exporter.dart  # Renderizador Canvas en PNG (1080x1360) para compartir el mes limpio
│   ├── native_sync.dart  # Puente MethodChannel hacia Kotlin (widgets 4x1/4x4, alarmas y calendarios)
│   └── partner_codec.dart  # Codificador/decodificador .shifto y QR para Modo Pareja sin notas privadas
├── l10n/
│   └── app_strings.dart  # Cadenas localizadas (ES, EN, FR, DE, IT, PT)
├── theme/
│   └── shifto_theme.dart  # Sistema de 6 estilos visuales en modo claro y oscuro
└── widgets/
    ├── modals.dart  # Modales de turnos, patrones, Modo Pareja, QR, importador, guias y backup
    ├── onboarding_screen.dart  # Bienvenida inicial de 3 pantallas en 6 idiomas
    ├── phase2_sheets.dart  # Modales de tarjeta PNG, buscador de libres juntos, cambios y horas extra
    └── pro_paywall_sheet.dart  # Modal de desbloqueo Shifto Pro y restauracion de compra
```
<!-- AUTO:END:TREE -->

---

## Modelo de datos y capa nativa

### Base de datos SQLite local (`shifto_v1.db`)
Toda la información reside únicamente en el dispositivo mediante `sqflite` con migraciones automáticas sin pérdida de datos:

| Tabla | Propósito | Campos clave |
| :--- | :--- | :--- |
| `shift_types` | Catálogo de turnos configurados por el usuario | `code`, `name`, `color_value`, `hours`, `schedule`, `sort_order`, `alarm_hour`, `alarm_minute` |
| `day_entries` | Estado de cada fecha del calendario | `date_key` (`YYYY-MM-DD`), `shift_code`, `is_holiday`, `extra_hours`, `swap_person`, `swap_dir` |
| `day_notes` | Múltiples notas y checklist por fecha | `id`, `date_key`, `text`, `is_done`, `created_at` |
| `partner_entries` | Capa local del cuadrante de pareja | `date_key`, `shift_code`, `color_value`, `label` |

### Puente nativo Android (`MethodChannel('app.shifto/native')`)
Implementado en Kotlin (`MainActivity.kt` y `ShiftoWidgetRenderer.kt`) sin dependencias innecesarias:
* `syncData`: persiste el snapshot en `SharedPreferences`, refresca los widgets 4×1 y 4×4 y envía el paquete al canal Wearable.
* `setAlarm`: lanza `AlarmClock.ACTION_SET_ALARM` en la app Reloj del sistema.
* `listDeviceCalendars` / `readDeviceCalendarEvents`: consulta `CalendarContract` en modo **solo lectura** bajo permiso explícito `READ_CALENDAR`.

---

## Compilación y variantes (Feature Flags)

### Requisitos previos
* Flutter SDK (canal `stable`) y Android SDK configurados (`flutter doctor`).
* Dependencias instaladas con `flutter pub get`.

### Análisis estático
~~bash
flutter analyze
~~

### Generar APKs optimizados y ofuscados
Desde el mismo código fuente se compilan distintas ediciones mediante `--dart-define`:

| Variante | Comando de compilación | Comportamiento |
| :--- | :--- | :--- |
| **Familia (Pro permanente)** | `flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info --dart-define=BETA_PRO=true` | Todas las funciones Pro activas sin caducidad. |
| **Beta pública (Pro temporal)** | `flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info --dart-define=PRO_UNTIL=2027-01-23` | Pro activo hasta la fecha indicada; al vencer pasa a Gratis sin borrar datos. |
| **Versión Gratuita pura** | `flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info` | Edición gratuita con vistas previas de Pro. |
| **Desarrollo (con interruptor)** | Añadir `--dart-define=DEV_TOGGLE=true` a cualquier compilación | Habilita 7 toques en la tarjeta de versión (Ajustes) para alternar Pro/Gratis. |

El binario principal para teléfonos modernos queda en:
`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

> **Compilación iOS:** el repositorio incluye `codemagic.yaml` preparado para compilar el `.ipa` en macOS (actualmente en pausa hasta finalizar el pulido en Android).

---

## Seguridad y privacidad

* **Cero servidores y cero cuentas:** Shifto no realiza peticiones a servidores propios ni recopila analíticas.
* **Notas estrictamente privadas:** ni el Modo Pareja (QR / `.shifto`) ni la tarjeta PNG exportan jamás las notas del usuario.
* **Integridad de copias y archivos:** los formatos `.shiftobackup` y `.shifto` usan compresión `zlib`, límites estrictos de tamaño/registros, saneamiento de caracteres de control y verificación de integridad por *checksum* FNV-1a antes de escribir en SQLite.
* **Protección de código:** las compilaciones de distribución usan `--obfuscate` con símbolos separados en `build/debug-info`.
* **Control anti-retroceso en betas temporales:** en compilaciones con `PRO_UNTIL`, la app guarda la última marca temporal observada para impedir extender el periodo atrasando el reloj del teléfono.

---

## Hoja de ruta

* [x] **Fase 1 · Rediseño limpio (`v0.4.0`):** cabecera de 1 línea, cambio de mes por *swipe*, panel de día en *Bottom Sheet*, barra inferior compacta y número de semana ISO.
* [x] **Fase 2 · Diferenciación (`v0.5.0`):** tarjeta PNG «Compartir mes», buscador «¿Cuándo libramos juntos?», balance de cambios de turno `⇄`, festivos offline y horas extra.
* [ ] **Fase 3 · Publicación (`v1.0.0`):** bienvenida inicial (3 pantallas), firma definitiva con `keystore`, paquete `.aab`, integración de Google Play Billing y adaptación de puentes nativos iOS en Swift.

---

## Historial reciente

<!-- AUTO:START:CHANGELOG -->
- `2648003` (2026-12-26) — Shifto v0.6.0 - Neon con brillo por turno, sin festivos ES, sin widgets manuales y SQLite v5
- `7566a40` (2026-12-26) — Shifto v0.6.0 - Nuevo icono, estilo Neon Pro, 6 idiomas, .shiftobck, cupo anual, .ics y tests
- `132a6be` (2026-12-24) — Docs: Añadir README.md detallado y actualizacion automatica
- `0e2fbda` (2026-12-24) — Shifto v0.5.0 - Rediseño limpio, tarjeta PNG, festivos/extras, cambios y libres juntos
- `120fd2c` (2026-12-23) — Shifto v0.3.0 - Calendario, notas, alarmas, importador y modo pareja
<!-- AUTO:END:CHANGELOG -->

---

*Documentación sincronizada automáticamente con `scripts/update_readme.py`.*
