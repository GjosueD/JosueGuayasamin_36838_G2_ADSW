# Plan de implementación del Sprint 1 · SGA IronBody

**Período del tablero:** 4–25 de diciembre de 2026. **Plan de trabajo propuesto al 9 de diciembre.** Los hitos corresponden a las fechas de la matriz de historias. El avance descrito corresponde al código del Sprint 0.

**Objetivo de la demo.** Un socio activa su cuenta con una membresía vigente y decide sus permisos. Recepción supervisa el aforo. Gerencia consulta tres reportes, ajusta los parámetros operativos desde el panel y comprueba el efecto de un cambio tanto en la app como en la auditoría.

## Alcance y responsables

| Jira e historia | Hito de la matriz | Tareas y asignación del backlog |
| --- | --- | --- |
| SCRUM-8 · REQ004 / HU4 · Reportes históricos | 11 dic · Alta | Enrique Ortega diseña el módulo y sus filtros (004-1). Josué Guayasamin implementa los cálculos (004-2). Josué Chango conecta el histórico y guarda los reportes para reconsulta (004-3). |
| SCRUM-12 · REQ008 / HU8 · Accesos y permisos | 18 dic · Alta | Josué Guayasamin diseña registro y acceso (008-1). Enrique Ortega implementa roles y permisos nativos (008-2). Josué Chango conecta activación y membresía (008-3). |
| SCRUM-10 · REQ006 / HU6 · Configuración | 25 dic · Media | Enrique Ortega diseña el formulario (006-1). Josué Guayasamin implementa validación y guardado (006-2). Josué Chango conecta los consumidores de los parámetros (006-3). |

## Secuencia de entregas

| Fechas propuestas | Trabajo | Evidencia para el hito |
| --- | --- | --- |
| 9 dic | Acordar el registro por visita, la consulta de membresía y las lecturas por rol. Preparar datos reproducibles en Auth y Firestore Emulator. Iniciar en paralelo los cálculos y la vista de reportes. | El mismo socio tiene dos visitas distinguibles. Gerencia puede consultar la fuente de prueba y Recepción conserva el tablero operativo. |
| 10–11 dic | Entregar los tres reportes, exportaciones e historial de consultas. Usar desde este hito la restricción de Gerencia y un adaptador de membresías de solo lectura. | Tres gráficos, seis exportaciones y medición anual. Si solo se llega a mostrar datos precargados, registrar qué integración queda pendiente antes de cerrar HU4. |
| 12–18 dic | Completar activación móvil, permisos nativos, incompatibilidad y navegación por rol. Aplicar la misma política en las reglas de Firestore. | Registro aceptado y rechazado, denegación y revocación de permisos en Android, acceso denegado al reporte desde Recepción. |
| 19–22 dic | Implementar formulario gerencial, auditoría y aplicación de parámetros. Integrar las franjas con reportes y el rango de inferencia con el historial de permanencias. | Cambio válido visible en el siguiente ciclo. Cambio inválido conserva la versión previa. |
| 23–25 dic | Probar límites, recalibración, repetición tras reconexión y regresión del Sprint 0. Repetir los reportes con visitas generadas desde la app y cambios reales del panel. | Guion de exposición ejecutado, resultados asociados a los tres tickets y diferencias entre emulador, plataforma nativa y proveedor real identificadas. |

## SCRUM-8 · REQ004 · Reportes históricos

**Punto de partida.** El repositorio conserva presencias y eventos sincronizados después de una desconexión. El documento operativo de sesión se reutiliza por socio y el historial por franja guarda el último conteo. Para calcular tiempos por persona hace falta identificar cada visita y el momento exacto en que empezó a contar en musculación.

1. Extender `RepositorioSGA` con un histórico por visita. Vincular la entrada, el inicio de estado «Contabilizada», el cierre y su motivo mediante un identificador estable. Cubrir cierres desde móvil y panel. En cada transición persistir juntos el cambio operativo y el histórico, y deduplicar los reintentos. Conservar hora original y hora de sincronización para los eventos diferidos. Para visitas anteriores reconstruir solo los intervalos demostrables y señalar cobertura histórica insuficiente.
2. Implementar `PanelReportesGerenciales` y `ControlReporteriaGerencial` siguiendo el caso base 4 de la guía UC1. El gerente elige día o rango, genera el gráfico y recupera un reporte guardado con período, responsable y fecha de generación. Mantener el histórico analítico separado de las señales BLE crudas. Aplicar el descarte de datos crudos que exige RNF-SEG-02 dentro de las 24 h posteriores al cumplimiento de su finalidad.
3. Calcular y exportar cada resultado con las columnas de NOTA-6. Usar una misma tabla de resultados para gráfico, CSV y XLSX. En XLSX, duraciones y porcentajes serán numéricos.

