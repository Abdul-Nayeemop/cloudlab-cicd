variable "aws_region" {
  type    = string
  default = "ap-southeast-2"
}

variable "github_repo" {
  description = "GitHub repo allowed to assume the role (owner/name)"
  type        = string
  default     = "Abdul-Nayeemop/aws-cloud-lab"
}

variable "ecr_repo_name" {
  type    = string
  default = "cloudlabapi"
}