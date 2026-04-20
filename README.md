# Gastos v2 — Gestión financiera personal local

App Android nativa (Flutter) para llevar el control de tus finanzas personales. **100% local**: nada sale del móvil, nada va a la nube, no hay cuenta ni login. Incluye **captura automática de las notificaciones del Banco Sabadell** para que los movimientos se registren solos.

---

## Qué hace

**Control básico**
- Gastos e ingresos con categorías y balance mensual (ingresos – gastos)
- Presupuesto global del mes + presupuestos por categoría, con alertas visuales al 80% y al superarlo
- Gastos recurrentes (luz, internet, suscripciones)
- Categorías precargadas y editables

**Captura automática del Sabadell**
- Lee las notificaciones del Sabadell en segundo plano (con tu permiso explícito)
- Reconoce: compras con tarjeta, compras con Bizum, Bizum recibidos, devoluciones con tarjeta y con Bizum
- Ignora automáticamente: avisos de saldo, KYC, correspondencia, informes fiscales, recordatorios de Bizum a medias
- Detecta duplicados y no los registra dos veces
- Cuando llega una devolución, la asocia al gasto original y lo marca como compensado
- Si un cobro encaja con un recurrente tuyo, lo marca como capturado del mes (no duplica)

**Inteligencia**
- **Insights automáticos** en el inicio: proyección del mes, comparativa con el mes anterior, detección de gastos hormiga, suscripciones fantasma que no has dado de alta
- **Reglas de auto-categorización**: Mercadona → Alimentación, Spotify → Suscripciones, etc. La app aprende cuando corriges una categoría
- **Metas de ahorro** con fecha objetivo y cálculo de cuánto ahorrar al mes

**Extras**
- Buscador de movimientos por comercio o nota
- Gráficos de distribución por categoría y comparativa ingresos/gastos de 6 meses
- Registro completo de notificaciones procesadas (qué se hizo con cada una y por qué)
- Tema claro/oscuro automático

---

## Estructura del proyecto

```
gastos_app/
├── pubspec.yaml
├── README.md
├── .github/workflows/build.yml       ← compilación en la nube
├── android/                          ← configuración nativa
└── lib/
    ├── main.dart
    ├── theme/app_theme.dart
    ├── models/models.dart            ← Movimiento, Categoria, Meta, etc.
    ├── db/db.dart                    ← SQLite local
    ├── parser/parser_sabadell.dart   ← regex para las notis del banco
    ├── services/
    │   ├── servicio_captura.dart     ← listener de notificaciones Android
    │   └── servicio_movimientos.dart ← dedupe, devoluciones, cruce, reglas
    ├── insights/motor_insights.dart  ← proyección, gastos hormiga, etc.
    ├── utils/format.dart
    └── screens/
        ├── home_shell.dart
        ├── inicio_screen.dart
        ├── movimientos_screen.dart
        ├── agregar_movimiento_screen.dart
        ├── estadisticas_screen.dart
        ├── ajustes_screen.dart
        ├── captura_screen.dart
        ├── log_notificaciones_screen.dart
        ├── reglas_screen.dart
        ├── metas_screen.dart
        ├── categorias_screen.dart
        ├── presupuestos_screen.dart
        └── recurrentes_screen.dart
```

---

## Cómo compilar la app y llevarla al móvil

Al no tener Flutter instalado, la vía más rápida es **GitHub Actions** (compila en la nube). Alternativamente puedes instalarlo localmente.

### Camino A — GitHub Actions (recomendado)

**1.** Descomprime el ZIP en tu ordenador.

