# Terraform tests

| Layer | Where | Runs |
|---|---|---|
| Format, validate | every root and module (`make tf-validate`) | every PR/MR, offline (`init -backend=false`) |
| Lint | `terraform/.tflint.hcl` | every PR/MR |
| Policy | Checkov (`security/scanners/checkov.yaml`) | every PR/MR |
| Unit (`terraform test`) | `terraform/modules/**/tests/*.tftest.hcl` | every PR/MR; mocked providers, no credentials |
| Cost | `terraform/infracost.yml` | PR/MR comment when an Infracost key is configured |
| Live (terratest) | `tests/infrastructure/terratest` | on demand in a sandbox account (`RUN_TERRATEST=1`) |
| Drift | scheduled `terraform plan -detailed-exitcode` | nightly; exit code 2 raises the drift-detected Teams card |
