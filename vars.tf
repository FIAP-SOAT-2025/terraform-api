variable "aws_region" {
  description = "The AWS region to deploy the resources"
  default     = "us-east-1"
}

variable "projectName" {
  description = "The name of the project"
  default     = "tc3-g38-lanchonete"
}

variable "db_service_name" {
  description = "Nome do service do banco de dados"
  type        = string
  default     = "postgres-db-service"
}

variable "db_namespace" {
  description = "Namespace do banco de dados"
  type        = string
  default     = "lanchonete-db"
}