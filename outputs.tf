output "api_service_name" {
  description = "Nome do service da API"
  value       = "api-service"
}

output "api_namespace" {
  description = "Namespace da API"
  value       = "lanchonete-tc2"
}


output "lanchonete_api_listener_arn" {
  description = "The ARN of the NLB Listener for the Lanchonete API service."
  value       = data.aws_lb_listener.api_listener.arn
}