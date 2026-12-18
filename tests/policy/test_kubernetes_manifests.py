"""Static policy checks on every Kubernetes manifest (complements Kyverno at admission and conftest in CI)."""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
WORKLOAD_KINDS = {"Deployment", "StatefulSet", "DaemonSet", "Job", "CronJob", "Rollout"}


def manifests():
    for f in list((ROOT / "kubernetes").rglob("*.yaml")):
        if "falco" in f.parts or "tests" in f.parts:
            continue
        for doc in yaml.safe_load_all(f.read_text()):
            if isinstance(doc, dict) and "kind" in doc:
                yield f, doc


def pod_spec(doc):
    spec = doc.get("spec", {})
    if doc["kind"] == "CronJob":
        spec = spec.get("jobTemplate", {}).get("spec", {})
    return spec.get("template", {}).get("spec")


def test_workloads_are_hardened():
    seen = 0
    for f, doc in manifests():
        if doc["kind"] not in WORKLOAD_KINDS:
            continue
        ps = pod_spec(doc)
        if not ps:
            continue
        seen += 1
        assert ps.get("securityContext", {}).get("runAsNonRoot") is True, f
        for c in ps.get("containers", []):
            sc = c.get("securityContext", {})
            assert sc.get("allowPrivilegeEscalation") is False, (f, c["name"])
            assert sc.get("readOnlyRootFilesystem") is True, (f, c["name"])
            assert "ALL" in sc.get("capabilities", {}).get("drop", []), (f, c["name"])
            assert c.get("resources", {}).get("limits"), (f, c["name"])
            assert c.get("livenessProbe") and c.get("readinessProbe"), (f, c["name"])
            image = c.get("image", "")
            assert not image.endswith(":latest"), (f, image)
    assert seen, "no workloads found"


def test_namespaces_enforce_restricted_pod_security():
    for f, doc in manifests():
        if doc["kind"] == "Namespace":
            labels = doc["metadata"].get("labels", {})
            assert labels.get("pod-security.kubernetes.io/enforce") in {"restricted", "baseline", "privileged"}, f
            if labels["pod-security.kubernetes.io/enforce"] != "restricted":
                assert doc["metadata"]["name"] in {"kube-system", "falco", "velero", "datadog"}, f"{f}: only platform namespaces may relax PSA"


def test_default_deny_network_policy_exists():
    assert any(doc["kind"] == "NetworkPolicy" and doc["spec"].get("podSelector") == {} for _, doc in manifests())


def test_kyverno_signature_policy_enforces():
    text = (ROOT / "kubernetes/security/kyverno/verify-image-signatures.yaml").read_text()
    assert "verifyImages" in text and "Enforce" in text


def test_no_role_can_read_secrets_through_wildcards():
    """RBAC is additive: a '*' resource in the core group silently includes secrets."""
    for f, doc in manifests():
        if doc["kind"] not in {"Role", "ClusterRole"}:
            continue
        for rule in doc.get("rules", []):
            if "" in rule.get("apiGroups", []) and rule.get("verbs"):
                assert "*" not in rule.get("resources", []), f"{f}: {doc['metadata']['name']} wildcards the core group"
                if doc["metadata"]["name"] != "break-glass-operator":
                    assert "secrets" not in rule.get("resources", []), f"{f}: {doc['metadata']['name']} can read secrets"
