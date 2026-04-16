# tofu-aws-infra

Infrastructure-as-Code repository that manages **multiple AWS accounts** using [OpenTofu](https://opentofu.org/). Each account is organized into layered deployment contexts with **isolated state files**, enabling safe, independent lifecycle management of shared infrastructure and application environments.

## Architecture overview

This repository follows a **layered infrastructure model** where resources are deployed in a strict dependency order. Each layer has its own Terraform state, so changes in one layer never risk corrupting or accidentally modifying another.

```
┌─────────────────────────────────────────────────────────────────┐
│ Layer 1: GLOBAL (Account-wide)                                  │
│  IAM roles, account-level resources                             │
│  State: {account}/core/global/global.tfstate                    │
│  Deployed once per account                                      │
└────────────────────────┬────────────────────────────────────────┘
                         │ outputs: iam_roles.*
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│ Layer 2: REGIONAL (Region-specific)                             │
│  VPC, subnets, NAT gateways, security groups, S3, Lambdas,      │
│  SNS, WAF, Route53 domains                                      │
│  State: {account}/core/regional/{region}.tfstate                │
│  Deployed once per region                                       │
└────────────────────────┬────────────────────────────────────────┘
                         │ outputs: vpc_id, subnets, security_groups.*
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│ Layer 3: VPC-SCOPED (Shared cluster resources)                  │
│  ECS cluster, ALB, Valkey cache, Step Functions,                │
│  security groups, service discovery                             │
│  State: {account}/core/vpc-scoped/{resource_prefix}.tfstate     │
│  Deployed once per workload/tenant within a region              │
└────────────────────────┬────────────────────────────────────────┘
                         │ outputs: ecs_cluster_arn, alb_*, valkey_*
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│ Layer 4: APPLICATION (Per environment)                          │
│  RDS, ECS services, secrets, S3 buckets, EventBridge,           │
│  Route53 records, IAM roles                                     │
│  State: {account}/envs/{region}/.../{ product}.tfstate          │
│  Deployed per app/environment combination                       │
└─────────────────────────────────────────────────────────────────┘
```

### Why separate the core infrastructure into a module?

The [tofu-aws-core-infra](https://github.com/ggdaboit/tofu-aws-core-infra) module accepts a `context` parameter (`global`, `regional`, or `vpc-scoped`) that determines which resources to create. This design has key advantages:

- **State isolation** — A change to an IAM role (global) never touches VPC resources (regional), and a change to the ECS cluster (vpc-scoped) never risks breaking the VPC. Each layer is applied independently with its own `tofu plan` and `tofu apply` cycle.
- **Blast radius reduction** — If a `tofu apply` fails or needs to be rolled back, only the resources in that specific layer are affected.
- **Dependency clarity** — Each layer explicitly reads outputs from the layers above via `terraform_remote_state`, making the data flow between layers traceable and auditable.
- **Reusability** — The same core module is called across all AWS accounts. Account-specific configuration lives only in `terraform.tfvars`.

### Why separate application environments?

The `envs/` directory allows deploying **multiple applications and environments** within the same AWS account, each with its own independent state file. This means:

- You can deploy `app1/prod`, `app2/staging`, `app3/test` in the same account and region, all sharing the same core infrastructure (VPC, ECS cluster, ALB) but with completely isolated application resources (RDS, secrets, ECS services).
- Destroying one environment has **zero impact** on others.
- Each environment can be planned and applied independently, enabling parallel development workflows.

## Repository structure

```
.
├── bootstrap/
│   └── aws-account-bootstrap.sh      # Bootstraps a new AWS account (S3 backend, IAM OIDC role)
│
├── infra/
│   ├── lab-1234567890/                # AWS Account: Lab
│   │   ├── core/
│   │   │   ├── global/                # Layer 1 — Account-wide IAM roles
│   │   │   ├── regional/
│   │   │   │   ├── sa-east-1/         # Layer 2 — VPC, networking (São Paulo)
│   │   │   │   └── us-east-1/         # Layer 2 — VPC, networking (Virginia)
│   │   │   └── vpc-scoped/            # Layer 3 — ECS cluster, ALB, Valkey
│   │   └── envs/
│   │       ├── sa-east-1/
│   │       │   └── lab/app1/          # Layer 4 — App environment (sa-east-1)
│   │       └── us-east-1/
│   │           └── lab/app1/          # Layer 4 — App environment (us-east-1)
│   │
│   └── client-0987654321/             # AWS Account: Client
│       ├── core/
│       │   ├── global/                # Layer 1
│       │   ├── regional/
│       │   │   └── sa-east-1/         # Layer 2
│       │   └── vpc-scoped/            # Layer 3
│       └── envs/
│           └── sa-east-1/
│               └── prod/app1/         # Layer 4 — Production environment
│
└── .github/
    ├── actions/
    │   └── setup-opentofu/            # Composite action for OpenTofu setup
    └── workflows/
        ├── tofu-plan.yaml             # Runs on PR open → tofu plan
        ├── tofu-apply.yaml            # Runs on merge to main → tofu apply
        ├── tofu-checks.yaml           # Auto-format + lint on PRs
        ├── reusable-discover-environments.yaml
        ├── reusable-tofu-plan.yaml
        └── reusable-tofu-apply.yaml
```

## State management

All states are stored in S3 with file-level locking and encryption enabled.

| Layer | State key pattern | Granularity |
|---|---|---|
| Global | `{account}/core/global/global.tfstate` | One per account |
| Regional | `{account}/core/regional/{region}.tfstate` | One per region |
| VPC-Scoped | `{account}/core/vpc-scoped/{resource_prefix}.tfstate` | One per workload/tenant |
| Application | `{account}/envs/{region}/{stack}/{prefix}/{env}/{product}.tfstate` | One per app/environment |

Each layer reads outputs from the layers above via `terraform_remote_state` data sources:

- **Regional** reads → Global
- **VPC-Scoped** reads → Global + Regional
- **Application** reads → Global + Regional + VPC-Scoped

## External modules

This repository consumes three external OpenTofu modules:

| Module | Repository | Purpose |
|---|---|---|
| `module "core"` | [tofu-aws-core-infra](https://github.com/ggdaboit/tofu-aws-core-infra) | Core infrastructure (IAM, VPC, ECS, ALB, Valkey, Lambdas) |
| `module "app"` | [tofu-aws-application](https://github.com/ggdaboit/tofu-aws-application) | Application resources (RDS, ECS services, secrets, S3, EventBridge) |
| `module "route53_domain"` | [tofu-aws-modules](https://github.com/ggdaboit/tofu-aws-modules) | Route53 cross-account domain delegation |

## CI/CD workflows

The repository uses GitHub Actions with **OIDC authentication** to AWS — no long-lived credentials are stored.

### Pull Request → `tofu plan`

When a PR is opened or updated with changes to `.tf`, `.tfvars`, or `.tfbkp` files:

1. **Discover environments** — Automatically detects which directories were modified and groups them by layer (global → regional → vpc-scoped → app).
2. **Auto-format** — Runs `tofu fmt` and commits formatting fixes back to the PR branch.
3. **Lint** — Runs TFLint on changed files.
4. **Plan** — Executes `tofu plan` for each affected directory, respecting layer dependencies. Plan output is posted as a PR comment for review.

### Merge to `main` → `tofu apply`

When a PR is merged into `main`:

1. **Discover environments** — Same detection as plan.
2. **Apply in order** — Executes `tofu apply` layer by layer:
   - Global → Regional → VPC-Scoped → App (shared) → App (other) → Other
3. **Concurrency control** — Each account/region combination has a concurrency lock to prevent parallel applies to the same infrastructure.

```
PR opened ──► tofu fmt ──► tflint ──► tofu plan (per layer, in order)
                                          │
                                          ▼
                                    PR comment with plan output
                                          │
                                     Review & Approve
                                          │
Merge to main ──────────────────────► tofu apply (per layer, in order)
```

## Adding a new AWS account

1. **Bootstrap the account** — Run `bootstrap/aws-account-bootstrap.sh` while authenticated to the target account. This creates:
   - S3 bucket for Terraform state backend
   - IAM OIDC role for GitHub Actions authentication
   - (Optional) EKS access entries

2. **Create the directory structure** — Copy an existing account directory and update `terraform.tfvars`:
   ```
   infra/<account-id>/
   ├── core/
   │   ├── global/
   │   ├── regional/<region>/
   │   └── vpc-scoped/
   └── envs/
       └── <region>/<environment>/<app>/
   ```

3. **Update `terraform.tfvars`** in each directory with the new account ID, region, and resource prefix.

4. **Open a PR** — The CI pipeline will automatically detect the new directories and run `tofu plan`.

## Adding a new application environment

To deploy a new app or environment within an existing account:

1. Create a new directory under `infra/<account-id>/envs/<region>/<environment>/<app>/`.
2. Add the standard files (`main.tf`, `variables.tf`, `backend.tf`, `providers.tf`, `states.tf`, `tags.tf`, `versions.tf`, `terraform.tfvars`).
3. In `main.tf`, call `module "app"` with the appropriate configuration. Refer to the [tofu-aws-application README](https://github.com/ggdaboit/tofu-aws-application) for available inputs and examples.
4. Open a PR — the pipeline handles the rest.

## Prerequisites

- [OpenTofu](https://opentofu.org/) (version pinned in `.opentofu-version`)
- AWS CLI v2 with SSO authentication configured
- GitHub App credentials (for CI workflows)

## Tags

All resources are tagged with:

| Tag | Value |
|---|---|
| `ManagedBy` | `Tofu` |
| `GitHubRepo` | `ggdaboit/tofu-aws-infra` |
| `Stack` | Path relative to `infra/` (e.g., `infra/lab-1234567890/core/regional/sa-east-1`) |
| `ResourcePrefix` | Workload/tenant identifier (e.g., `lab`, `client`) |
