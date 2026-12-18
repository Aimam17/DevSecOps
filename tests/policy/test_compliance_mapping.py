"""The compliance map must point at files that exist, and must keep its alignment-only disclaimer."""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
FRAMEWORKS = {"nist_800_53", "fedramp_conmon", "cis", "soc2", "iso_27001_2022", "nist_ssdf", "slsa"}


def test_mapping_evidence_exists_and_covers_every_framework():
    doc = yaml.safe_load((ROOT / "security/compliance/control-mapping.yaml").read_text())
    assert "not certification" in doc["disclaimer"].lower()
    covered = set()
    for cap in doc["capabilities"]:
        for ev in cap["evidence"]:
            assert (ROOT / ev).exists(), f"{cap['id']}: missing evidence {ev}"
        assert set(cap["controls"]) <= FRAMEWORKS, cap["id"]
        covered |= set(cap["controls"])
    assert covered == FRAMEWORKS
