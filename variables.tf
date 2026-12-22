variable "aws_region" {
  type    = string
  default = "ap-southeast-2"
}

variable "github_repo" {
  description = "GitHub repo allowed to assume the role, in the OIDC subject format owner@ownerId/repo@repoId"
  type        = string
  default     = "Abdul-Nayeemop@223870192/aws-cloud-lab@1474431841"
}

variable "ecr_repo_name" {
  type    = string
  default = "cloudlabapi"
}