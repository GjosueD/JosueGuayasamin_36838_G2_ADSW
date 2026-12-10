# SGA IronBody · Sprint 0

La app Flutter y el panel Bootstrap 5 comparten Auth y Firestore en la demo local. El Sprint 0 incluye consentimiento, simulación de presencia y consulta de aforo. La interfaz usa la paleta y la composición de los [mockups del Sprint 0](https://www.figma.com/design/i7yl3ajNslvuKrWu8VPKdL/Gesti%C3%B3n-de-Aforo-Mokups-sprint-0?node-id=2003-3).

Consulta el [arranque local y el guion de exposición](docs/demo-sprint-0.md) para ejecutar ambos clientes con cuentas de prueba.

## Árbol de la aplicación

```text
SGA-Iron Body/
├── firebase.json
├── firestore.rules
├── docs/firestore.json
├── docs/firestore.schema.json
├── docs/demo-sprint-0.md
├── test/firestore_reglas.mjs
├── test/preparar_demo.mjs
├── sga_movil/
│   ├── android/, ios/, linux/, macos/, web/, windows/  (plataformas de Flutter)
│   ├── pubspec.yaml, pubspec.lock, test/
│   └── lib/
│       ├── main.dart
│       ├── firebase_sga.dart
│       ├── servicios_sga.dart
│       ├── views/           PantallaConsentimientoApp, PantallaAforoApp, modal BLE (fase 3)
│       ├── viewmodels/      observadores ChangeNotifier para Provider (fase 3)
│       ├── services/        ControlConsentimientoLOPDP, ControlPresenciaBLE, ControlCalculoAforo
│       ├── adapters/        contratos de beacon/membresía y adaptadores simulado y Radar.io
│       ├── repositories/    RepositorioSGA, BufferOffline
│       └── models/          Consentimiento, Presencia, Sesion, Configuracion, Aforo
└── web_panel/
    ├── index.html, main.js, package.json
    ├── config/firebase-config.example.js
    ├── views/              PanelAforoAdmin con Bootstrap 5 (fase 4)
    ├── controllers/        suscripciones onSnapshot y acciones de recepción
    ├── services/           reconciliación y cálculo
    ├── repositories/       acceso modular a Firestore
    └── models/             entidades del panel
```

## Conectar a Firebase Spark

1. En Firebase Console, crear o elegir un proyecto Spark. Crear Cloud Firestore Standard en modo producción y habilitar Authentication → correo/contraseña. Registrar en Authentication una cuenta de prueba por socio y cuentas independientes para recepción y gerencia. Cada cliente utiliza su UID de Auth como clienteId. El selector de demo cambiará de cuenta, conservando la cola local individual.
2. Desde esta raíz, instalar Firebase CLI si hace falta (`npm install -g firebase-tools`), ejecutar `firebase login` y `firebase deploy --only firestore:rules --project TU_PROJECT_ID`. Para ensayar localmente usar `firebase emulators:start --only "auth,firestore" --project demo-ironbody`. La consola del emulador abre en localhost:4000. No se requieren Cloud Functions.
3. Inicializar **solo** los documentos `configuracion/general` y `aforo_actual/area_musculacion` desde la consola elegida con los valores de [firestore.json](docs/firestore.json). Usar enteros para cantidades, minutos y umbrales, y valores nulos reales donde se indican. Crear `roles/UID_DEL_PERSONAL` con `rol` igual a `recepcionista` o `gerente`. Los socios carecen de documento de rol. La consola o un administrador de confianza aprovisiona los roles. Las restantes rutas del JSON ejemplifican documentos de ejecución.
4. Registrar la app Flutter de la plataforma elegida y copiar sus valores de configuración. Ejecutar `flutter run --dart-define=SGA_LOCAL=false --dart-define=SGA_PROJECT_ID=TU_ID --dart-define=SGA_API_KEY=TU_CLAVE --dart-define=SGA_APP_ID=TU_APP_ID --dart-define=SGA_SENDER_ID=TU_SENDER --dart-define=SGA_AUTH_DOMAIN=TU_ID.firebaseapp.com`. Para un socio de prueba con reserva, añadir `--dart-define=SGA_UID_CLASE=UID_DEL_SOCIO`. [Configuración oficial FlutterFire](https://firebase.google.com/docs/flutter/setup)
5. En el mismo proyecto registrar una **app web** para el panel. Copiar `web_panel/config/firebase-config.example.js` a `web_panel/config/firebase-config.js` y pegar el objeto de la consola. En PowerShell, establecer `$env:VITE_SGA_LOCAL = "false"` en la consola de desarrollo y ejecutar `npm.cmd run dev` o `npm.cmd run build` dentro de `web_panel/`. [Configuración oficial del SDK web](https://firebase.google.com/docs/web/setup)

## Contrato de datos

El [esquema JSON](docs/firestore.schema.json) define las rutas, los campos obligatorios, los tipos y los estados admitidos. El [ejemplo por ruta](docs/firestore.json) muestra la representación de cada documento. `$timestamp` representa un Timestamp nativo asignado por el servidor. Los campos terminados en `Ms` contienen milisegundos UTC de época o null. La clave de franja es la hora civil de Guayaquil (UTC−5). Las mediciones de aforo y franja son agregadas.

| Ruta | Propósito |
| --- | --- |
| configuracion/general | Capacidad, umbrales de visualización y alerta, gracia y duración de inferencia. |
| consentimientos/{uid} | Última decisión explícita y fecha. Ausencia equivale a detección bloqueada. |
| consentimientos/{uid}/periodos/{decisionId} | Intervalo de autorización desde la concesión hasta la siguiente decisión. Permite verificar la hora original en auditoría diferida. |
| presencias/{uid}:{eventoId} | Auditoría inmutable de entrada, salida, transición de clase o inferencia. Identificador estable ante reintento. |
| sesiones/{uid} | Una sesión corriente por socio. Su estado es musculacion, clase o cerrada. Conserva el ID de entrada para relacionar transiciones y proteger la inferencia concurrente. |
| aforo_actual/area_musculacion | Ocupación compartida, franja y hora de confirmación. Cada cambio de conteo acompaña una transición de sesión en la misma transacción. |
| historial_franjas/{fecha_hora} | Último conteo confirmado de cada hora con cambios. Una hora ausente indica ausencia de muestra. |
| roles/{uid} | Rol administrativo. El panel podrá consultar sesiones, decisiones y auditoría. |

Para el indicador de exclusiones, contar sesiones en estado clase y, por separado, decisiones Rechazado/Revocado. Estas últimas miden decisiones registradas. Su ubicación física es desconocida. El cliente puede consultar el aforo agregado aun después de revocar.

## Trazabilidad

Las historias y los criterios de aceptación proceden de `BACKLOG_IronBody_V1.0.xlsx` y de las hojas HU7, HU1 y HU2 de `MTZHU_IronBody_G02_V2.0.xlsx`. El documento `36838_GR2_PatronesDiseñoSeleccionados_Observer_Adapter.pdf` identifica a ControlCalculoAforo como sujeto observado y a los adaptadores como frontera de integración. Para las ventanas de clase se consultó RF-1.7–RF-1.10 de `SRS_GR2_IronBody.pdf` en la carpeta de elicitación.

| Historia | Decisión comprobable |
| --- | --- |
| HU7 / REQ007 · RF-8.1 | El consentimiento habilita la fuente BLE. Revocar bloquea nuevas capturas y cierra la sesión. La autorización de lectura de aforo depende únicamente de la autenticación. |
| HU1 / REQ001 · RF-1.1–1.10, RF-5.1 | Beacon 1 entra y Beacon 2 sale con RSSI ≥ −65 dBm. La reserva se evalúa a la hora de detección. La gracia empieza al terminar la clase. La inferencia parte del último inicio de conteo. |
| HU1 · RNF-FIA-04 | Cola por UID hasta 1.000 eventos y retención de 30 días. La reproducción diferida escribe auditoría cronológica con ID estable. |
| HU2 / REQ002 · RF-2.1, 2.2, 2.3, 2.5, 2.6 | Observer recibe cambios de configuración y aforo. Con 120/180 el resultado redondeado es 67 %, Moderado. El objetivo de ≤5 s se mide de extremo a extremo con los clientes conectados en las fases de interfaz. |

Se usa amarillo para Moderado conforme a la solicitud de Sprint 0. El 80 % queda disponible para alertas del siguiente sprint. Con los valores iniciales, Libre corresponde a menos de 60 %, Moderado desde 60 % hasta antes de 100 %, y Lleno desde 100 %. Los umbrales se evalúan con el porcentaje sin redondear.

## Consumir los servicios de la fase 2

Después de autenticar al socio, crear un `AdaptadorBeaconSimulado` y un `AdaptadorMembresiasSimulado.demo(uidGeneral: ..., uidClase: ..., inicioDemo: ...)`. Conservar el mismo inicio de demo al cambiar de cuenta para que los horarios de reserva sean estables. Pasarlos a `await ServiciosSGA.paraSocioActual(beacons: ..., membresias: ...)`. Al cambiar de socio, llamar a `await servicios.cerrar()` antes de cerrar la sesión de Auth.

* El observador de privacidad lee `consentimiento.actual` y se suscribe a `consentimiento.cambios`. Para decidir llama a `decidir(estado, offline: presencia.offline)`. Rechazar o revocar detiene la fuente en el dispositivo en ese instante. Al volver la conexión se confirma la decisión y se cierra la sesión remota en una transacción.
* El modal podrá llamar a `beacon.emitir(Puerta.entrada, -65)`, `presencia.modoOffline(true/false)` y `presencia.reconciliar(simularPermanencia: true)`. La inferencia de demo adelanta el reloj de evaluación y registra esa marca en `relojDemoMs`. Los temporizadores normales funcionan mientras haya un cliente ejecutándose. Al reabrir la app se procesan los vencimientos pendientes.
* `aforo.observar()` y `aforo.historial()` alimentan los Providers. La ocupación observada procede de transacciones confirmadas. Los eventos diferidos quedan en `presencias` con su hora original y su hora de recepción.

## Verificación reproducible

En `sga_movil/`, ejecutar `flutter analyze` y `flutter test`. Las pruebas de dominio usan Firestore en memoria y un reloj controlado. Para comprobar las reglas con Auth y Firestore reales del emulador, desde la raíz ejecutar `firebase emulators:exec --project demo-ironbody --only "auth,firestore" "node test/firestore_reglas.mjs"`. La prueba del emulador usa una instancia local desechable.
