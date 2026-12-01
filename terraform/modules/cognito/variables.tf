variable "names" {
  description = "Names of the Cognito resources (user pool, app client, hosted UI domain prefix), from modules/naming."
  type = object({
    user_pool   = string
    client      = string
    domain      = string
    admin_group = string
  })
}

variable "region" {
  description = "AWS region of the user pool (used to build the issuer and hosted UI URLs)."
  type        = string
}

variable "callback_urls" {
  description = "URLs Cognito may redirect to after login and logout (the app URL and http://localhost:3000/ for local work). Must match the frontend redirect URI exactly."
  type        = list(string)
}

variable "demo_users" {
  description = "Demo users to create: email => device ID claim (null for the admin). Empty password = no users."
  type = map(object({
    device_id = optional(string)
    is_admin  = optional(bool, false)
  }))
  default = {}
}

variable "demo_user_password" {
  description = "Permanent password of the demo users (min. 8 characters, upper, lower, digit, symbol). Empty = no demo users. Secret: set it in the git-ignored terraform.tfvars or the GitHub secret DEMO_USER_PASSWORD."
  type        = string
  default     = ""
  sensitive   = true
  nullable    = false
}
