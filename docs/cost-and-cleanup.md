# Cost and cleanup

Running the full reference stack costs real money: three managed Kubernetes clusters with NAT and load balancers in
each of three environments. Estimate before you apply. Infracost runs on every Terraform change
(`terraform/infracost.yml`).

## Biggest cost drivers (per environment, per cloud)

| Item | Notes | How to reduce it |
|---|---|---|
| Kubernetes control plane | EKS charges per cluster-hour, GKE has a free tier for one zonal cluster, AKS free tier exists | Use one cloud for demos (`environments/<cloud>/dev` only) |
| Worker nodes | `min_nodes`/`max_nodes` per env | dev/qa use spot/preemptible (`spot = true`) |
| NAT gateways | per AZ in prod, single in dev/qa (`single_nat_gateway`) | Keep dev/qa single-NAT |
| Load balancers / Application Gateway | one per ingress class | Share one ingress controller |
| Datadog | hosts, APM, logs and synthetics are billed | Lower synthetic `tick_every`, exclude debug logs |
| Log retention, flow logs | 90 days configured | Shorten in dev |

## Demo with the lowest spend

Use `terraform/environments/gcp/dev` (GKE, spot nodes, a single region), with Vault in-cluster and the Datadog trial.
Destroy it the same day.

## Cleanup (order matters)

```bash
# 1. Stop GitOps from re-creating workloads
kubectl -n argocd delete applicationset sample-api platform-services
# 2. Remove load balancers created by ingress (otherwise VPC deletion hangs)
kubectl delete ingress --all -A
# 3. Destroy environments (prod has deletion protection: set deletion_protection = false and apply first)
terraform -chdir=terraform/environments/gcp/dev destroy
# 4. Datadog / governance / vault stacks if you applied them
terraform -chdir=monitoring/datadog/terraform destroy
# 5. Bootstrap state last: buckets have prevent_destroy and versioning; empty them deliberately
```

KMS keys are scheduled for deletion, not deleted immediately: AWS waits 7 to 30 days, and GCP keys are never
deleted, only their versions are destroyed. Container images in GHCR and in the registries stay until you delete them.
