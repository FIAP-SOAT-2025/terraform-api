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


variable "aws_region" {
  description = "The AWS region to deploy the resources"
  default     = "us-east-1"
}

resource "aws_apigatewayv2_api" "lanchonete_api" {
  name          = "LanchoneteAPI"
  protocol_type = "HTTP"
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

resource "aws_apigatewayv2_integration" "auth_user_integration" {
  api_id             = data.terraform_remote_state.infra.outputs.api_gateway_id
  integration_type   = "AWS_PROXY"
  integration_method = "POST"
  integration_uri    = aws_lambda_function.auth-user.invoke_arn
}

resource "aws_apigatewayv2_integration" "create_user_integration" {
  api_id             = data.terraform_remote_state.infra.outputs.api_gateway_id
  integration_type   = "AWS_PROXY"
  integration_method = "POST"
  integration_uri    = aws_lambda_function.create-user.invoke_arn
}


resource "aws_apigatewayv2_route" "auth_route" {
  api_id    = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key = "POST /auth"
  target    = "integrations/${aws_apigatewayv2_integration.auth_user_integration.id}"
  authorization_type  = "NONE"
  authorizer_id     = null  
}

resource "aws_apigatewayv2_route" "create_user_route" {
  api_id            = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key         = "POST /create-user"
  target            = "integrations/${aws_apigatewayv2_integration.create_user_integration.id}"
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
  authorization_type  = "JWT" 
  authorizer_id     = aws_apigatewayv2_authorizer.cognito_authorizer.id
}

resource "aws_apigatewayv2_integration" "lanchonete_integration" {
  api_id           = data.terraform_remote_state.infra.outputs.api_gateway_id
  integration_type = "HTTP_PROXY"
  integration_uri  = data.terraform_remote_state.api.outputs.lanchonete_api_listener_arn
  connection_type  = "VPC_LINK"
  connection_id    = data.terraform_remote_state.infra.outputs.vpc_link_id
  integration_method = "ANY"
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