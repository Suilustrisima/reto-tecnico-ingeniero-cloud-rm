variable "config" {
  description = "Configuración validada por el entorno."
  type = any
}
data "aws_partition" "current" {}
data "aws_subnet" "database" {
  for_each = toset(var.config.private_subnet_ids)
  id = each.value
}
data "aws_security_group" "client" {
  id = var.config.client_security_group
}
locals {
  name = "${var.config.name}-${var.config.environment}"
  partition = data.aws_partition.current.partition
  service_endpoints = ["s3.${var.config.region}.amazonaws.com", "rds.${var.config.region}.amazonaws.com", "secretsmanager.${var.config.region}.amazonaws.com"]
}
data "aws_iam_policy_document" "kms" {
  statement {
    sid = "AdministracionDeLaClave"
    effect = "Allow"
    principals {
      type = "AWS"
      identifiers = [var.config.deployer_role_arn]
    }
    actions = ["kms:Create*", "kms:Describe*", "kms:Enable*", "kms:List*", "kms:Put*", "kms:Update*", "kms:Revoke*", "kms:Disable*", "kms:Get*", "kms:Delete*", "kms:ScheduleKeyDeletion", "kms:CancelKeyDeletion", "kms:TagResource", "kms:UntagResource"]
    resources = ["*"]
  }
  statement {
    sid = "UsoPorDespliegueViaServicios"
    effect = "Allow"
    principals {
      type = "AWS"
      identifiers = [var.config.deployer_role_arn]
    }
    actions = ["kms:Encrypt", "kms:Decrypt", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:DescribeKey"]
    resources = ["*"]
    condition {
      test = "StringEquals"
      variable = "kms:ViaService"
      values = local.service_endpoints
    }
  }
  statement {
    sid = "ConcesionesParaServiciosAWS"
    effect = "Allow"
    principals {
      type = "AWS"
      identifiers = [var.config.deployer_role_arn]
    }
    actions = ["kms:CreateGrant", "kms:ListGrants", "kms:RevokeGrant"]
    resources = ["*"]
    condition {
      test = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values = ["true"]
    }
  }
  statement {
    sid = "UsoDeLaClavePorClienteS3"
    effect = "Allow"
    principals {
      type = "AWS"
      identifiers = [var.config.s3_client_role_arn]
    }
    actions = ["kms:Encrypt", "kms:Decrypt", "kms:GenerateDataKey*", "kms:DescribeKey"]
    resources = ["*"]
    condition {
      test = "StringEquals"
      variable = "kms:ViaService"
      values = ["s3.${var.config.region}.amazonaws.com"]
    }
  }
  statement {
    sid = "DescifradoDelSecreto"
    effect = "Allow"
    principals {
      type = "AWS"
      identifiers = [var.config.secret_reader_role_arn]
    }
    actions = ["kms:Decrypt", "kms:DescribeKey"]
    resources = ["*"]
    condition {
      test = "StringEquals"
      variable = "kms:ViaService"
      values = ["secretsmanager.${var.config.region}.amazonaws.com"]
    }
  }
}
resource "aws_kms_key" "datos" {
  description = "Clave para datos de ${local.name}"
  key_usage = "ENCRYPT_DECRYPT"
  customer_master_key_spec = "SYMMETRIC_DEFAULT"
  enable_key_rotation = true
  deletion_window_in_days = 30
  policy = data.aws_iam_policy_document.kms.json
  lifecycle {
    prevent_destroy = true
  }
}
resource "aws_kms_alias" "datos" {
  name = "alias/${local.name}-datos"
  target_key_id = aws_kms_key.datos.key_id
}
resource "aws_s3_bucket" "datos" {
  bucket = var.config.bucket_name
  force_destroy = false
  lifecycle {
    prevent_destroy = true
  }
}
resource "aws_s3_bucket_ownership_controls" "datos" {
  bucket = aws_s3_bucket.datos.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}
resource "aws_s3_bucket_public_access_block" "datos" {
  bucket = aws_s3_bucket.datos.id
  block_public_acls = true
  block_public_policy = true
  ignore_public_acls = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_versioning" "datos" {
  bucket = aws_s3_bucket.datos.id
  versioning_configuration {
    status = "Enabled"
  }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "datos" {
  bucket = aws_s3_bucket.datos.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.datos.arn
    }
    bucket_key_enabled = true
  }
}
resource "aws_s3_bucket_lifecycle_configuration" "datos" {
  bucket = aws_s3_bucket.datos.id
  depends_on = [aws_s3_bucket_versioning.datos]
  rule {
    id = "versiones-anteriores"
    status = "Enabled"
    filter {}
    noncurrent_version_transition {
      noncurrent_days = 90
      storage_class = "STANDARD_IA"
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
data "aws_iam_policy_document" "bucket" {
  statement {
    sid = "DenegarTransporteInseguro"
    effect = "Deny"
    principals {
      type = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [aws_s3_bucket.datos.arn, "${aws_s3_bucket.datos.arn}/*"]
    condition {
      test = "Bool"
      variable = "aws:SecureTransport"
      values = ["false"]
    }
    condition {
      test = "Bool"
      variable = "aws:PrincipalIsAWSService"
      values = ["false"]
    }
  }
  statement {
    sid = "DenegarAlgoritmoExplicitoDistintoDeKMS"
    effect = "Deny"
    principals {
      type = "*"
      identifiers = ["*"]
    }
    actions = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.datos.arn}/*"]
    condition {
      test = "Null"
      variable = "s3:x-amz-server-side-encryption"
      values = ["false"]
    }
    condition {
      test = "StringNotEquals"
      variable = "s3:x-amz-server-side-encryption"
      values = ["aws:kms"]
    }
  }
  statement {
    sid = "DenegarClaveExplicitaDistinta"
    effect = "Deny"
    principals {
      type = "*"
      identifiers = ["*"]
    }
    actions = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.datos.arn}/*"]
    condition {
      test = "Null"
      variable = "s3:x-amz-server-side-encryption-aws-kms-key-id"
      values = ["false"]
    }
    condition {
      test = "StringNotEquals"
      variable = "s3:x-amz-server-side-encryption-aws-kms-key-id"
      values = [aws_kms_key.datos.arn]
    }
  }
  statement {
    sid = "DenegarKmsExplicitoSinClave"
    effect = "Deny"
    principals {
      type = "*"
      identifiers = ["*"]
    }
    actions = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.datos.arn}/*"]
    condition {
      test = "StringEquals"
      variable = "s3:x-amz-server-side-encryption"
      values = ["aws:kms"]
    }
    condition {
      test = "Null"
      variable = "s3:x-amz-server-side-encryption-aws-kms-key-id"
      values = ["true"]
    }
  }
}
resource "aws_s3_bucket_policy" "datos" {
  bucket = aws_s3_bucket.datos.id
  policy = data.aws_iam_policy_document.bucket.json
  depends_on = [aws_s3_bucket_public_access_block.datos]
}
resource "aws_db_subnet_group" "database" {
  name = "${local.name}-database"
  subnet_ids = var.config.private_subnet_ids
  lifecycle {
    precondition {
      condition = alltrue([for subnet in data.aws_subnet.database : subnet.vpc_id == var.config.vpc_id])
      error_message = "Todas las subredes deben pertenecer a la VPC indicada."
    }
    precondition {
      condition = alltrue([for az in var.config.database_azs : contains([for subnet in data.aws_subnet.database : subnet.availability_zone], az)])
      error_message = "Debe existir una subred en cada zona indicada."
    }
  }
}
resource "aws_security_group" "database" {
  name = "${local.name}-aurora"
  description = "Acceso PostgreSQL desde el security group autorizado"
  vpc_id = var.config.vpc_id
  lifecycle {
    precondition {
      condition = data.aws_security_group.client.vpc_id == var.config.vpc_id
      error_message = "El security group cliente debe pertenecer a la VPC indicada."
    }
  }
}
resource "aws_vpc_security_group_ingress_rule" "postgres" {
  security_group_id = aws_security_group.database.id
  referenced_security_group_id = var.config.client_security_group
  ip_protocol = "tcp"
  from_port = 5432
  to_port = 5432
  description = "PostgreSQL desde clientes autorizados"
}
resource "aws_rds_cluster_parameter_group" "postgres" {
  name = "${local.name}-aurora-pg"
  family = "aurora-postgresql17"
  parameter {
    name = "rds.force_ssl"
    value = "1"
  }
}
data "aws_iam_policy_document" "rds_monitoring_assume" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type = "Service"
      identifiers = ["monitoring.rds.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "rds_monitoring" {
  name = "${local.name}-rds-monitoring"
  assume_role_policy = data.aws_iam_policy_document.rds_monitoring_assume.json
}
resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}
resource "aws_cloudwatch_log_group" "postgres" {
  name = "/aws/rds/cluster/${local.name}-aurora/postgresql"
  retention_in_days = 30
  lifecycle {
    prevent_destroy = true
  }
}
resource "aws_rds_cluster" "database" {
  cluster_identifier = "${local.name}-aurora"
  engine = "aurora-postgresql"
  engine_version = var.config.db_engine_version
  database_name = "deuna"
  master_username = "pgadmin"
  manage_master_user_password = true
  master_user_secret_kms_key_id = aws_kms_key.datos.arn
  storage_encrypted = true
  kms_key_id = aws_kms_key.datos.arn
  db_subnet_group_name = aws_db_subnet_group.database.name
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.postgres.name
  vpc_security_group_ids = [aws_security_group.database.id]
  backup_retention_period = 14
  preferred_backup_window = "03:00-03:30"
  preferred_maintenance_window = "sun:05:00-sun:05:30"
  copy_tags_to_snapshot = true
  deletion_protection = true
  skip_final_snapshot = false
  final_snapshot_identifier = "${local.name}-aurora-final"
  enabled_cloudwatch_logs_exports = ["postgresql"]
  database_insights_mode = "standard"
  performance_insights_enabled = true
  performance_insights_retention_period = 7
  depends_on = [aws_cloudwatch_log_group.postgres]
  lifecycle {
    prevent_destroy = true
  }
}
resource "aws_rds_cluster_instance" "database" {
  count = 2
  identifier = "${local.name}-aurora-${count.index + 1}"
  cluster_identifier = aws_rds_cluster.database.id
  engine = aws_rds_cluster.database.engine
  engine_version = aws_rds_cluster.database.engine_version
  instance_class = var.config.db_instance_class
  availability_zone = var.config.database_azs[count.index]
  db_subnet_group_name = aws_db_subnet_group.database.name
  publicly_accessible = false
  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_monitoring.arn
  auto_minor_version_upgrade = true
  depends_on = [aws_iam_role_policy_attachment.rds_monitoring]
}
data "aws_iam_policy_document" "database_secret" {
  statement {
    sid = "LecturaPorRolAutorizado"
    effect = "Allow"
    principals {
      type = "AWS"
      identifiers = [var.config.secret_reader_role_arn]
    }
    actions = ["secretsmanager:DescribeSecret", "secretsmanager:GetSecretValue"]
    resources = ["*"]
  }
  statement {
    sid = "DenegarLecturaAOtrosRoles"
    effect = "Deny"
    principals {
      type = "*"
      identifiers = ["*"]
    }
    actions = ["secretsmanager:GetSecretValue"]
    resources = ["*"]
    condition {
      test = "ArnNotEquals"
      variable = "aws:PrincipalArn"
      values = [var.config.secret_reader_role_arn, var.config.deployer_role_arn]
    }
    condition {
      test = "BoolIfExists"
      variable = "aws:PrincipalIsAWSService"
      values = ["false"]
    }
  }
}
resource "aws_secretsmanager_secret_policy" "database" {
  secret_arn = aws_rds_cluster.database.master_user_secret[0].secret_arn
  policy = data.aws_iam_policy_document.database_secret.json
  block_public_policy = true
  depends_on = [aws_rds_cluster_instance.database]
}
output "bucket_name" {
  value = aws_s3_bucket.datos.id
}
output "database_endpoint" {
  value = aws_rds_cluster.database.endpoint
}
output "database_secret_arn" {
  value = aws_rds_cluster.database.master_user_secret[0].secret_arn
}
output "kms_key_arn" {
  value = aws_kms_key.datos.arn
}