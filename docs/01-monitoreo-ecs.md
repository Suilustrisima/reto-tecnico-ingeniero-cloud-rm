Tarea 1: monitoreo del límite de escalamiento en ECS
Objetivo y criterio
Detectar, alertar y visualizar cuándo un microservicio ECS alcanza el máximo, con Dynatrace. Distinguir: límite alcanzado cuando desired es igual o superior al máximo; capacidad no disponible cuando running es inferior a desired; y saturación con impacto cuando el límite coincide con degradación de latencia, errores o colas. No todo máximo es un incidente.


Arquitectura (adjunto)
```mermaid
flowchart LR
 A[Application Auto Scaling] -->|Límite máximo| B[EventBridge]
 B --> C[Lambda de enriquecimiento]
 D[Scheduler cada 2 minutos] --> C
 C --> E[ECS: estado de servicios]
 C --> F[Auto Scaling: mínimo y máximo]
 C --> G[CloudWatch: CPU y memoria]
 C --> H[CloudWatch Logs: JSON]
 H --> I[Suscripción de logs]
 I --> J[Data Firehose]
 J --> K[Dynatrace]
 K --> L[Alertas]
 K --> M[Dashboard de guardia]
 J --> N[S3: respaldo de entregas fallidas]
```

Criterio de diseño
Estar en el máximo no siempre implica que exista un incidente. Por ello, se distinguen tres situaciones:

Límite alcanzado: las tareas deseadas son iguales o superiores al máximo.
Capacidad no disponible: hay menos tareas ejecutándose que tareas deseadas.
Saturación con impacto: el servicio está en el máximo y presenta degradación de latencia, errores o acumulación de trabajo.
La alerta a guardia se reserva principalmente para situaciones con impacto.

## Detección por eventos

Se configura una regla de EventBridge para capturar eventos de Application
Auto Scaling que indiquen que un servicio ECS llegó al máximo:

{
  "source": ["aws.application-autoscaling"],
  "detail-type": [
    "Application Auto Scaling Scaling Activity State Change"
  ],
  "detail": {
    "serviceNamespace": ["ecs"],
    "scalableDimension": ["ecs:service:DesiredCount"],
    "scaledToMax": [true]
  }
}

La función de enriguecimiento (lambda) realiza estas acciones:

1. Identifica la cuenta, región, clúster y servicio.
2. Consulta ECS para obtener tareas deseadas, ejecutándose y pendientes.
3. Consulta Application Auto Scaling para obtener el mínimo y máximo vigentes.
4. Obtiene los promedios recientes de CPU y memoria.
5. Publica un evento JSON en un grupo de CloudWatch Logs.
6. Evita incluir secretos o datos de clientes.

Los permisos IAM se limitan a las consultas necesarias y a la escritura en
el grupo de logs correspondiente.

## Reconciliación periódica

La entrega de eventos se complementa con una ejecución programada cada
dos minutos.

El proceso:

- Consulta los objetivos de escalamiento ECS, usando paginación.
- Consulta el estado de los servicios por clúster.
- Obtiene CPU y memoria en lotes.
- Publica una observación por servicio.
- Registra errores parciales y continúa con el resto.
- Informa su última ejecución exitosa y número de servicios procesados.

Para un volumen grande de servicios se puede particionar la ejecución por
cuenta, región o clúster.

El sondeo detecta condiciones persistentes, pero no garantiza observar un
estado que aparezca y desaparezca entre dos ejecuciones.

Si un servicio no tiene un objetivo de autoscaling, se registra
`autoscaling_configured=false`. No se inventa un valor máximo.

## Integración con Dynatrace

Se aprovecha la integración existente que ingiere CloudWatch Logs. Si no
existiera, se propone una suscripción hacia Data Firehose y una entrega
posterior a Dynatrace, con respaldo de errores en S3.

En Dynatrace se procesan los registros estructurados para:

- Identificar servicios en el máximo.
- Correlacionar el estado con latencia y errores.
- Generar alertas.
- Construir un dashboard para el equipo de guardia.

Debe monitorearse también la salud del transporte de logs y del proceso de
reconciliación.

La latencia y los errores se correlacionan en Dynatrace con la telemetría
del servicio; no se asume que estén en el evento original de escalamiento.

## Alertas

| Condición | Severidad | Acción |
|---|---|---|
| En el máximo durante 5 minutos | Aviso | Notificación al equipo responsable. |
| En el máximo y con impacto sostenido | Alta | Notificación a guardia. |
| Tareas ejecutándose por debajo de las deseadas y con impacto | Alta | Investigar capacidad o fallos de arranque. |
| Reconciliador sin datos | Alta para plataforma | Investigar el propio monitoreo. |

Los tiempos son valores iniciales que deben ajustarse según el servicio.

### Ejemplo de alerta
[ALTA] payments-processor: límite de escalamiento con impacto

Entorno: prod
Región: us-east-1
Clúster: payments-prod
Tareas deseadas: 10
Tareas ejecutándose: 10
Máximo configurado: 10
CPU promedio 5 min: 72,4 %
Memoria promedio 5 min: 64,1 %
Latencia p99: 4,2 s
Errores 5xx: 3,1 %
Equipo responsable: payments

Revisar dashboard, trazas, eventos ECS y runbook de saturación.

## Reducción de ruido

- Mantener una alerta activa por cuenta, región, clúster y servicio.
- Aplicar ventanas de evaluación y recuperación.
- Enrutar según equipo responsable y criticidad.
- Agrupar alertas asociadas a una dependencia compartida cuando sea posible.
- Configurar silencios de mantenimiento con vencimiento.
- No silenciar la falta de telemetría.
- Ajustar objetivos de latencia y error para cada servicio.

## Dashboard propuesto

### Estado general

- Servicios en el máximo y duración.
- Servicios con menos tareas ejecutándose que deseadas.
- Servicios con impacto activo.
- Salud del reconciliador y entrega de logs.

### Vista por servicio

- Tareas mínimas, máximas, deseadas, ejecutándose y pendientes.
- CPU y memoria.
- Latencia p50, p95 y p99.
- Errores y tráfico.
- Capacidad disponible: máximo menos tareas deseadas.

### Dependencias

- Carga y conexiones de Aurora.
- Latencia y errores por proveedor externo.
- Profundidad y antigüedad de mensajes en SQS.
- Despliegues y cambios recientes.

El dashboard debe filtrar por entorno, región, clúster, servicio, equipo y
criticidad.