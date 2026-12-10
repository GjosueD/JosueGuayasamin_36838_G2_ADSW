# Demostración del Sprint 1 · SGA IronBody

## Preparar la demo local

1. Desde la raíz, iniciar `firebase.cmd emulators:start --project demo-ironbody --only "auth,firestore"`.
2. En otra terminal, ejecutar `node test/preparar_demo.mjs --reportes`. Carga las cuentas y 36 visitas ficticias con fechas recientes. Agregar `--anual` para cargar 365 visitas explícitas. El informe anual puede probarse desde el panel o con el script de integración.
3. Desde `web_panel/`, ejecutar `npm.cmd ci` y `npm.cmd run dev`. Abrir [el panel local](http://127.0.0.1:4173). Para ver el aforo desde móvil, ejecutar en `sga_movil/` `flutter run -d chrome`, o utilizar un dispositivo Android de `flutter devices` para probar permisos nativos.
4. Si se conserva una base del Sprint 0, ejecutar una vez `node web_panel/scripts/reconstruir_visitas_local.mjs` antes del mantenimiento. Reconstruye visitas con entrada y cierre demostrables y preserva las proyecciones ya escritas. Cuando falte la evidencia de una visita anterior, utilizar para la demo el histórico ficticio o una visita nueva.

## Guion

| Ticket | Acción | Resultado esperado |
| --- | --- | --- |
| SCRUM-12 · REQ008 | Abrir **Modo Demo BLE** y elegir Eva. Después elegir Ana. | Eva recibe rechazo por membresía suspendida. Ana activa su cuenta y puede consultar el aforo. |
| SCRUM-12 · REQ008 | En Android, leer el texto de proximidad y elegir **Solicitar permisos**. Denegar alguno, volver a la app y repetir concediéndolo. En Chrome, usar el interruptor de permisos simulados. | Con la denegación se mantiene el semáforo y se deshabilitan los beacons. Con ambos requisitos satisfechos, permisos y consentimiento, vuelve a habilitarse la captura. |
| SCRUM-8 · REQ004 | Otorgar consentimiento y registrar una entrada y una salida de Ana. Registrar otra visita con salida inferida. En Gerencia, generar **Permanencia** con el rango de hoy. | Se calcula la duración de la visita con salida explícita. Cambiar al rango de los últimos 15 días para ver el histórico de prueba. |
| SCRUM-8 · REQ004 | Generar **Asistencia en horas pico y membresía** con los últimos 15 días. Luego disparar un par de eventos en **Modo Offline**, reconectar y generar **Auditoría técnica** de hoy. | El reporte de asistencia incluye a Luis si tiene entradas y su vencimiento está dentro de la ventana configurada. La auditoría muestra los eventos diferidos y sus dos marcas de tiempo. Descargar CSV y XLSX y reabrir con **Reportes guardados**. |
| SCRUM-10 · REQ006 | Desde Gerencia, cambiar la gracia a 5 min y el inicio de Moderado a 70 %. Guardar. Intentar después guardar una gracia de 61 min. | El primer cambio se aplica en vivo y aparece en auditoría. El formulario rechaza el segundo. |
| SCRUM-10 · REQ006 | Cambiar el máximo del rango de inferencia a 5 h, completar motivo y confirmación y pulsar **Recalibrar ahora**. Probar **Simular aviso de alta afluencia**. | La auditoría refleja el cambio de rango y la recalibración. Se muestra el texto configurado del aviso. |
| SCRUM-12 · REQ008 | Cerrar sesión en Gerencia, entrar con **Demo Recepción** y consultar el tablero. | Recepción conserva el aforo y las sesiones en vivo. El panel reserva reportes y configuración a Gerencia. |

Para probar **Crear cuenta de socio**, usa `alta@ironbody.test` y una contraseña de seis caracteres o más. Abre el enlace de verificación que Auth Emulator imprime en su terminal y luego entra en la app. Las cuentas del selector se activan contra el padrón simulado con su identidad ya vinculada.

## Mantenimiento y comprobación automatizada

- Con los emuladores en ejecución, `node web_panel/scripts/mantenimiento_local.mjs --watch` ejecuta el mantenimiento local cada 15 min. Retira el contenido crudo de las señales al acercarse al límite de 24 h y recalibra si venció el ciclo de siete días. Ejecutarlo sin `--watch` realiza un ciclo. El proceso usa solo el proyecto fijo `demo-ironbody`, y requiere emuladores accesibles en 127.0.0.1.
- Con la demo detenida, ejecutar `firebase.cmd emulators:exec --project demo-ironbody --only "auth,firestore" "test\verificar_sprint_1.cmd"`. Comprueba activación, RBAC, configuración, generación, reapertura y exportación anual de los tres reportes.
- Ejecutar `flutter test --no-pub` y `flutter analyze --no-pub` desde `sga_movil/`, y `npm.cmd test` y `npm.cmd run build` desde `web_panel/`.

El entorno utiliza un padrón simulado de solo lectura, Firebase local y beacons simulados. La comprobación de permisos del teléfono requiere una ejecución nativa. El envío de push corresponde a REQ003.

## Evidencia verificada

- En Android Emulator, la app activó a Ana, mostró los diálogos nativos de ubicación aproximada y dispositivos cercanos, conservó el semáforo al denegar ambos y mostró «Permisos concedidos» después de autorizarlos. La compilación del APK de depuración terminó correctamente. La ejecución iOS queda por comprobar.
- Pasaron 12 pruebas de Flutter, 6 del panel y las reglas en Firebase Emulator. El ensayo de un año con 365 visitas explícitas y una inferida generó las seis exportaciones. El XLSX más lento tardó 195 ms en ese entorno y volumen de prueba.
