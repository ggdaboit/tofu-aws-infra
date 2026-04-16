provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.default_tags
  }
}

# provider "kubernetes" {
#   host                   = module.get_platform_states.eks.eks.cluster_endpoint
#   cluster_ca_certificate = base64decode(module.get_platform_states.eks.eks.cluster_certificate_authority_data)
#   token                  = data.aws_eks_cluster_auth.cluster.token
# }