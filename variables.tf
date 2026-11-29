variable "cluster_name" {
  description = "Nome DNS do cluster ECS."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,62}$", var.cluster_name)) && !endswith(var.cluster_name, "-")
    error_message = "Use um nome DNS valido de ate 63 caracteres."
  }
}

variable "capacity_provider" {
  description = "Provedor de capacidade do cluster ECS."
  type        = string
  nullable    = false
  default     = "EC2"
  validation {
    condition     = contains(["EC2", "FARGATE", "FARGATE_SPOT"], upper(trimspace(var.capacity_provider)))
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
    condition     = contains(["x86_64", "amd64", "arm64"], var.architecture)
    error_message = "Use x86_64, amd64 ou arm64."
  }
}

variable "desired_capacity" {
  description = "Capacidade desejada de container instances."
  type        = number
  nullable    = false
  default     = 2
  validation {
    condition     = var.desired_capacity >= 0 && floor(var.desired_capacity) == var.desired_capacity
    error_message = "desired_capacity deve ser um inteiro nao negativo."
  }
}

variable "min_size" {
  description = "Capacidade minima de container instances."
  type        = number
  nullable    = false
  default     = 1
  validation {
    condition     = var.min_size >= 0 && var.min_size <= 1000 && floor(var.min_size) == var.min_size
    error_message = "min_size deve ser um inteiro nao negativo."
  }
}

variable "max_size" {
  description = "Capacidade maxima de container instances."
  type        = number
  nullable    = false
  default     = 4
  validation {
    condition     = var.max_size >= 1 && floor(var.max_size) == var.max_size
    error_message = "max_size deve ser um inteiro maior ou igual a 1."
  }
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
  validation {
    condition     = alltrue([for k, v in var.tags : trimspace(k) != "" && v != null])
    error_message = "Todas as chaves de tags devem ser nao vazias."
  }
}


variable "maintenance_window" {
  description = "Janela semanal de manutencao do cluster ECS (ddd:hh:mm-ddd:hh:mm)."
  type        = string
  nullable    = false
  default     = "sun:03:00-sun:04:00"
  validation {
    condition     = can(regex("^(mon|tue|wed|thu|fri|sat|sun):[0-2][0-9]:[0-5][0-9]-(mon|tue|wed|thu|fri|sat|sun):[0-2][0-9]:[0-5][0-9]$", var.maintenance_window))
    error_message = "Use o formato ddd:hh:mm-ddd:hh:mm em UTC."
  }
}
