#!/usr/bin/env bash
set -Eeuo pipefail

TARGET_INSTANCE_ID="${1:-}"
if [[ ! "$TARGET_INSTANCE_ID" =~ ^i-[0-9a-f]{8,17}$ ]]; then
  echo "Usage: run-ansible.sh i-0123456789abcdef0" >&2
  exit 2
fi

BASE_DIR="/opt/ansible"
KEY_FILE="$BASE_DIR/keys/target.pem"
PLAYBOOK="$BASE_DIR/ansible/configure-webserver.yml"
INVENTORY="$(mktemp)"
trap 'rm -f "$INVENTORY"' EXIT

if [[ ! -r "$KEY_FILE" ]]; then
  echo "Target SSH private key is missing: $KEY_FILE" >&2
  exit 3
fi

PRIVATE_IP="$(aws ec2 describe-instances \
  --instance-ids "$TARGET_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' \
  --output text)"

if [[ -z "$PRIVATE_IP" || "$PRIVATE_IP" == "None" ]]; then
  echo "Could not find a private IP for $TARGET_INSTANCE_ID" >&2
  exit 4
fi

printf '[targets]\n%s ansible_host=%s ansible_user=ec2-user ansible_ssh_private_key_file=%s ansible_ssh_common_args="-o StrictHostKeyChecking=accept-new"\n' \
  "$TARGET_INSTANCE_ID" "$PRIVATE_IP" "$KEY_FILE" > "$INVENTORY"

ansible-playbook -i "$INVENTORY" "$PLAYBOOK" --extra-vars "target_instance_id=$TARGET_INSTANCE_ID"