| Reporte | Regla y prueba de aceptación |
| --- | --- |
| RF-6.1 · Permanencia | Por socio y día, calcular desde el paso a «Contabilizada» hasta la salida explícita. Dos visitas de 30 y 60 min deben dar 0,75 h y 2 sesiones. Una visita solo de clase queda fuera. Para un socio con cierres únicamente inferidos, mostrar «Sin dato confiable de permanencia». |
| RF-6.2 · Asistencia en horas pico y membresía | Cruzar entradas con horarios pico y estado/vencimiento de membresía en solo lectura. Incluir desertores o próximos a vencer (30 días por defecto, configurable). Un socio elegible con 3 de 4 entradas en hora pico debe figurar con 75 %. Solo Gerencia puede consultar, exportar o recuperar este reporte. |
| RF-6.3 · Auditoría técnica | Agrupar por día y franja las sincronizaciones diferidas, descartes del buffer y cambios administrativos auditables. Mostrar hora del evento y de sincronización en el detalle. Reintentar un envío debe dejar una sola evidencia y conservar el aforo vigente. El SRS contempla acceso del gerente o del responsable técnico autorizado a esta auditoría. |

**Cierre.** Verificar rango invertido, período vacío, reapertura del reporte guardado y concordancia de filas y totales entre gráfico y archivos. Medir cada exportación de un año con volumen documentado y exigir ≤ 60 s. Dejar la carga anual reproducible en el emulador.

## SCRUM-12 · REQ008 · Acceso y permisos

**Punto de partida.** El panel autentica con correo y contraseña, consulta el rol y admite Recepción o Gerencia. El móvil permite seleccionar clientes de demostración y ya gestiona consentimiento. El contrato `FuenteMembresias` solo consulta reservas. La activación por membresía y la solicitud de permisos del teléfono quedan por desarrollar.

1. **RF-9.2 · Registro.** Incorporar pantalla de registro y control de cuenta según el caso base 2 de UC1. Ampliar el Adapter de membresías con estado, vencimiento y fecha de actualización. Usar un origen simulado de solo lectura compartido por móvil y reportes, con datos de antigüedad ≤ 24 h. Vincular el socio a la identidad autenticada mediante datos confiables. Comprobar correo válido y único. Una activación repetida debe recuperar la misma cuenta. Membresía vencida o suspendida impide activar. Si la consulta está caducada y no puede refrescarse, dejar el alta pendiente y permitir reintento.
2. **RF-9.1 · Permisos.** Con cuenta activa, explicar primero el uso exclusivo de proximidad. Solicitar Bluetooth y la ubicación que corresponda al SO según el SRS. Mantener el consentimiento de `ControlConsentimientoLOPDP` y la autorización del dispositivo como decisiones independientes. Al denegar o revocar un permiso, detener la captura, retirar del conteo al socio si tenía sesión y conservar la consulta del semáforo. Informar incompatibilidad si el dispositivo carece de BLE o del SO mínimo. Probar la solicitud en Android y registrar la cobertura de iOS por separado.
3. **RF-9.3 · Personal.** Reutilizar el login y las cuentas preasignadas. Recepción accede al aforo operativo. Gerencia accede además a reportes y parámetros. Validar rol y cuenta activa al ingresar y cerrar los observadores al salir o cambiar de usuario. Probar vistas, lecturas directas, escrituras y descargas. Separar la tabla operativa de Recepción de las colecciones restringidas de eventos crudos y membresías.

**Cierre.** Demostrar un alta vigente, un rechazo verificable, denegación de permiso con aforo visible y posterior concesión. Una cuenta sin rol vigente o con credenciales inválidas queda fuera del panel. Probar también que el cliente no puede autoasignarse rol ni estado de membresía. Flutter Web permite ensayar la secuencia visual. La evidencia de permiso del SO requiere una ejecución nativa.

## SCRUM-10 · REQ006 · Parámetros operativos

