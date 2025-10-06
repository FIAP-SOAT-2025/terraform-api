# Obtém informações sobre a conta e região atual para construir o ARN
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

# Empacota o código da Lambda de criação de cliente
data "archive_file" "create_customer_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambdas/create-customer"
  output_path = "${path.module}/lambdas/create-customer.zip"
}

# Empacota o código da Lambda de busca de cliente
data "archive_file" "get_customer_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambdas/get-customer"
  output_path = "${path.module}/lambdas/get-customer.zip"
}

# Lambda para criar o cliente
resource "aws_lambda_function" "create_customer" {
  function_name    = "CreateCustomer"
  filename         = data.archive_file.create_customer_zip.output_path
  source_code_hash = data.archive_file.create_customer_zip.output_base64sha256
  
  handler = "index.handler"
  runtime = "nodejs18.x"
  role    = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"

  timeout     = 15 # Aumenta o timeout para 15 segundos
  memory_size = 256 # Aumenta a memória para 256 MB para melhor performance

  environment {
    variables = {
      COGNITO_USER_POOL_ID = aws_cognito_user_pool.customer_pool.id
      COGNITO_CLIENT_ID    = aws_cognito_user_pool_client.api_client.id
      API_ENDPOINT = data.terraform_remote_state.infra.outputs.api_gateway_url
    }
  }
}

# Lambda para buscar o cliente pelo CPF
resource "aws_lambda_function" "get_customer_by_cpf" {
  function_name    = "GetCustomerByCPF"
  filename         = data.archive_file.get_customer_zip.output_path
  source_code_hash = data.archive_file.get_customer_zip.output_base64sha256

  handler = "index.handler"
  runtime = "nodejs18.x"
  role    = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"

  timeout     = 15 # Aumenta o timeout para 15 segundos
  memory_size = 256 # Aumenta a memória para 256 MB para melhor performance

  environment {
    variables = {
      COGNITO_USER_POOL_ID = aws_cognito_user_pool.customer_pool.id
      COGNITO_CLIENT_ID    = aws_cognito_user_pool_client.api_client.id
    }
  }
}

# Permissão para o API Gateway invocar a Lambda de criação
resource "aws_lambda_permission" "api_gw_create_customer" {
  statement_id  = "AllowAPIGatewayInvokeCreateCustomer"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.create_customer.function_name
  principal     = "apigateway.amazonaws.com"

  # CORREÇÃO: Construindo o ARN dinamicamente
  source_arn = "arn:${data.aws_partition.current.partition}:execute-api:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
}

# Permissão para o API Gateway invocar a Lambda de busca
resource "aws_lambda_permission" "api_gw_get_customer" {
  statement_id  = "AllowAPIGatewayInvokeGetCustomer"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.get_customer_by_cpf.function_name
  principal     = "apigateway.amazonaws.com"

  # CORREÇÃO: Construindo o ARN dinamicamente
  source_arn = "arn:${data.aws_partition.current.partition}:execute-api:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
}