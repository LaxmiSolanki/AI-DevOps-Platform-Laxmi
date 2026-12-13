#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INFRASTRUCTURE_DIR="$(dirname "$SCRIPT_DIR")"

ANSIBLE_DIR="$INFRASTRUCTURE_DIR/ansible"
EVIDENCE_DIR="$INFRASTRUCTURE_DIR/evidence"

VARIABLES_FILE="$EVIDENCE_DIR/m4-ansible-vars.json"
PLAYBOOK_FILE="$ANSIBLE_DIR/playbook.yml"
LOG_FILE="$EVIDENCE_DIR/m4-ansible-automation.log"

if [[ $(id -u) -eq 0 ]]; then
    echo "Do not run as root." >&2
    exit 1
fi

export PATH="$HOME/.local/bin:$PATH"

for tool in python3 ansible-playbook docker tee; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done

for file in "$ANSIBLE_DIR/ansible.cfg" "$ANSIBLE_DIR/inventory.yml" \
            "$PLAYBOOK_FILE" "$VARIABLES_FILE"; do
    [[ -r "$file" ]] || { echo "Missing $file" >&2; exit 1; }
done

python3 - "$VARIABLES_FILE" <<'PYTHON'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as f:
    v = json.load(f)

strings = {
    "platform_container_name",
    "platform_network_name",
    "platform_host",
    "platform_expected_environment",
    "platform_expected_restart_policy",
    "platform_base_url",
    "platform_health_url",
    "platform_expected_image_tag",
    "platform_expected_image_id",
    "platform_expected_container_id",
    "platform_expected_network_id",
}

keys = strings | {
    "platform_host_port",
    "platform_container_port",
    "platform_verify_terraform_identity",
}

def require(ok, message):
    if not ok:
        raise SystemExit(message)

require(isinstance(v, dict) and set(v) == keys, "Invalid variable keys")

for k in strings:
    require(isinstance(v[k], str) and bool(v[k].strip()), "Invalid " + k)

require(v["platform_verify_terraform_identity"] is True, "Identity required")

require(v["platform_host"] == "127.0.0.1", "Loopback required")

p = v["platform_host_port"]

require(type(p) is int and 1024 <= p <= 65535, "Invalid host port")

require(
    type(v["platform_container_port"]) is int and
    v["platform_container_port"] == 5000,
    "Invalid container port"
)

require(
    v["platform_expected_environment"] in ("development", "testing"),
    "Invalid environment"
)

require(
    v["platform_expected_restart_policy"] in ("no", "always", "unless-stopped"),
    "Invalid restart policy"
)

for k in ("platform_container_name", "platform_network_name"):
    require(re.fullmatch(r"[a-z0-9][a-z0-9_.-]*", v[k]), "Invalid name")

for k in ("platform_expected_container_id", "platform_expected_network_id"):
    require(re.fullmatch(r"[0-9a-f]{64}", v[k]), "Invalid ID")

require(
    re.fullmatch(r"sha256:[0-9a-f]{64}", v["platform_expected_image_id"]),
    "Invalid image ID"
)

url = f"http://127.0.0.1:{p}"

require(
    v["platform_base_url"] == url and v["platform_health_url"] == url + "/health",
    "Invalid URLs"
)

print("Terraform variable validation passed.")
print(f"Validated variables: {len(v)}")
PYTHON

DOCKER_OS="$(docker info --format '{{.OSType}}')"

[[ "$DOCKER_OS" == linux ]] || { echo "Linux Docker required" >&2; exit 1; }

cd "$ANSIBLE_DIR"

export ANSIBLE_CONFIG="$ANSIBLE_DIR/ansible.cfg"
export ANSIBLE_NOCOLOR=1

mkdir -p "$EVIDENCE_DIR"

echo "Executing as $(whoami)"
echo "Execution log: $LOG_FILE"

ansible-playbook "$PLAYBOOK_FILE" --extra-vars "@$VARIABLES_FILE" --syntax-check

if ansible-playbook "$PLAYBOOK_FILE" --extra-vars "@$VARIABLES_FILE" 2>&1 | tee "$LOG_FILE"; then
    echo "Ansible automation completed successfully."
    echo "Execution exit code: 0"
else
    EXECUTION_EXIT_CODE=$?
    echo "Ansible automation failed. Exit code: $EXECUTION_EXIT_CODE" >&2
    exit "$EXECUTION_EXIT_CODE"
fi

exit 0
