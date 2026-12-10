#!/usr/bin/env bash
# Run Terraform inside a container, so the agent needs nothing but Docker.
# Runs as the calling user (no root-owned files in the workspace).
# AWS credentials are passed through from the environment (Jenkins withCredentials).
set -euo pipefail
exec docker run --rm \
  --user "$(id -u):$(id -g)" \
  -e HOME=/tmp -e TF_IN_AUTOMATION=1 \
  -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_DEFAULT_REGION \
  -v "$PWD/terraform:/tf" -w /tf \
  hashicorp/terraform:1.9.8 "$@"
