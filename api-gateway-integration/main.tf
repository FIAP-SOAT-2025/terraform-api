terraform {
  backend "s3" {
    bucket = "terraform-state-tc3-g38-lanchonete"
    key    = "api-gateway-integration/terraform.tfstate"
    region = "us-east-1"
  }
}

data "terraform_remote_state" "infra" {
  backend = "s3"
  config = {
    bucket = "terraform-state-tc3-g38-lanchonete"
    key    = "infra/terraform.tfstate"
    region = "us-east-1"
  }
}

data "terraform_remote_state" "api" {
  backend = "s3"
  config = {
    bucket = "terraform-state-tc3-g38-lanchonete"
    key    = "api/terraform.tfstate"
    region = "us-east-1"
  }
}

data "aws_caller_identity" "current" {}

provider "aws" {
  region = "us-east-1"
}

resource "aws_cognito_user_pool" "lanchonete_user_pool" {
  name = "lanchonete-user-pool"

  # password_policy {
  #   minimum_length    = 8
  #   require_lowercase = true
  #   require_uppercase = true
  #   require_numbers   = true
  #   require_symbols   = false
  # }

  auto_verified_attributes = ["email"]
  tags = {
    Name = "lanchonete-user-pool"
  }
}

resource "aws_cognito_user_pool_client" "lanchonete_app_client" {
  name         = "lanchonete-app-client"
  user_pool_id = aws_cognito_user_pool.lanchonete_user_pool.id

  generate_secret = false
  explicit_auth_flows = [
    "ALLOW_USER_PASSWORD_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH",
  ]
}

variable "aws_region" {
  description = "The AWS region to deploy the resources"
  default     = "us-east-1"
}

resource "aws_apigatewayv2_authorizer" "cognito_authorizer" {
  name          = "LanchoneteCognitoAuthorizer"
  api_id        = data.terraform_remote_state.infra.outputs.api_gateway_id
  authorizer_type = "JWT"

  identity_sources = ["$request.header.Authorization"]

  jwt_configuration {
    issuer = "https://cognito-idp.${var.aws_region}.amazonaws.com/${aws_cognito_user_pool.lanchonete_user_pool.id}"
    audience = [aws_cognito_user_pool_client.lanchonete_app_client.id] 
  }
}

# Lambda Authorizer para Middleware
resource "aws_apigatewayv2_authorizer" "middleware_authorizer" {
  name            = "MiddlewareAuthorizer"
  api_id          = data.terraform_remote_state.infra.outputs.api_gateway_id
  authorizer_type = "REQUEST"
  
  authorizer_uri = aws_lambda_function.auth-middleware.invoke_arn
  authorizer_payload_format_version = "2.0"
  
  # Passa todos os headers, query params e path params para o lambda
  identity_sources = [
    "$request.header.Authorization",
    "$request.header.Content-Type",
    "$context.path",
    "$context.httpMethod"
  ]
  
  authorizer_result_ttl_in_seconds = 0  # Não cachear para sempre executar o middleware
}

resource "aws_apigatewayv2_integration" "auth_user_integration" {
  api_id             = data.terraform_remote_state.infra.outputs.api_gateway_id
  integration_type   = "AWS_PROXY"
  integration_method = "POST"
  integration_uri    = aws_lambda_function.auth-customer.invoke_arn
}

resource "aws_apigatewayv2_integration" "create-customer_integration" {
  api_id             = data.terraform_remote_state.infra.outputs.api_gateway_id
  integration_type   = "AWS_PROXY"
  integration_method = "POST"
  integration_uri    = aws_lambda_function.create-customer.invoke_arn
}


resource "aws_apigatewayv2_route" "auth_route" {
  api_id    = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key = "POST /auth"
  target    = "integrations/${aws_apigatewayv2_integration.auth_user_integration.id}"
  authorization_type  = "NONE"
  authorizer_id     = null  
}

resource "aws_apigatewayv2_route" "create-customer_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "POST /create-customer"
  target            = "integrations/${aws_apigatewayv2_integration.create-customer_integration.id}"
  authorization_type  = "NONE"
  authorizer_id     = null
}

# Public alias route so clients can POST to /customer without a JWT
resource "aws_apigatewayv2_route" "create_customer_alias_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "POST /customer"
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}" 
  authorization_type  = "NONE"
  authorizer_id     = null
}

resource "aws_apigatewayv2_route" "swagger_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "GET /api"
  
  authorization_type  = "NONE" 
  authorizer_id     = null
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}" 
}

