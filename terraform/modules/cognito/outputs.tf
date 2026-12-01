output "user_pool_id" {
  description = "ID of the Cognito user pool."
  value       = aws_cognito_user_pool.main.id
}

output "client_id" {
  description = "ID of the public app client (not a secret)."
  value       = aws_cognito_user_pool_client.spa.id
}

output "issuer" {
  description = "OIDC issuer URL: the value of the iss claim and the base of /.well-known/openid-configuration."
  value       = "https://cognito-idp.${var.region}.amazonaws.com/${aws_cognito_user_pool.main.id}"
}

output "hosted_ui_url" {
  description = "Base URL of the hosted login pages."
  value       = "https://${aws_cognito_user_pool_domain.main.domain}.auth.${var.region}.amazoncognito.com"
}

output "admin_group" {
  description = "Name of the group whose members are administrators (claim cognito:groups)."
  value       = aws_cognito_user_group.admin.name
}

output "callback_urls" {
  description = "Redirect URLs allowed for the app client."
  value       = aws_cognito_user_pool_client.spa.callback_urls
}

output "demo_users" {
  description = "Demo users created: email => device ID claim (null for the admin)."
  value       = { for email, user in aws_cognito_user.demo : email => lookup(user.attributes, "custom:deviceId", null) }
}

output "admin_users" {
  description = "Demo users in the admin group."
  value       = [for user in aws_cognito_user_in_group.admin : user.username]
}
