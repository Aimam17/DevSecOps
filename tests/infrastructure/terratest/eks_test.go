// Live infrastructure test: applies the AWS dev stack into a sandbox account, checks the cluster and
// registry, then destroys everything. Costs real money; runs only when RUN_TERRATEST=1 and cloud
// credentials (OIDC role) are present. Run: cd tests/infrastructure/terratest && go mod tidy && go test -timeout 90m ./...
package terratest

import (
	"os"
	"strings"
	"testing"

	"github.com/gruntwork-io/terratest/modules/terraform"
)

func TestAwsDevStack(t *testing.T) {
	if os.Getenv("RUN_TERRATEST") != "1" {
		t.Skip("set RUN_TERRATEST=1 to run live cloud tests")
	}
	t.Parallel()

	opts := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "../../../terraform/environments/aws/dev",
		Vars: map[string]interface{}{
			"owner":          "terratest",
			"cost_center":    "cc-test",
			"account_suffix": os.Getenv("AWS_ACCOUNT_ID"),
		},
		BackendConfig: map[string]interface{}{
			"key": "terratest/" + strings.ToLower(t.Name()) + ".tfstate",
		},
	})
	defer terraform.Destroy(t, opts)
	terraform.InitAndApply(t, opts)

	cluster := terraform.Output(t, opts, "cluster_name")
	if !strings.HasPrefix(cluster, "devsecops-dev") {
		t.Fatalf("unexpected cluster name %q", cluster)
	}
	repos := terraform.OutputMap(t, opts, "ecr")
	if _, ok := repos["sample-api"]; !ok {
		t.Fatalf("sample-api repository missing: %v", repos)
	}
}
