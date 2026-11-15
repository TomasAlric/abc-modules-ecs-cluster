variable "cluster_name" {
  description = "Nome DNS do cluster ECS."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,62}$", var.cluster_name))
    error_message = "Use um nome DNS valido de ate 63 caracteres."
  }
}

variable "capacity_provider" {
  description = "Provedor de capacidade do cluster ECS."
  type        = string
  nullable    = false
  default     = "EC2"
  validation {
    condition     = contains(["EC2", "FARGATE", "FARGATE_SPOT"], var.capacity_provider)
    error_message = "Use EC2, FARGATE ou FARGATE_SPOT."
  }
}

variable "bottlerocket_version" {
  description = "Versao da imagem Bottlerocket para os container instances."
  type        = string
  nullable    = false
  default     = "1.24.0"
  validation {
    condition     = can(regex("^[0-9]+[.][0-9]+[.][0-9]+([+.-][0-9A-Za-z.-]+)?$", var.bottlerocket_version))
    error_message = "Use formato SemVer major.minor.patch."
  }
}

variable "architecture" {
  description = "Arquitetura de CPU dos nodes ECS."
  type        = string
  nullable    = false
  default     = "x86_64"
  validation {
    condition     = contains(["x86_64"], var.architecture)
    error_message = "Use x86_64."
  }
}

variable "desired_capacity" {
  description = "Capacidade desejada de container instances."
  type        = number
  nullable    = false
  default     = 2
}

variable "min_size" {
  description = "Capacidade minima de container instances."
  type        = number
  nullable    = false
  default     = 1
}

variable "max_size" {
  description = "Capacidade maxima de container instances."
  type        = number
  nullable    = false
  default     = 4
}

variable "container_insights" {
  description = "Habilita CloudWatch Container Insights no cluster."
  type        = bool
  nullable    = false
  default     = true
}

variable "tags" {
  description = "Mapa de tags de governanca do cluster ECS."
  type        = map(string)
  nullable    = false
  default     = {}
}
