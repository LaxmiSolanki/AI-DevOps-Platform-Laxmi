variable "docker_host" {
  type = string

  validation {
    condition     = length(trimspace(var.docker_host)) > 0
    error_message = "Docker host must not be empty."
  }
}

variable "app_image" {
  type = string

  validation {
    condition     = length(trimspace(var.app_image)) > 0
    error_message = "Application image must not be empty."
  }
}

variable "network_name" {
  type    = string
  default = "ai-devops-m4-network"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_.-]*$", var.network_name))
    error_message = "Invalid network name."
  }
}

variable "container_name" {
  type    = string
  default = "ai-devops-platform-m4"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_.-]*$", var.container_name))
    error_message = "Invalid container name."
  }
}

variable "host_port" {
  type    = number
  default = 5001

  validation {
    condition     = var.host_port >= 1024 && var.host_port <= 65535 && floor(var.host_port) == var.host_port
    error_message = "Host port must be an integer from 1024 to 65535."
  }
}

variable "app_env" {
  type    = string
  default = "development"

  validation {
    condition     = contains(["development", "testing"], var.app_env)
    error_message = "Environment must be development or testing."
  }
}

variable "restart_policy" {
  type    = string
  default = "unless-stopped"

  validation {
    condition     = contains(["no", "always", "unless-stopped"], var.restart_policy)
    error_message = "Invalid restart policy."
  }
}

variable "health_wait_timeout" {
  type    = number
  default = 120

  validation {
    condition     = var.health_wait_timeout >= 30 && var.health_wait_timeout <= 300 && floor(var.health_wait_timeout) == var.health_wait_timeout
    error_message = "Health wait must be an integer from 30 to 300."
  }
}