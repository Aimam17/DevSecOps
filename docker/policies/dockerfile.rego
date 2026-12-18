package main

import rego.v1

# Conftest policy for Dockerfiles:  conftest test --parser dockerfile -p docker/policies <Dockerfile>

from_images contains img if {
	some i
	input[i].Cmd == "from"
	img := input[i].Value[0]
}

deny contains msg if {
	some img in from_images
	endswith(img, ":latest")
	msg := sprintf("FROM %s uses the latest tag; pin a version (and digest)", [img])
}

deny contains msg if {
	some img in from_images
	not contains(img, ":")
	not startswith(img, "$")
	msg := sprintf("FROM %s has no tag; pin a version (and digest)", [img])
}

deny contains msg if {
	users := [u | some i; input[i].Cmd == "user"; u := input[i].Value[0]]
	count(users) == 0
	msg := "no USER instruction: containers must run as a non-root user"
}

deny contains msg if {
	users := [u | some i; input[i].Cmd == "user"; u := input[i].Value[0]]
	count(users) > 0
	last := users[count(users) - 1]
	last in {"root", "0", "0:0"}
	msg := "final USER is root"
}

deny contains msg if {
	some i
	input[i].Cmd == "add"
	regex.match(`^https?://`, input[i].Value[0])
	msg := "ADD with a remote URL: use COPY of a verified, checksummed file"
}

deny contains msg if {
	some i
	input[i].Cmd == "run"
	val := concat(" ", input[i].Value)
	regex.match(`(curl|wget)[^|]*\|\s*(ba)?sh`, val)
	msg := "piping a download into a shell"
}

deny contains msg if {
	some i
	input[i].Cmd in {"env", "arg"}
	val := upper(concat(" ", input[i].Value))
	regex.match(`(PASSWORD|SECRET|TOKEN|API_KEY|PRIVATE_KEY)`, val)
	msg := sprintf("possible secret in %s: inject secrets at runtime from Vault", [upper(input[i].Cmd)])
}
