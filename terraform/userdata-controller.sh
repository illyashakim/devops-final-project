#!/bin/bash
set -e

apt-get update -y
apt-get install -y software-properties-common git curl pipx

su - ubuntu -c "pipx install --include-deps ansible && pipx ensurepath"
su - ubuntu -c "mkdir -p ~/.ssh && chmod 700 ~/.ssh"
