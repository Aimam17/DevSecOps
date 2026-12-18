# Local entry points. CI runs the same commands (see .github/workflows/ci.yml).
SHELL := /bin/bash
PY ?= python3
export PYTHONPATH := scripts
ZERO_DIGEST := sha256:$(shell printf 'a%.0s' {1..64})

.PHONY: help setup test lint validate tf-validate k8s-validate policy-test gate-demo diagram clean

help:  ## List targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-14s %s\n", $$1, $$2}'

setup:  ## Install dev dependencies and pre-commit hooks
	$(PY) -m pip install -e ".[dev]" -r applications/sample-api/requirements.txt pre-commit ansible-lint
	pre-commit install --hook-type pre-commit --hook-type commit-msg

test:  ## Run all Python test suites
	$(PY) -m pytest -q

lint:  ## ruff, yamllint, ansible-lint
	ruff check .
	yamllint -c .yamllint .
	cd ansible && ansible-lint playbooks roles

tf-validate:  ## terraform fmt + validate every root/module, terraform test
	terraform fmt -check -recursive
	@for d in $$(find terraform governance vault/terraform monitoring/datadog -name '*.tf' -not -path '*/.terraform/*' -not -path '*/tests/*' -exec dirname {} \; | sort -u); do \
	  echo "== $$d"; terraform -chdir=$$d init -backend=false -input=false >/dev/null && terraform -chdir=$$d validate || exit 1; done
	@for d in $$(find terraform/modules -name '*.tftest.hcl' -exec dirname {} \; | xargs -n1 dirname | sort -u); do terraform -chdir=$$d test || exit 1; done

k8s-validate:  ## kustomize + helm render, kubeconform
	@for c in aws azure gcp; do kubectl kustomize kubernetes/overlays/$$c | kubeconform -strict -summary -ignore-missing-schemas; done
	@for c in aws azure gcp; do for e in dev qa prod; do \
	  helm template sample-api helm/application -f helm/application/values-$$c.yaml -f helm/application/environments/$$e.yaml \
	    --set image.digest=$(ZERO_DIGEST) | kubeconform -strict -summary -ignore-missing-schemas || exit 1; done; done

policy-test:  ## conftest (Dockerfiles) and kyverno policy tests
	conftest verify --policy docker/policies
	conftest test --parser dockerfile --policy docker/policies docker/applications/Dockerfile docker/base-images/*/Dockerfile
	kyverno test kubernetes/security/kyverno/tests

validate: lint tf-validate k8s-validate policy-test  ## Everything CI validates

gate-demo:  ## Show the gate blocking a known-bad build and the diagram decision it leads to
	-$(PY) -m pipeline_kit gate --branch dev --results security/test-fixtures/trivy-critical.json --out /tmp/gate.json
	-$(PY) -m pipeline_kit promote --stage predev-to-dev --gate /tmp/gate.json

diagram:  ## Re-render the pipeline diagram PNG from the PDF (needs poppler-utils)
	pdftoppm -png -r 110 -singlefile docs/diagrams/gitlab-pipeline.pdf docs/diagrams/gitlab-pipeline

clean:
	find . -name __pycache__ -prune -exec rm -rf {} + ; rm -rf .pytest_cache .ruff_cache reports
