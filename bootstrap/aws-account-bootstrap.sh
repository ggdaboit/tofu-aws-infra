#!/bin/bash
set -euo pipefail

export AWS_PAGER=""

# ------------------------------------------------------------
# Colors & Logging
# ------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() {
	local type="$1"; shift
	local msg="$*"

	case "$type" in
		info)  echo -e "${GREEN}ℹ️  $msg${NC}" ;;
		warn)  echo -e "${YELLOW}⚠️  $msg${NC}" ;;
		error) echo -e "${RED}❌ $msg${NC}" >&2 ;;
	esac
}

# ------------------------------------------------------------
# Globals
# ------------------------------------------------------------
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text)
S3_BUCKET="tf-s3-backend-${AWS_ACCOUNT_ID}"
IAM_ROLE_NAME="github-oidc"
ADMIN_POLICY_ARN="arn:aws:iam::aws:policy/AdministratorAccess"

ACCESS_ADMIN_POLICY_ARN="arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
ACCESS_OPERATION_POLICY_ARN="arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminViewPolicy"

# ------------------------------------------------------------
# AWS Login & Context
# ------------------------------------------------------------
check_aws_login() {
	log info "Checking AWS CLI authentication..."
	if ! aws sts get-caller-identity &>/dev/null; then
		log error "AWS CLI not authenticated. Run: aws sso login"
		exit 1
	fi
}

init_aws_context() {
	AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text)
	AWS_DEFAULT_REGION=$(aws configure get region)

	if [[ -z "$AWS_DEFAULT_REGION" ]]; then
		read -p "AWS region not set. Enter region: " AWS_DEFAULT_REGION
	fi

	OIDC_PROVIDER_ARN="arn:aws:iam::${AWS_ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"

	log info "AWS Account: $AWS_ACCOUNT_ID"
	read -p "Is this correct? (Y/N): " c
	[[ "$c" =~ ^[Yy]$ ]] || exit 1

	log info "AWS Region: $AWS_DEFAULT_REGION"
	read -p "Is this correct? (Y/N): " c
	[[ "$c" =~ ^[Yy]$ ]] || exit 1
}

check_assumed_role() {
	log info "Validating permissions..."
	CALLER_ARN=$(aws sts get-caller-identity --query 'Arn' --output text)

	if [[ "$CALLER_ARN" != *"AWSReservedSSO_AWSAdministratorAccess_"* ]]; then
		log error "User is not using AWSAdministratorAccess role."
		exit 1
	fi
}

# ------------------------------------------------------------
# S3 Backend
# ------------------------------------------------------------
check_create_s3_bucket() {
	log info "Checking S3 bucket: $S3_BUCKET"

	if ! aws s3api head-bucket --bucket "$S3_BUCKET" --region "$AWS_DEFAULT_REGION" 2>/dev/null; then
		log info "Creating S3 bucket..."
		aws s3api create-bucket \
			--bucket "$S3_BUCKET" \
			--region "$AWS_DEFAULT_REGION" \
			--create-bucket-configuration LocationConstraint="$AWS_DEFAULT_REGION"
	else
		log info "S3 bucket already exists."
	fi

	log info "Ensuring bucket versioning..."
	aws s3api put-bucket-versioning \
		--bucket "$S3_BUCKET" \
		--region "$AWS_DEFAULT_REGION" \
		--versioning-configuration Status=Enabled

	EXPECTED_POLICY=$(cat <<EOF
{
	"Version": "2012-10-17",
	"Statement": [
		{
			"Sid": "AllowSSLRequestsOnly",
			"Effect": "Deny",
			"Principal": "*",
			"Action": "s3:*",
			"Resource": [
				"arn:aws:s3:::${S3_BUCKET}",
				"arn:aws:s3:::${S3_BUCKET}/*"
			],
			"Condition": {
				"Bool": {
					"aws:SecureTransport": "false"
				}
			}
		}
	]
}
EOF
)

	CURRENT_POLICY=$(aws s3api get-bucket-policy \
		--bucket "$S3_BUCKET" \
		--region "$AWS_DEFAULT_REGION" \
		--query "Policy" \
		--output text 2>/dev/null || echo "")

	if [[ -z "$CURRENT_POLICY" ]] || \
	   [[ "$(echo "$CURRENT_POLICY" | jq -c .)" != "$(echo "$EXPECTED_POLICY" | jq -c .)" ]]; then
		log info "Applying bucket policy..."
		aws s3api put-bucket-policy \
			--bucket "$S3_BUCKET" \
			--region "$AWS_DEFAULT_REGION" \
			--policy "$EXPECTED_POLICY"
	else
		log info "Bucket policy already correct."
	fi
}

