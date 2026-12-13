output "network_name" {
  description = "Network name"
  value       = docker_network.platform_network.name
}

output "network_id" {
  description = "Network id"
  value       = docker_network.platform_network.id
}

output "container_name" {
  description = "Container name"
  value       = docker_container.application.name
}

output "container_id" {
  description = "Container id"
  value       = docker_container.application.id
}

output "application_image" {
  description = "Application image"
  value       = var.app_image
}

output "application_image_id" {
  description = "Application image id"
  value       = data.docker_image.application.id
}

output "application_environment" {
  description = "Application environment"
  value       = var.app_env
}

output "application_host" {
  description = "Application host"
  value       = "127.0.0.1"
}

output "application_host_port" {
  description = "Application host port"
  value       = var.host_port
}

output "application_container_port" {
  description = "Application container port"
  value       = 5000
}

output "application_restart_policy" {
  description = "Application restart policy"
  value       = var.restart_policy
}

output "application_url" {
  description = "Application url"
  value       = "http://127.0.0.1:${var.host_port}"
}

output "health_url" {
  description = "Health url"
  value       = "http://127.0.0.1:${var.host_port}/health"
}