resource "aws_apigatewayv2_route" "proxy_route" {
  api_id    = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key = "ANY /{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
  authorization_type  = "CUSTOM" 
  authorizer_id     = aws_apigatewayv2_authorizer.middleware_authorizer.id
}

resource "aws_lambda_permission" "apigw_auth_user_permission" {
  statement_id  = "AllowAPIGWInvokeAuthUser"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auth-customer.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "arn:aws:execute-api:${var.aws_region}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
}

resource "aws_lambda_permission" "apigw_create-customer_permission" {
  statement_id  = "AllowAPIGWInvokeCreateUser"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.create-customer.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "arn:aws:execute-api:${var.aws_region}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
}

# Permissão para o API Gateway invocar a função de middleware
resource "aws_lambda_permission" "apigw_middleware_permission" {
  statement_id  = "AllowAPIGWInvokeMiddleware"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auth-middleware.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "arn:aws:execute-api:${var.aws_region}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
}

resource "aws_apigatewayv2_integration" "lanchonete_integration" {
  api_id           = data.terraform_remote_state.infra.outputs.api_gateway_id
  integration_type = "HTTP_PROXY"
  integration_uri  = data.terraform_remote_state.api.outputs.lanchonete_api_listener_arn
  connection_type  = "VPC_LINK"
  connection_id    = data.terraform_remote_state.infra.outputs.vpc_link_id
  integration_method = "ANY"
}



resource "aws_lambda_function" "auth-customer" {
  function_name = "auth-customer-function"
  role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
  s3_bucket     = "lambda-code-tc3-g38"
  s3_key        = "auth-customer.zip"
  runtime       = "nodejs18.x"
  handler       = "index.handler"
  timeout       = 30
  environment {
    variables = {
      CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
      COGNITO_USER_POOL_ID = aws_cognito_user_pool.lanchonete_user_pool.id
      COGNITO_CLIENT_ID = aws_cognito_user_pool_client.lanchonete_app_client.id 
    }
  }
}

resource "aws_lambda_function" "create-customer" {
  function_name = "create-customer-function"
  role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
  s3_bucket     = "lambda-code-tc3-g38"
  s3_key        = "create-customer.zip"
  runtime       = "nodejs18.x"
  handler       = "index.handler"
  timeout       = 30
  environment {
    variables = {
      CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
      COGNITO_USER_POOL_ID = aws_cognito_user_pool.lanchonete_user_pool.id
      COGNITO_CLIENT_ID = aws_cognito_user_pool_client.lanchonete_app_client.id
    }
  }
}


resource "aws_lambda_function" "auth-middleware" {
  function_name = "middleware-function"
  role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
  s3_bucket     = "lambda-code-tc3-g38"
  s3_key        = "middleware.zip"
  runtime       = "nodejs18.x"
  handler       = "index.handler"
  timeout       = 30
  environment {
    variables = {
      CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
      COGNITO_USER_POOL_ID = aws_cognito_user_pool.lanchonete_user_pool.id 
    }
  }
}


# 1. New Route for Unsecured Assets (e.g., Swagger/UI files)
# This captures all requests that start with /api/ (e.g., /api/swagger-ui.css)
resource "aws_apigatewayv2_route" "swagger_assets_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "GET /api/{proxy+}" # Matches /api/swagger-ui.css, /api/favicon-32x32.png, etc.
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
  # CRUCIAL: Set to NONE so the browser can load CSS/JS without a token
  authorization_type  = "NONE"
  authorizer_id     = null 
}

# Rotas específicas que passam pelo middleware
resource "aws_apigatewayv2_route" "order_by_id_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "GET /order/{id}"
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
  authorization_type = "CUSTOM"
  authorizer_id     = aws_apigatewayv2_authorizer.middleware_authorizer.id
}

resource "aws_apigatewayv2_route" "orders_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "ANY /order"
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
  authorization_type = "CUSTOM"
  authorizer_id     = aws_apigatewayv2_authorizer.middleware_authorizer.id
}

resource "aws_apigatewayv2_route" "items_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "ANY /item"
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
  authorization_type = "CUSTOM"
  authorizer_id     = aws_apigatewayv2_authorizer.middleware_authorizer.id
}

resource "aws_apigatewayv2_route" "item_by_id_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "GET /item/{id}"
  target            = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
  authorization_type = "CUSTOM"
  authorizer_id     = aws_apigatewayv2_authorizer.middleware_authorizer.id
}