# ------------------------------------------------------------
# IAM Role (GitHub OIDC)
# ------------------------------------------------------------
check_create_iam_role() {
	log info "Checking IAM role: $IAM_ROLE_NAME"

	TRUST_POLICY=$(cat <<EOF
{
	"Version": "2012-10-17",
	"Statement": [
		{
			"Effect": "Allow",
			"Principal": {
				"Federated": "${OIDC_PROVIDER_ARN}"
			},
			"Action": "sts:AssumeRoleWithWebIdentity",
			"Condition": {
				"StringLike": {
					"token.actions.githubusercontent.com:sub": [
					"repo:ggdaboit/tofu-aws-infra:*"
					],
					"token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
				}
			}
		}
	]
}
EOF
)

	if aws iam get-role --role-name "$IAM_ROLE_NAME" &>/dev/null; then
		log info "IAM role already exists. Ensuring configuration..."

		aws iam update-assume-role-policy \
			--role-name "$IAM_ROLE_NAME" \
			--policy-document "$TRUST_POLICY"

		aws iam update-role \
			--role-name "$IAM_ROLE_NAME" \
			--max-session-duration 14400

		ATTACHED=$(aws iam list-attached-role-policies \
			--role-name "$IAM_ROLE_NAME" \
			--query "AttachedPolicies[].PolicyArn" \
			--output text)

		if [[ "$ATTACHED" != *"$ADMIN_POLICY_ARN"* ]]; then
			log info "Attaching AdministratorAccess policy..."
			aws iam attach-role-policy \
				--role-name "$IAM_ROLE_NAME" \
				--policy-arn "$ADMIN_POLICY_ARN"
		fi
	else
		log info "Creating IAM role..."
		aws iam create-role \
			--role-name "$IAM_ROLE_NAME" \
			--assume-role-policy-document "$TRUST_POLICY" \
			--max-session-duration 14400

		aws iam attach-role-policy \
			--role-name "$IAM_ROLE_NAME" \
			--policy-arn "$ADMIN_POLICY_ARN"
	fi
}

# ------------------------------------------------------------
# EKS Access
# ------------------------------------------------------------
configure_eks_access() {
	log info "Fetching EKS clusters..."
	if ! CLUSTERS=$(aws eks list-clusters \
		--region "$AWS_DEFAULT_REGION" \
		--query "clusters" \
		--output text 2>/dev/null); then
		log warn "Unable to list EKS clusters (missing permissions or EKS not enabled). Skipping EKS access configuration."
		return
	fi

	if [[ -z "$CLUSTERS" ]]; then
		log warn "No EKS clusters found."
		return
	fi

	echo
	log info "Available EKS clusters:"
	PS3=$'\n👉 Select the cluster number and press ENTER: '

	select CLUSTER_NAME in $CLUSTERS; do
		if [[ -n "$CLUSTER_NAME" ]]; then
			log info "Selected cluster: $CLUSTER_NAME"
			break
		else
			log warn "Invalid selection. Try again."
		fi
	done

	unset PS3

	ROLE_ARN="arn:aws:iam::$AWS_ACCOUNT_ID:role/$IAM_ROLE_NAME"

	check_and_create_access_entry() {
		local role_arn="$1"
		local policy_arn="$2"

		log info "Checking EKS access entry for $role_arn"

		local access_entries
		if ! access_entries=$(aws eks list-access-entries \
			--cluster-name "$CLUSTER_NAME" \
			--region "$AWS_DEFAULT_REGION" \
			--query "accessEntries[]" \
			--output text 2>/dev/null); then
			log warn "Unable to read EKS access entries for cluster '$CLUSTER_NAME'. Skipping role '$role_arn'."
			return
		fi

		if [[ "$access_entries" != *"$role_arn"* ]]; then

			read -p "Create EKS access entry for this role? (yes/no): " c
			if [[ "$c" =~ ^[Yy]([Ee][Ss])?$ ]]; then
				aws eks create-access-entry \
					--cluster-name "$CLUSTER_NAME" \
					--region "$AWS_DEFAULT_REGION" \
					--principal-arn "$role_arn" \
					--type STANDARD
			fi
		fi

		aws eks associate-access-policy \
			--cluster-name "$CLUSTER_NAME" \
			--region "$AWS_DEFAULT_REGION" \
			--principal-arn "$role_arn" \
			--policy-arn "$policy_arn" \
			--access-scope type=cluster || true
	}

	check_and_create_access_entry "$ROLE_ARN" "$ACCESS_ADMIN_POLICY_ARN"

	ROLE_SSO_NAME=$(aws iam list-roles \
		--query "Roles[?starts_with(RoleName, 'AWSReservedSSO_AdministratorAccess_')].RoleName" \
		--output text 2>/dev/null || true)

	if [[ -n "$ROLE_SSO_NAME" ]]; then
		ROLE_SSO_ARN=$(aws iam get-role \
			--role-name "$ROLE_SSO_NAME" \
			--query "Role.Arn" \
			--output text 2>/dev/null || true)

		check_and_create_access_entry "$ROLE_SSO_ARN" "$ACCESS_OPERATION_POLICY_ARN"
	fi
}

# ------------------------------------------------------------
# Main
# ------------------------------------------------------------
check_aws_login
init_aws_context
check_assumed_role

check_create_s3_bucket
check_create_iam_role

# Optional: EKS access configuration
# - Set ENABLE_EKS_ACCESS=true/false to skip the prompt.
ENABLE_EKS_ACCESS=${ENABLE_EKS_ACCESS:-""}
if [[ -z "$ENABLE_EKS_ACCESS" ]]; then
	read -p "Configure EKS access entries now? (Y/N): " c
	if [[ "$c" =~ ^[Yy]$ ]]; then
		ENABLE_EKS_ACCESS=true
	else
		ENABLE_EKS_ACCESS=false
	fi
fi

if [[ "$ENABLE_EKS_ACCESS" =~ ^([Tt][Rr][Uu][Ee]|1|[Yy][Ee][Ss]|[Yy])$ ]]; then
	configure_eks_access
else
	log info "Skipping EKS access configuration."
fi

log info "Bootstrap completed successfully 🚀"
