# resource "aws_cognito_user_pool" "lanchonete_user_pool" {
#   name = "lanchonete-user-pool"

#   password_policy {
#     minimum_length    = 8
#     require_lowercase = true
#     require_uppercase = true
#     require_numbers   = true
#     require_symbols   = false
#   }

#   auto_verified_attributes = ["email"]
#   tags = {
#     Name = "lanchonete-user-pool"
#   }
# }

# resource "aws_cognito_user_pool_client" "lanchonete_app_client" {
#   name         = "lanchonete-app-client"
#   user_pool_id = aws_cognito_user_pool.lanchonete_user_pool.id

#   generate_secret = false
#   explicit_auth_flows = [
#     "ALLOW_USER_PASSWORD_AUTH",
#     "ALLOW_REFRESH_TOKEN_AUTH",
#   ]
# }
