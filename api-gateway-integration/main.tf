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

resource "aws_apigatewayv2_integration" "lanchonete_integration" {
  api_id           = data.terraform_remote_state.infra.outputs.api_gateway_id 
  integration_type = "HTTP_PROXY"
  integration_uri  = data.terraform_remote_state.api.outputs.lanchonete_api_listener_arn
  connection_type  = "VPC_LINK"
  connection_id    = data.terraform_remote_state.infra.outputs.vpc_link_id
  integration_method = "ANY"
}

resource "aws_apigatewayv2_route" "proxy_route" {
  api_id    = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key = "ANY /{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
}

resource "aws_apigatewayv2_route" "root_route" {
  api_id    = data.terraform_remote_state.infra.outputs.api_gateway_id
  route_key = "ANY /"
  target    = "integrations/${aws_apigatewayv2_integration.lanchonete_integration.id}"
}

resource "aws_lambda_function" "auth-user" {
  function_name = "auth-user-function"
  role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
  s3_bucket     = "lambda-code-tc3-g38"
  s3_key        = "auth-user.zip"
  runtime       = "nodejs18.x"
  handler       = "index.handler"
  environment {
    variables = {
      CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
    }
  }
}

resource "aws_lambda_function" "create-user" {
  function_name = "create-user-function"
  role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
  s3_bucket     = "lambda-code-tc3-g38"
  s3_key        = "create-user.zip"
  runtime       = "nodejs18.x"
  handler       = "index.handler"
  environment {
    variables = {
      CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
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
  environment {
    variables = {
      CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
    }
  }
}




