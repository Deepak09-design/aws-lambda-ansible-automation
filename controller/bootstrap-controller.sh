#!/usr/bin/env bash
set -Eeuo pipefail

sudo dnf update -y
sudo dnf install -y python3.12 python3.12-pip git awscli
sudo python3.12 -m pip install --upgrade pip
sudo python3.12 -m pip install "ansible-core>=2.19,<2.20"

if ! id ansible >/dev/null 2>&1; then
  sudo useradd --create-home --shell /bin/bash ansible
fi
sudo install -d -o ansible -g ansible -m 0750 /opt/ansible/ansible /opt/ansible/keys
sudo install -o ansible -g ansible -m 0750 run-ansible.sh /opt/ansible/run-ansible.sh
sudo install -o ansible -g ansible -m 0640 ../ansible/configure-webserver.yml /opt/ansible/ansible/configure-webserver.yml
sudo usermod -aG wheel ansible
sudo visudo -cf /etc/sudoers
ansible --version
aws --version
