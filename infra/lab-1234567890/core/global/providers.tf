provider "aws" {
  alias  = "aws"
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