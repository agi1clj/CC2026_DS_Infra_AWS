# Amazon Cognito user pool with hosted login (OIDC, authorization code + PKCE).
# Custom attribute "deviceId" appears in the ID token as the claim "custom:deviceId".
# Group membership appears as the claim "cognito:groups" (the admin group = full access).

resource "aws_cognito_user_pool" "main" {
  name                     = var.names.user_pool
  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]
  mfa_configuration        = "OFF"
  deletion_protection      = "INACTIVE" # teaching environment: terraform destroy must work
  user_pool_tier           = "ESSENTIALS"

  admin_create_user_config {
    allow_admin_create_user_only = true # no self sign-up
  }

  password_policy {
    minimum_length    = 8
    require_lowercase = true
    require_numbers   = true
    require_symbols   = true
    require_uppercase = true
  }

  schema {
    name                     = "deviceId"
    attribute_data_type      = "String"
    developer_only_attribute = false
    mutable                  = true
    required                 = false

    string_attribute_constraints {
      min_length = 1
      max_length = 64
    }
  }
}

# Classic hosted UI (managed_login_version 1); no branding resource needed.
resource "aws_cognito_user_pool_domain" "main" {
  domain                = var.names.domain
  user_pool_id          = aws_cognito_user_pool.main.id
  managed_login_version = 1
}

resource "aws_cognito_user_group" "admin" {
  name         = var.names.admin_group
  user_pool_id = aws_cognito_user_pool.main.id
  description  = "Administrators: access to the data of all devices."
}

# Public client for a single-page app: no secret, PKCE.
resource "aws_cognito_user_pool_client" "spa" {
  name         = var.names.client
  user_pool_id = aws_cognito_user_pool.main.id

  generate_secret                      = false
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid", "email", "profile"]
  supported_identity_providers         = ["COGNITO"]
  callback_urls                        = var.callback_urls
  logout_urls                          = var.callback_urls
  explicit_auth_flows                  = ["ALLOW_USER_SRP_AUTH", "ALLOW_REFRESH_TOKEN_AUTH"]
  prevent_user_existence_errors        = "ENABLED"
  enable_token_revocation              = true
}

# ----------------------------------------------------------------------------- demo users

resource "aws_cognito_user" "demo" {
  for_each = nonsensitive(var.demo_user_password == "") ? {} : var.demo_users

  user_pool_id   = aws_cognito_user_pool.main.id
  username       = each.key
  password       = var.demo_user_password
  message_action = "SUPPRESS" # no invitation email

  attributes = merge(
    { email = each.key, email_verified = "true" },
    each.value.device_id == null ? {} : { "custom:deviceId" = each.value.device_id },
  )
}

resource "aws_cognito_user_in_group" "admin" {
  for_each = { for email, user in aws_cognito_user.demo : email => user if var.demo_users[email].is_admin }

  user_pool_id = aws_cognito_user_pool.main.id
  group_name   = aws_cognito_user_group.admin.name
  username     = each.value.username
}
