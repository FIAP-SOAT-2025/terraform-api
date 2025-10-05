

# resource "aws_lambda_function" "auth-customer" {
#   function_name = "auth-customer-function"
#   role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
#   s3_bucket     = "lambda-code-tc3-g38-thais"
#   s3_key        = "auth-customer.zip"
#   runtime       = "nodejs18.x"
#   handler       = "index.handler"
#   environment {
#     variables = {
#       CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
#       COGNITO_USER_POOL_ID = aws_cognito_user_pool.lanchonete_user_pool.id
#       COGNITO_CLIENT_ID = aws_cognito_user_pool_client.lanchonete_app_client.id 
#     }
#   }
# }

# resource "aws_lambda_function" "create-customer" {
#   function_name = "create-customer-function"
#   role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
#   s3_bucket     = "lambda-code-tc3-g38-thais"
#   s3_key        = "create-customer.zip"
#   runtime       = "nodejs18.x"
#   handler       = "index.handler"
#   environment {
#     variables = {
#       CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
#       COGNITO_USER_POOL_ID = aws_cognito_user_pool.lanchonete_user_pool.id
#       COGNITO_CLIENT_ID = aws_cognito_user_pool_client.lanchonete_app_client.id
#     }
#   }
# }


# resource "aws_lambda_function" "auth-middleware" {
#   function_name = "middleware-function"
#   role          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
#   s3_bucket     = "lambda-code-tc3-g38-thais"
#   s3_key        = "middleware.zip"
#   runtime       = "nodejs18.x"
#   handler       = "index.handler"
#   environment {
#     variables = {
#       CUSTOMER_API_URL  = data.terraform_remote_state.infra.outputs.api_gateway_url
#       COGNITO_USER_POOL_ID = aws_cognito_user_pool.lanchonete_user_pool.id 
#     }
#   }
# }


# resource "aws_lambda_permission" "apigw_auth_user_permission" {
#   statement_id  = "AllowAPIGWInvokeAuthUser"
#   action        = "lambda:InvokeFunction"
#   function_name = aws_lambda_function.auth-customer.function_name
#   principal     = "apigateway.amazonaws.com"
#   source_arn    = "arn:aws:execute-api:${var.aws_region}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
# }

# resource "aws_lambda_permission" "apigw_create-customer_permission" {
#   statement_id  = "AllowAPIGWInvokeCreateUser"
#   action        = "lambda:InvokeFunction"
#   function_name = aws_lambda_function.create-customer.function_name
#   principal     = "apigateway.amazonaws.com"
#   source_arn    = "arn:aws:execute-api:${var.aws_region}:${data.aws_caller_identity.current.account_id}:${data.terraform_remote_state.infra.outputs.api_gateway_id}/*/*"
# }