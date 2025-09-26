provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_role" "lambda_exec" {
  name = "lambda_exec_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_logging" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# ----------------------------
# Lambdas
# ----------------------------
resource "aws_lambda_function" "auth_user" {
  function_name    = "auth_user_lambda"
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  role             = aws_iam_role.lambda_exec.arn
  filename         = "${path.module}/auth-user.zip"
  source_code_hash = filebase64sha256("${path.module}/auth-user.zip")

  environment {
    variables = {
      COGNITO_USER_POOL_ID = "your_cognito_user_pool_id"
      AWS_REGION           = "your_aws_region"
      JWT_SECRET           = "your_jwt_secret"
      CUSTOMER_API_URL     = "customer_api_url"
    }
  }
}

resource "aws_lambda_function" "create_user" {
  function_name    = "create_user_lambda"
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  role             = aws_iam_role.lambda_exec.arn
  filename         = "${path.module}/create-user.zip"
  source_code_hash = filebase64sha256("${path.module}/create-user.zip")

  environment {
    variables = {
      COGNITO_USER_POOL_ID = "your_cognito_user_pool_id"
      AWS_REGION           = "your_aws_region"
      JWT_SECRET           = "your_jwt_secret"
      CUSTOMER_API_URL     = "customer_api_url"
    }
  }
}

resource "aws_lambda_function" "middleware" {
  function_name    = "middleware_lambda"
  handler          = "index.handler"
  runtime          = "nodejs18.x"
  role             = aws_iam_role.lambda_exec.arn
  filename         = "${path.module}/middleware.zip"
  source_code_hash = filebase64sha256("${path.module}/middleware.zip")

  environment {
    variables = {
      COGNITO_USER_POOL_ID = "your_cognito_user_pool_id"
      AWS_REGION           = "your_aws_region"
      JWT_SECRET           = "your_jwt_secret"
      CUSTOMER_API_URL     = "customer_api_url"
    }
  }
}

# ----------------------------
# API Gateway REST
# ----------------------------
resource "aws_api_gateway_rest_api" "api" {
  name        = "my-api"
  description = "API Gateway criado com Terraform"
}

# ----------------------------
# Recursos e integração Lambda
# ----------------------------

# /auth -> Lambda Auth User
resource "aws_api_gateway_resource" "auth_resource" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  parent_id   = aws_api_gateway_rest_api.api.root_resource_id
  path_part   = "auth"
}

resource "aws_api_gateway_method" "auth_method" {
  rest_api_id      = aws_api_gateway_rest_api.api.id
  resource_id      = aws_api_gateway_resource.auth_resource.id
  http_method      = "GET"
  authorization    = "NONE"
  api_key_required = true
}

resource "aws_api_gateway_integration" "auth_integration" {
  rest_api_id             = aws_api_gateway_rest_api.api.id
  resource_id             = aws_api_gateway_resource.auth_resource.id
  http_method             = aws_api_gateway_method.auth_method.http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = aws_lambda_function.auth_user.invoke_arn
}

resource "aws_lambda_permission" "auth_permission" {
  statement_id  = "AllowAPIGatewayInvokeAuthUser"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auth_user.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.api.execution_arn}/*/*"
}

# /create-user -> Lambda Create User
resource "aws_api_gateway_resource" "create_user_resource" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  parent_id   = aws_api_gateway_rest_api.api.root_resource_id
  path_part   = "create-user"
}

resource "aws_api_gateway_method" "create_user_method" {
  rest_api_id      = aws_api_gateway_rest_api.api.id
  resource_id      = aws_api_gateway_resource.create_user_resource.id
  http_method      = "POST"
  authorization    = "NONE"
  api_key_required = true
}

resource "aws_api_gateway_integration" "create_user_integration" {
  rest_api_id             = aws_api_gateway_rest_api.api.id
  resource_id             = aws_api_gateway_resource.create_user_resource.id
  http_method             = aws_api_gateway_method.create_user_method.http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = aws_lambda_function.create_user.invoke_arn
}

resource "aws_lambda_permission" "create_user_permission" {
  statement_id  = "AllowAPIGatewayInvokeCreateUser"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.create_user.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.api.execution_arn}/*/*"
}

# /middleware -> Lambda Middleware
resource "aws_api_gateway_resource" "middleware_resource" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  parent_id   = aws_api_gateway_rest_api.api.root_resource_id
  path_part   = "middleware"
}

resource "aws_api_gateway_method" "middleware_method" {
  rest_api_id      = aws_api_gateway_rest_api.api.id
  resource_id      = aws_api_gateway_resource.middleware_resource.id
  http_method      = "POST"
  authorization    = "NONE"
  api_key_required = true
}

resource "aws_api_gateway_integration" "middleware_integration" {
  rest_api_id             = aws_api_gateway_rest_api.api.id
  resource_id             = aws_api_gateway_resource.middleware_resource.id
  http_method             = aws_api_gateway_method.middleware_method.http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = aws_lambda_function.middleware.invoke_arn
}

resource "aws_lambda_permission" "middleware_permission" {
  statement_id  = "AllowAPIGatewayInvokeMiddleware"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.middleware.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.api.execution_arn}/*/*"
}

# ----------------------------
# Deployment + Stage
# ----------------------------
resource "aws_api_gateway_deployment" "deployment" {
  depends_on = [
    aws_api_gateway_integration.auth_integration,
    aws_api_gateway_integration.create_user_integration,
    aws_api_gateway_integration.middleware_integration
  ]
  rest_api_id = aws_api_gateway_rest_api.api.id
}

resource "aws_api_gateway_stage" "stage" {
  stage_name    = "dev"
  rest_api_id   = aws_api_gateway_rest_api.api.id
  deployment_id = aws_api_gateway_deployment.deployment.id
}

# ----------------------------
# API Key + Usage Plan
# ----------------------------
resource "aws_api_gateway_api_key" "my_key" {
  name    = "my-api-key"
  enabled = true
  value   = "chave-do-luiz-teste-teste"
}

resource "aws_api_gateway_usage_plan" "my_plan" {
  name = "basic-usage-plan"

  api_stages {
    api_id = aws_api_gateway_rest_api.api.id
    stage  = aws_api_gateway_stage.stage.stage_name
  }
}

resource "aws_api_gateway_usage_plan_key" "my_plan_key" {
  key_id        = aws_api_gateway_api_key.my_key.id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.my_plan.id
}
