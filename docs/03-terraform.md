Tarea 3: infraestructura como código Terraform

Objetivo y organización
KMS simétrica, S3 cifrado y privado, Aurora PostgreSQL en subredes privadas y secreto administrado para pgadmin. El módulo terraform/modules/datos-seguros concentra recursos; terraform/environments/prod configura proveedor, variables y backend. Separar módulos si cambian consumidores o ciclos de vida.

KMS
Rotación automática, política con roles identificados y protección contra eliminación accidental. El rol de despliegue tiene administración amplia; en producción separar administración y despliegue y definir recuperación supervisada.

S3
SSE-KMS predeterminado, versionado, bloqueo público, denegación de transporte inseguro, ciclo de vida para versiones anteriores y ACL deshabilitadas. Acordar retención y borrado con cumplimiento.

Aurora y secreto
Dos instancias en zonas distintas, cifrado KMS, PostgreSQL desde security group autorizado, sin acceso público, backups, Enhanced Monitoring y Database Insights, TLS mediante parámetro. Probar failover. Aurora administra la contraseña maestra pgadmin en Secrets Manager, sin definirla en Terraform. Aplicaciones deben usar usuarios separados con permisos mínimos.

Estado remoto
Preparar por separado bucket S3 privado, versionado y cifrado; acceso restringido y auditoría; ruta distinta por entorno; bloqueo con archivo S3. El bucket de estado no debe depender del mismo estado que administra.

Validación
Desde terraform/environments/prod:
terraform init -backend=false
terraform fmt -recursive
terraform validate

Para un plan real configurar backend, variables y credenciales temporales:
terraform init -reconfigure -backend-config=backend.hcl
terraform plan -var-file=prod.tfvars -out=infra.tfplan

Revisar antes de apply. Usar TFLint, Checkov o Trivy y escaneo de secretos. Verificar rutas, acceso S3 y secreto, TLS, rotación y restauración.
Limitaciones

CI/CD propuesto
En pull request: formato, validación, escaneo y plan con identidad temporal; revisar permisos, destrucciones y costos. 
En producción exigir aprobación, aplicar únicamente plan revisado y vigente, evitar credenciales largas y restringir acceso al plan.