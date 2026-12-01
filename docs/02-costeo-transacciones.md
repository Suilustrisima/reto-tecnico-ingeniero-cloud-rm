Tarea 2: costeo por tipo de transacción

Objetivo
Estimar costo de transacciones monetarias y no monetarias con recursos compartidos. Es una asignación aproximada, no una factura exacta por operación. Combinar AWS Data Exports y CUR 2.0, consumo técnico, contexto de negocio y reglas de distribución.

Contexto y propagación
Ejemplo: {"transaction_id":"identificador-opaco", "transaction_type":"monetaria", "transaction_subtype":"pago", "trace_id":"identificador-traza", "environment":"prod", "schema_version":1}.

El backend determina el tipo desde la operación autorizada. Propagar mediante encabezados internos y atributos SQS. Los reintentos conservan el vínculo con la operación original. Distinguir transacción de negocio e intentos; registrar completada, fallida, rechazada o pendiente. No usar datos personales ni identificadores individuales como dimensiones de métricas. La relación con S3 puede mantenerse mediante metadatos o registro asociado; un tag no asigna costos automáticamente.

Atribución
API Gateway: solicitudes por operación y método. Lambda: invocaciones y duración facturable, incluidos reintentos. ECS: costo de tareas por ventana distribuido según consumo atribuible. SQS: operaciones por tipo y reintentos. S3: solicitudes y, cuando sea posible, bytes y tiempo de almacenamiento. Aurora: carga de consultas o proxy. Red: bytes medidos o estimados. Para ECS evaluar datos de asignación desagregados; pasar de tarea compartida a transacción exige instrumentación adicional.

Fórmula
Costo asignado = costo del recurso en la ventana × consumo atribuido a la transacción / consumo total atribuido en la ventana. Si faltan datos, conservar costo no atribuido o aplicar una regla acordada y marcada como estimación.

Ejemplo
Un componente cuesta USD 100: flujo monetario usa 70 % y no monetario 30 %. Se asignan USD 70 y USD 30. Con 10.000 transacciones monetarias y 30.000 no monetarias, el costo medio del componente es USD 0,007 y USD 0,001 respectivamente. Cifras ilustrativas.

Aurora
Relacionar grupos de consultas con flujos, medir número y tiempo acumulado, incorporar carga y esperas, repartir cómputo por ventanas y separar almacenamiento, backups y capacidad ociosa. Mostrar parte medida y estimada. Tiempo de consulta no equivale necesariamente a CPU.

Pipeline (adjunto)
```mermaid
flowchart LR
 A[Aplicaciones] --> B[CloudWatch Logs / Firehose]
 B --> C[S3: datos operativos]
 D[Data Exports / CUR 2.0] --> E[S3: facturación]
 C --> F[Glue: catálogo y transformación]
 E --> F
 F --> G[Athena: cálculo y conciliación]
 G --> H[Resultados por flujo y período]
 H --> I[Dashboard de producto y finanzas]
 G --> J[Alertas de calidad]
```
Ingesta continua, cálculo preliminar diario, recálculo idempotente cuando cambien los costos y conciliación mensual. Separar datos crudos, depurados y agregados; cifrar y restringir acceso; evitar duplicados con identificadores y versión; alertar por datos ausentes o baja cobertura; acordar descuentos y reservas.

Conciliación y presentación
Costo elegible = costo atribuido + compartido no distribuido + no atribuido ± ajustes. Evitar doble contabilización. Mostrar costo por categoría/subtipo, por transacción completada, fallos/reintentos, fijos/variables/no atribuidos, cobertura, tendencia y variación. Incluir moneda, período, fecha, denominador y estado preliminar o conciliado.