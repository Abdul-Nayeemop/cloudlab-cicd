# CloudLab CI/CD: GitHub Actions → AWS with OIDC (Terraform)

Terraform for the AWS side of my CI/CD pipeline. It lets **GitHub Actions** in [aws-cloud-lab](https://github.com/Abdul-Nayeemop/aws-cloud-lab) push Docker images to **Amazon ECR** and deploy them to **Amazon ECS Fargate** ([cloudlab-ecs](https://github.com/Abdul-Nayeemop/cloudlab-ecs)) **without any AWS access keys stored in GitHub**.

![CI/CD pipeline](docs/cicd-pipeline.png)

---

## How GitHub logs in to AWS (OIDC)

1. While a workflow runs, GitHub issues a **signed OIDC token** that states which repository and branch the job is running for.
2. The workflow (`aws-actions/configure-aws-credentials`) sends the token to **AWS STS** and asks to assume the role `cloudlab-github-actions` (`sts:AssumeRoleWithWebIdentity`).
3. AWS checks that the token is signed by GitHub (the **IAM OIDC identity provider**) and that the role's **trust policy** allows this exact repository and branch.
4. STS returns **temporary credentials** (1 hour). They expire with the job; nothing long-lived exists to leak.

---

## What Terraform creates (4 resources, permanent and free)

| Resource | Purpose |
|---|---|
| `aws_iam_openid_connect_provider.github` | Trust tokens issued by `token.actions.githubusercontent.com` for audience `sts.amazonaws.com` |
| `aws_iam_role.github_actions` | `cloudlab-github-actions`: the role GitHub Actions assumes |
| `aws_iam_role_policy.ecr_push` | Log in to ECR and push images to the `cloudlabapi` repository only |
| `aws_iam_role_policy.ecs_deploy` | Register task definition revisions and update the one ECS service |

This stack is kept separate from `cloudlab-ecs` on purpose: the ECS stack is destroyed after every lab session, but the CI role must always exist so every push can reach ECR. IAM roles and OIDC providers cost nothing.

---

## Least privilege

**Trust policy (who can assume the role)**

```hcl
condition {
  test     = "StringEquals"
  variable = "token.actions.githubusercontent.com:aud"
  values   = ["sts.amazonaws.com"]
}
condition {
  test     = "StringEquals"
  variable = "token.actions.githubusercontent.com:sub"
  values   = ["repo:Abdul-Nayeemop@223870192/aws-cloud-lab@1474431841:ref:refs/heads/main"]
}
```

- Only the `main` branch of one repository: pull requests and other branches are refused.
- The subject includes the **numeric owner and repository IDs**. If the repository were deleted and the name reused by someone else, the new repository would have a different ID and would be refused.

**Permissions (what the role can do)**

| Statement | Actions | Scope |
|---|---|---|
| ECR login | `ecr:GetAuthorizationToken` | `*` (AWS does not support resource-level scoping for this action) |
| Push images | `BatchCheckLayerAvailability`, `InitiateLayerUpload`, `UploadLayerPart`, `CompleteLayerUpload`, `PutImage`, `BatchGetImage` | `cloudlabapi` repository only |
| Task definitions | `ecs:RegisterTaskDefinition`, `ecs:DescribeTaskDefinition` | `*` (no resource-level scoping available) |
| Deploy | `ecs:UpdateService`, `ecs:DescribeServices` | service `cloudlab-ecs-cluster/cloudlab-ecs-api` only |
| Pass roles | `iam:PassRole` | only `cloudlab-ecs-execution-role` and `cloudlab-ecs-task-role`, and only when `iam:PassedToService = ecs-tasks.amazonaws.com` |

No delete permissions, no IAM changes, no access to any other service.

---

## Troubleshooting story: `Not authorized to perform sts:AssumeRoleWithWebIdentity`

The first OIDC run failed after retrying for about 2.5 minutes. The role ARN and audience in the workflow log were correct, and the trust policy looked right:

```
repo:Abdul-Nayeemop/aws-cloud-lab:ref:refs/heads/main
```

**CloudTrail → Event history**, filtered by event name `AssumeRoleWithWebIdentity`, showed the subject GitHub actually sent (in the *User name* column):

```
repo:Abdul-Nayeemop@223870192/aws-cloud-lab@1474431841:ref:refs/heads/main
```

GitHub's OIDC subject now includes the owner and repository IDs, so `StringEquals` did not match. Updating `var.github_repo` to the ID format and running `terraform apply` (1 resource changed in place) fixed it, and also made the trust policy safer against repository-name reuse.

---

## Usage

```powershell
terraform init        # S3 backend: cloudlab-cicd/terraform.tfstate
terraform plan        # first run: Plan: 4 to add
terraform apply
terraform output github_actions_role_arn
```

Then in the application repository: **Settings → Secrets and variables → Actions → Variables** → `AWS_ROLE_ARN` = the output value. It is stored as a variable, not a secret, because a role ARN grants nothing on its own; the trust policy decides who can use it.

In the workflow:

```yaml
permissions:
  id-token: write   # required to request the OIDC token
  contents: read

steps:
  - uses: aws-actions/configure-aws-credentials@v5
    with:
      role-to-assume: ${{ vars.AWS_ROLE_ARN }}
      aws-region: ap-southeast-2
```

---

## Related repositories

| Repository | Contents |
|---|---|
| [aws-cloud-lab](https://github.com/Abdul-Nayeemop/aws-cloud-lab) | The ASP.NET Core API, Dockerfile, Docker Compose and the GitHub Actions workflows (`ci.yml`, `deploy.yml`) |
| [cloudlab-ecs](https://github.com/Abdul-Nayeemop/cloudlab-ecs) | Terraform for the ECS Fargate stack the pipeline deploys to |
| [cloudlab-terraform](https://github.com/Abdul-Nayeemop/cloudlab-terraform) | Terraform for the original EC2 + Auto Scaling version, and the reusable network module |

---

**Author:** Abdul Nayeem · AWS Certified Solutions Architect – Associate · [LinkedIn](https://linkedin.com/in/abdul-nayeem-240a452a6)

Last updated: December 2026

Last updated: December 2026
