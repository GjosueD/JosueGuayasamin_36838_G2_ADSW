# Demostración del Sprint 0

## Arranque local

Necesitas Firebase CLI, Java 21, Node.js, Flutter y Chrome o un emulador Android. Los datos de la demo viven en Auth y Firestore Emulator del mismo equipo. Flutter Web descarga el SDK de Firebase al cargar la app.

1. En una consola, desde la raíz, ejecutar `firebase.cmd emulators:start --project demo-ironbody --only "auth,firestore"`. Esperar la confirmación de que los emuladores están listos. La consola de datos queda en [localhost:4000](http://localhost:4000).
2. En otra consola, ejecutar desde la raíz `node test/preparar_demo.mjs`. Crea los documentos de configuración y aforo, dos socios y las cuentas de Recepción y Gerencia. Ejecutarlo de nuevo conserva los documentos existentes.
3. En `web_panel/`, ejecutar `npm.cmd ci` y `npm.cmd run dev`. Abrir [el panel](http://127.0.0.1:4173) y pulsar **Demo Recepción** o **Demo Gerencia**.
4. En `sga_movil/`, ejecutar `flutter pub get` y `flutter run -d chrome`. Para Android, con el emulador abierto, usar `flutter run -d ID_DEL_EMULADOR` (ver `flutter devices`). El APK de depuración permite tráfico HTTP al emulador. En macOS o Linux se puede omitir la extensión `.cmd` en Firebase y npm.

Abre la app y el panel uno junto al otro. Si el emulador ya tenía datos de un ensayo anterior, el aforo refleja esas sesiones. Para un ensayo desechable desde cero reinicia los emuladores sin importar datos y vuelve a ejecutar el paso 2.

## Guion para la exposición

| Paso | Acción | Resultado observable |
| --- | --- | --- |
| 1 · REQ007 | Abrir **Modo Demo BLE**, seleccionar **Ana · Musculación** y pulsar **Rechazar**. | Los Beacons quedan deshabilitados. El panel registra una decisión de rechazo y el aforo sigue visible en la app. |
| 2 · REQ001 | Pulsar **Otorgar**. Llevar el RSSI a −66 dBm y pulsar **Beacon 1 · Entrada**. Repetir a −65 dBm. | La primera señal se descarta. La segunda abre una sesión general y suma una persona en las dos interfaces. Una entrada repetida conserva el conteo. |
| 3 · REQ002 | Comparar el gauge, la cifra del panel y su tabla. Pulsar **Beacon 2 · Salida**. | El panel recibe el nuevo conteo vía Observer y retira la sesión. La franja de la hora refleja el último conteo confirmado. Medir desde el clic hasta el cambio visible y comparar con el objetivo de 5 s. |
| 4 · REQ001 | Seleccionar **Luis · Clase particular**, otorgar consentimiento y disparar entrada a −65 dBm. Salir con Beacon 2. | La sesión incrementa **En clase o gracia** y sale de ese indicador al usar Beacon 2. El contador de musculación conserva su valor. La reserva demo comienza 10 minutos antes de abrir la app y acaba 50 minutos después. |
| 5 · REQ001 | Volver a Ana. Activar **Modo Offline**, disparar entrada y salida, y desactivar el interruptor. | La app confirma el buffer local. Al volver en línea aparecen ambos eventos como **Auditoría offline**, con su hora original. El aforo vigente conserva su valor. |
| 6 · REQ001 | Registrar una entrada en línea. Pulsar **Simular permanencia > 3 horas** en el móvil, o **Simular > 3 h** en la fila del panel local. | Se escribe una **Salida inferida** y se retira la sesión una vez. **Reconciliar sesiones** procesa vencimientos reales según la configuración. |
| 7 · REQ007 | Registrar otra entrada, pulsar **Revocar** y cerrar el modal. | La autorización se guarda, la sesión termina, el aforo desciende y la pantalla sigue disponible. Durante un corte, el rastreo se detiene localmente y la baja remota se confirma tras reconectar. |

Para demostrar las tres bandas del semáforo con pocas personas, un entorno de prueba con `capacidadMax = 3` muestra 0/3 Libre, 2/3 Moderado y 3/3 Lleno. El contrato inicial utiliza 180. La temporización de la gracia y el caso 120/180 se comprueban también con las pruebas automatizadas.

## Pruebas automatizadas

- Flutter. En `sga_movil/`, `flutter analyze` y `flutter test`.
- Web. En `web_panel/`, `npm.cmd test` y `npm.cmd run build`.
- Reglas. Con los emuladores de demo detenidos, ejecutar desde la raíz `firebase.cmd emulators:exec --project demo-ironbody --only "auth,firestore" "node test/firestore_reglas.mjs"`.

## Ensayo integrado

En el navegador, con ambos clientes sobre el emulador, la entrada a −65 dBm cambió el panel de 0/180 a 1/180 en aproximadamente 0,8 s. La simulación de salida inferida desde el panel volvió a 0/180 en aproximadamente 0,5 s. La entrada y la salida del buffer se registraron en auditoría manteniendo 0/180. La reserva incrementó el indicador de clase y la revocación cerró esa sesión y deshabilitó ambos beacons.
