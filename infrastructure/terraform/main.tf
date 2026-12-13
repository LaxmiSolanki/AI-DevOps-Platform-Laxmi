resource "docker_network" "platform_network" {
  name   = var.network_name
  driver = "bridge"
}

data "docker_image" "application" {
  name = var.app_image
}

resource "docker_container" "application" {
  name    = var.container_name
  image   = data.docker_image.application.id
  restart = var.restart_policy

  env = [
    "APP_ENV=${var.app_env}",
    "APP_PORT=5000"
  ]

  ports {
    internal = 5000
    external = var.host_port
    ip       = "127.0.0.1"
    protocol = "tcp"
  }

  networks_advanced {
    name = docker_network.platform_network.name
  }

  labels {
    label = "project"
    value = "ai-devops-platform"
  }

  labels {
    label = "milestone"
    value = "m4"
  }

  labels {
    label = "managed-by"
    value = "terraform"
  }

  wait         = true
  wait_timeout = var.health_wait_timeout
}