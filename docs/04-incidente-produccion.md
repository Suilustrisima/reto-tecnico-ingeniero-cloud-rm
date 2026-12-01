Tarea 4: incidente de producción

Escenario
A las 2:47 AM payments-processor alcanza 10/10 tareas ECS y p99 supera cuatro segundos. 
La zona horaria no se indica; registrarla en el incidente. Prioridad: reducir impacto, preservar integridad, mitigar y comunicar.

Primeros minutos
Confirmar alerta, abrir incidente, medir pagos afectados y errores, designar responsables técnico y de comunicación, revisar despliegues, identificar operaciones inciertas y mantener línea de tiempo. 
Escalar como crítico según procedimiento ante fallos o riesgo de duplicidad.

Diagnóstico
ECS: CPU, memoria, tráfico, colas y desired/running. 
Infraestructura: tareas pendientes, eventos, cuotas e IP. 
Aurora: conexiones, carga, esperas, bloqueos y consultas lentas. 
Proveedor: latencia, errores, timeouts y reintentos. 
Despliegue: correlación temporal y cambios. 
Usar trazas Dynatrace y actividades de escalamiento. 
No asumir que más tareas resolverán el problema.

Mitigación
Si falta capacidad: verificar margen de Aurora y dependencias, cuotas e IP; aumentar máximo gradualmente mediante emergencia; observar salud y revertir si empeora; reconciliar con Terraform. 
Si Aurora está saturada: revisar conexiones, pools, bloqueos y consultas; limitar concurrencia y priorizar flujos críticos. 
Si falla un proveedor: límites, timeouts y circuit breakers existentes, backoff con jitter, evitar reintentos masivos; encolar solo si el flujo lo soporta; no confirmar pagos inciertos. 
Si un despliegue es la causa probable: considerar rollback progresivo tras revisar compatibilidad de migraciones y mensajes.

Protección de pagos
Mantener idempotencia, no reintentar masivamente sin comprobar estado, identificar pagos inciertos, reconciliar con los sistemas correspondientes y registrar las acciones.

Comunicación
Técnicos: servicio 10/10 y latencia elevada; revisamos trazas, ECS y dependencias; causa no confirmada; actualización en 10 minutos.
Producto: degradación de pagos; se mide alcance y se revisan operaciones inciertas; actualización en 15 minutos.
Dirección: incidente que afecta tiempo de respuesta; equipo mitiga y cuantifica impacto.
No afirmar ausencia de pérdida ni resolución sin validar datos.

Cierre y postmortem (postura reactiva)
Cerrar tras una ventana sostenida con latencia y errores en objetivo, tareas y dependencias saludables, colas estables y pagos inciertos conciliados o bajo seguimiento. 
Documentar cambios en IaC y comunicar recuperación. 
Postmortem: impacto, línea de tiempo, causa y factores, hechos y dudas, qué funcionó, estado de pagos, acciones con responsable y fecha, y pruebas de eficacia.
