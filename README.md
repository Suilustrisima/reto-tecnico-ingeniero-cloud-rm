RICHARD MIRANDA

Estructura de la solución:

deuna-cloud-case/
├── README.md
├── docs/
│   ├── 01-monitoreo-ecs.md
│   ├── 02-costeo-transacciones.md
│   ├── 03-terraform.md
│   └── 04-incidente-produccion.md
├── terraform/
│   ├── modules/
│   │   └── datos-seguros/
│   │       └── main.tf
│   └── environments/
│       └── prod/
│           ├── main.tf
│           ├── prod.tfvars.example
│           └── backend.hcl.example
└── .gitignore

##Supuestos
La herramienta externa de observabilidad es Dynatrace.

La región de referencia es us-east-1.

Para un despliegue real se utilizaría una VPC existente con subredes privadas.

Para un despliegue real se requieren roles IAM autorizados.

Los valores de ejemplo no corresponden a una cuenta real.

Los umbrales y períodos de retención deben ajustarse a las políticas reales del negocio.


## Lectura de la solución

- [Tarea 1: monitoreo ECS](docs/01-monitoreo-ecs.md)
- [Tarea 2: costeo de transacciones](docs/02-costeo-transacciones.md)
- [Tarea 3: Terraform](docs/03-terraform.md)
- [Tarea 4: incidente en producción](docs/04-incidente-produccion.md)

Los diagramas incluidos en la documentación usan Mermaid y pueden
visualizarse directamente en GitHub.

## Alcance de implementación

La tarea 3 contiene código Terraform para KMS, S3, Aurora PostgreSQL y
Secrets Manager.

Las tareas 1 y 2 son propuestas de arquitectura y operación. Los componentes
de monitoreo y costeo descritos en ellas no se implementan en este repositorio.

## Consideraciones:

El código es una propuesta para revisión técnica. No ha sido desplegado ni
probado contra una cuenta AWS debido a la premura y no se necesita desplegar infraestructura real para revisar este caso.