**Punto de partida.** Ya existen `configuracion/general`, el cálculo de aforo y reglas que reservan la escritura a Gerencia. Ampliar el esquema, sus validaciones y los consumidores en Flutter y JavaScript con valores por defecto para documentos del Sprint 0.

| Grupo de parámetros | Comportamiento que se probará |
| --- | --- |
| Semáforo y alta afluencia | Editar rangos porcentuales ordenados, mantener los tres colores de BR-10 y separar el umbral de alta afluencia (80 % inicial) del límite físico (180 personas iniciales, RF-7.2). Probar el rechazo de 180 en el campo porcentual. |
| Horarios y avisos | Editar franjas pico, contenido y frecuencia según el backlog. Inicializar la política ordinaria con 2 avisos al día y 2 h de separación. Verificar por simulación qué aviso y texto producirían las reglas, incluidas las excepciones de saturación y descongestión. La entrega de push al dispositivo corresponde a REQ003. |
| Gracia posclase | Aceptar 5 y 60 min, rechazar 4 y 61. Conservar 30 min por defecto y verificar la transición de una sesión de clase a musculación conforme al nuevo parámetro. |
| Salida inferida | Implementar la recalibración semanal y la anticipada sobre visitas elegibles de RF-1.4 (4 semanas por defecto, mínimo 30 sesiones). Dentro del rango ordinario de 3–4 h, usar un cálculo reproducible, por ejemplo P95. Con muestra insuficiente aplicar 4 h según el SRS. La demo del Sprint 0 parte de 3 h, por lo que este caso requiere una prueba expresa. Para ampliar el rango exigir motivo y confirmación, y respetar siempre 2–6 h. La recalibración y la reconciliación de sesiones son operaciones diferentes. |

**Integración.** Guardar el cambio y su auditoría en una sola operación con actor, fecha, valor anterior/nuevo y justificación cuando proceda. Proteger el guardado frente a dos ediciones concurrentes. Propagar la configuración con `ChangeNotifier` y `onSnapshot` y verificar el efecto en el siguiente ciclo. En el entorno local, ejecutar el servicio de recalibración con una tarea semanal del equipo y un disparo anticipado desde Gerencia. Registrar la última ejecución para recuperar una semana pendiente al reiniciar y evitar duplicados.

**Cierre.** Con 120/180 personas, cambiar el inicio de «Moderado» del 60 % al 70 %. En el siguiente ciclo, app y panel deben pasar de Moderado a Libre y seguir mostrando 120/180. Consultar el cambio desde RF-6.3. Repetir como Recepción y verificar que Firestore rechaza la escritura.

## Entorno y evidencia final

- Usar los dos proyectos existentes, `sga_movil/` y `web_panel/`, con Auth y Firestore Emulator. Las membresías y señales BLE siguen detrás de Adapter. Observer distribuye estado y parámetros a las vistas. Este plan se puede demostrar sin contratar servicios ni disponer de beacons físicos.
- Preparar datos con dos visitas del mismo socio, transición de clase a musculación, clase exclusiva, salida inferida, socio desertor, membresía próxima a vencer y sincronización repetida. Incluir suficientes visitas para probar la calibración tanto con 29 como con 30 sesiones válidas.
- Adjuntar a cada ticket la evidencia de sus criterios. Conservar los CSV/XLSX, la medición anual, la prueba nativa de permisos y el registro antes/después de un cambio. Repetir los casos del Sprint 0 de consentimiento, RSSI de −66/−65 dBm, clase, reconexión y actualización del aforo ≤ 5 s.
- La prueba en emuladores demuestra el flujo integrado local. Registrar aparte la cobertura obtenida en dispositivos y con el sistema de membresías del gimnasio, para distinguir las integraciones demostradas de las simuladas.

**Referencias del proyecto.** Backlog V1.0, hoja «Sprint0, Sprint 1 y Sprint 2», filas 22–40. Matriz de historias V2.0, HU4, HU8 y HU6. SRS, RF-6.1 a RF-6.3, RF-8.2, RF-9.1 a RF-9.3, RF-1.4 y NOTA-6. Guía UC1, casos base 2 y 4. Guía UC2, clases de análisis y repositorio. Documento de patrones Observer y Adapter. Para reproducir el entorno inicial, consultar [la demostración del Sprint 0](demo-sprint-0.md).
