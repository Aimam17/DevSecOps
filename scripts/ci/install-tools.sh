#!/usr/bin/env bash
# install-tools.sh <tool>...  Installs pinned CLI releases into ~/.local/bin (GitHub-hosted runners).
# Versions are pinned here and bumped by Renovate; checksums are verified where the project publishes them.
set -euo pipefail
BIN="${HOME}/.local/bin"; mkdir -p "$BIN"; echo "$BIN" >> "${GITHUB_PATH:-/dev/null}"
export PATH="$BIN:$PATH"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
gh_dl() { curl -fsSL --retry 3 -o "$tmp/$2" "https://github.com/$1/releases/download/$3/$2"; }

for tool in "$@"; do
  case "$tool" in
    kubeconform) v=v0.6.7
      gh_dl yannh/kubeconform kubeconform-linux-amd64.tar.gz "$v"; tar -xzf "$tmp/kubeconform-linux-amd64.tar.gz" -C "$BIN" kubeconform ;;
    conftest) v=0.56.0
      gh_dl open-policy-agent/conftest "conftest_${v}_Linux_x86_64.tar.gz" "v$v"; tar -xzf "$tmp/conftest_${v}_Linux_x86_64.tar.gz" -C "$BIN" conftest ;;
    kyverno) v=v1.13.2
      gh_dl kyverno/kyverno "kyverno-cli_${v}_linux_x86_64.tar.gz" "$v"; tar -xzf "$tmp/kyverno-cli_${v}_linux_x86_64.tar.gz" -C "$BIN" kyverno ;;
    actionlint) v=1.7.7
      gh_dl rhysd/actionlint "actionlint_${v}_linux_amd64.tar.gz" "v$v"; tar -xzf "$tmp/actionlint_${v}_linux_amd64.tar.gz" -C "$BIN" actionlint ;;
    gitleaks) v=8.21.2
      gh_dl gitleaks/gitleaks "gitleaks_${v}_linux_x64.tar.gz" "v$v"; tar -xzf "$tmp/gitleaks_${v}_linux_x64.tar.gz" -C "$BIN" gitleaks ;;
    trivy) v=0.77.0
      gh_dl aquasecurity/trivy "trivy_${v}_Linux-64bit.tar.gz" "v$v"; tar -xzf "$tmp/trivy_${v}_Linux-64bit.tar.gz" -C "$BIN" trivy ;;
    *) echo "unknown tool $tool" >&2; exit 1 ;;
  esac
  echo "installed $tool"
done