**2.** Crea una cuenta en [github.com](https://github.com) si no la tienes. Crea un repositorio nuevo (puede ser privado), llámalo por ejemplo `gastos-app`.

**3.** Sube la carpeta del proyecto al repositorio:
- Desde la web del repo → "Add file" → "Upload files"
- Arrastra **todo el contenido** de la carpeta `gastos_app/` (incluyendo `.github`, `android`, `lib`, etc.)
- Commit → listo

**4.** Ve a la pestaña **Actions** del repo en GitHub. Verás que se está ejecutando el workflow "Build APK" (el que está en `.github/workflows/build.yml`). Tarda unos 5-7 minutos.

**5.** Cuando termine (círculo verde), pulsa sobre el job completado. Abajo verás una sección **Artifacts** con `gastos-apk`. Descárgalo en tu móvil.

**6.** Descomprime el ZIP → dentro está el `app-release.apk`. Ábrelo:
- Android te pedirá permiso para instalar apps de orígenes desconocidos → acéptalo
- Se instalará "Gastos" como una app más

**7.** Al abrirla por primera vez ya puedes usarla. Ve al siguiente apartado para activar la captura del Sabadell.

### Camino B — Compilación local (si prefieres)

Tiempo estimado: 30-45 min la primera vez.

**Instalación:**
1. Instala Flutter: <https://docs.flutter.dev/get-started/install>
2. Instala Android Studio: <https://developer.android.com/studio>
3. Acepta licencias:
   ```bash
   flutter doctor --android-licenses
   ```
4. Verifica: `flutter doctor` (todo debe salir en verde excepto iOS, que no usamos)

**Compilación:**
```bash
cd gastos_app
flutter pub get
flutter build apk --release
```

El APK queda en `build/app/outputs/flutter-apk/app-release.apk`. Pasa al móvil y lo abres.

Si conectas el móvil por USB con depuración activada, puedes hacer:
```bash
flutter install --release
```

---

## Activar la captura automática del Sabadell

Una vez instalada la app en el móvil:

**1.** Abre la app → pestaña **Ajustes** (abajo a la derecha).

**2.** Entra en **Sabadell** (sección "Captura automática").

**3.** Activa el interruptor **"Activar captura automática"**. Android te llevará automáticamente a la pantalla del sistema "Acceso a notificaciones".

**4.** En esa pantalla busca **Gastos** en la lista → actívalo. Android mostrará una advertencia explicando que la app podrá leer notificaciones. Confirma.

**5.** Vuelve a la app (botón atrás). Verás que el estado cambia a "Capturando notificaciones del Sabadell" con un punto verde.

**6.** A partir de ahora, **cada notificación del Sabadell se procesa automáticamente** en segundo plano:
- Se intenta parsear (detectar importe, comercio, fecha)
- Se aplica una regla de auto-categorización si coincide
- Se crea el movimiento en la app
- Quedará reflejado en la lista de movimientos y en el balance

Puedes probar el parser manualmente en esa misma pantalla pegando el texto de una notificación.

---

## Apartados importantes

### Registro de notificaciones

En **Ajustes → Registro de notificaciones** ves la lista completa de lo que ha llegado y qué ha hecho la app con cada una:
- ✅ **Creado**: se ha registrado como movimiento
- ↩ **Devolución**: se ha asociado a un gasto anterior del mismo comercio
- 🔄 **Recurrente**: coincidía con uno de tus recurrentes, marcado como cobrado del mes
- 📋 **Duplicado**: ya existía, se descarta
- ❓ **No reconocida**: el parser no la entendió (formato nuevo)
- 🔕 **Ignorada**: notificación irrelevante (saldo, KYC, etc.)

Si ves muchas "No reconocidas" después de usar la app un tiempo, me las pasas y ajusto el parser.

### Reglas de auto-categorización

En **Ajustes → Reglas de auto-categorización** gestionas cómo se categorizan los comercios.

La app viene precargada con estas reglas basadas en tu historial real de gastos:

| Patrón | Categoría |
|---|---|
| STEAM, SUPERCELL, GOOGLE PLAY | Ocio digital |
| SPOTIFY, YOUTUBE, AMAZON PRIME, CLAUDE, ANTHROPIC, NETFLIX | Suscripciones |
| MERCADONA, CARREFOUR, LIDL, DIA, ALCAMPO, EROSKI | Alimentación |
| TELPARK, REPSOL, CEPSA, E.S., RENFE | Transporte |
| LEROY MERLIN, IKEA, MEDIA MARKT | Hogar |
| AMAZON | Compras online |
| MAYORAL, ZARA | Ropa |
| AYTO, IBERDROLA, ENDESA, MOVISTAR, VODAFONE, ORANGE | Facturas |

Cada vez que corrijas manualmente la categoría de un movimiento capturado del Sabadell, **la app aprende** y añade/actualiza la regla.

### Insights

Cuando hay datos suficientes (a partir del día 5-7 del mes), en el inicio verás automáticamente hasta 3 tarjetas con observaciones útiles como:
- "Al ritmo actual acabarás el mes en X €, Y € por encima de tu presupuesto"
- "Llevas un X% más que el mes pasado, principalmente en [categoría]"
- "Llevas 23 € en cafeterías este mes (12 compras de ~2 €)"
- "Spotify te cobra 11,99 € al mes, ¿registrarlo como recurrente?"

---

## Recomendaciones para sacarle partido

1. **Los primeros 1-2 meses son de aprendizaje** — la app necesita datos para que los insights te digan algo útil. Tira manual o activa la captura desde el principio.

2. **Revisa el Registro de notificaciones** cada pocos días al principio para comprobar que el parser está captando lo que debe. Si ves algo mal interpretado, me lo dices.

3. **Fija tu presupuesto global** del mes cuanto antes. Es lo que dispara la proyección y las alertas.

4. **Corrige las categorías** cuando la app acierte poco. Cada corrección genera una regla permanente.

5. **Si detectas suscripciones fantasma**, decide si darlas de alta como recurrentes o cancelarlas directamente desde donde las contrataste.

---

## Limitaciones conocidas

- **Solo Android**. iOS no permite leer notificaciones de otras apps, es una restricción de Apple.
- **Si el Sabadell cambia el formato** de sus notificaciones, el parser puede fallar en casos nuevos. Solución: me pasas capturas y actualizo las regex.
- **Las compras con Bizum llegan truncadas** en la notificación principal (`...en TI...`). La app espera 30 segundos a la notificación "No dejes tu compra a medias" que contiene el nombre completo del comercio (TIENDATEC) y la usa para completar. Si esa segunda no llega, se crea el movimiento con el nombre incompleto.
- **Los pagos que no generan notificación push** (algunos recibos domiciliados nocturnos) no se capturan. Para esos usa los recurrentes o el alta manual.
- **No hay exportación ni backup todavía**. Si formateas el móvil o desinstalas la app, pierdes los datos. Se puede añadir en una futura versión.

---

## Si algo falla

- Al compilar, `flutter doctor` te dice qué falta.
- Si el parser no reconoce una notificación, revisa el Registro y pásame el texto original.
- Si al activar el interruptor de captura no pasa nada, abre Ajustes de Android → Notificaciones → Acceso especial → Notificaciones → busca "Gastos" y actívalo manualmente.
- Si el workflow de GitHub falla, mira los logs en Actions. Suele ser por versión de Flutter; ajusta el número en `.github/workflows/build.yml`.

---

## Tecnologías

- **Flutter 3.24** — framework de UI multiplataforma
- **Dart 3.3+** — lenguaje
- **sqflite** — SQLite local
- **fl_chart** — gráficos
- **notification_listener_service** — lectura de notificaciones Android
- **shared_preferences** — persistencia de preferencias
- **intl** — formateo de fechas/números en español

---

Hecho para uso personal. Sin trackers, sin nube, sin ads, sin cuentas. Solo tú y tus datos.
