terraform {
  required_version = ">= 1.10.0, < 2.0.0"
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {}
}
variable "config" {
  description = "Configuración no sensible del entorno."
  type = object({
    region = string
    environment = string
    name = string
    bucket_name = string
    vpc_id = string
    private_subnet_ids = list(string)
    database_azs = list(string)
    client_security_group = string
    deployer_role_arn = string
    secret_reader_role_arn = string
    s3_client_role_arn = string
    db_engine_version = string
    db_instance_class = string
  })
  validation {
    condition = (length(var.config.private_subnet_ids) >= 2 && length(var.config.database_azs) == 2 && length(distinct(var.config.database_azs)) == 2)
    error_message = "Se requieren al menos dos subredes y dos zonas distintas."
  }
}
provider "aws" {
  region = var.config.region
  default_tags {
    tags = {
      Project = "deuna-cloud-case"
      Environment = var.config.environment
      ManagedBy = "terraform"
      Classification = "confidential"
      Owner = "platform"
    }
  }
}
module "datos_seguros" {
  source = "../../modules/datos-seguros"
  config = var.config
}
output "bucket_name" {
  value = module.datos_seguros.bucket_name
}
output "database_endpoint" {
  value = module.datos_seguros.database_endpoint
}
output "database_secret_arn" {
  value = module.datos_seguros.database_secret_arn
}
output "kms_key_arn" {
  value = module.datos_seguros.kms_key_arn
}