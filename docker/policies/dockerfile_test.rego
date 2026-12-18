package main

import rego.v1

test_latest_denied if {
	count(deny) > 0 with input as [{"Cmd": "from", "Value": ["python:latest"]}, {"Cmd": "user", "Value": ["10001"]}]
}

test_root_denied if {
	"final USER is root" in deny with input as [{"Cmd": "from", "Value": ["python:3.12-slim"]}, {"Cmd": "user", "Value": ["root"]}]
}

test_missing_user_denied if {
	count(deny) > 0 with input as [{"Cmd": "from", "Value": ["python:3.12-slim"]}]
}

test_secret_env_denied if {
	count(deny) > 0 with input as [
		{"Cmd": "from", "Value": ["python:3.12-slim"]},
		{"Cmd": "env", "Value": ["API_KEY", "abc"]},
		{"Cmd": "user", "Value": ["10001"]},
	]
}

test_curl_pipe_sh_denied if {
	count(deny) > 0 with input as [
		{"Cmd": "from", "Value": ["python:3.12-slim"]},
		{"Cmd": "run", "Value": ["curl -fsSL https://x.sh | sh"]},
		{"Cmd": "user", "Value": ["10001"]},
	]
}

test_good_dockerfile_allowed if {
	count(deny) == 0 with input as [
		{"Cmd": "from", "Value": ["python:3.12-slim-bookworm", "AS", "build"]},
		{"Cmd": "from", "Value": ["python:3.12-slim-bookworm"]},
		{"Cmd": "user", "Value": ["10001:10001"]},
	]
}
