provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(
      {
        ManagedBy  = "Tofu"
        GitHubRepo = "ggdaboit/${regex("tofu-aws-[^/]+", abspath(path.module))}"
        Stack      = regex("infra/.*", abspath(path.module))
      },
      var.resource_prefix != null ? {
        ResourcePrefix = var.resource_prefix
      } : {}
    )
  }
}

provider "aws" {
  alias = "network_route53_role"

  default_tags {
    tags = merge(
      {
        ManagedBy  = "Tofu"
        GitHubRepo = "ggdaboit/${regex("tofu-aws-[^/]+", abspath(path.module))}"
        Stack      = regex("infra/.*", abspath(path.module))
      },
      var.resource_prefix != null ? {
        ResourcePrefix = var.resource_prefix
      } : {}
    )
  }

  assume_role {
    role_arn     = "arn:aws:iam::${var.domain_account_id}:role/${var.domain_account_role_name}"
    session_name = "route53-domains-${var.aws_account_id}"
    tags = {
      account_id = var.aws_account_id
    }
  }
}