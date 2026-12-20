#!/bin/bash
# Automated Docker Garbage Collection (Host Storage Saturation Control)
# Scheduled via cron to prune unused container images older than 7 days (168h)
# on constrained multi-tenant EC2 hosts without breaking active rollbacks.

set -euo pipefail

LOG_FILE="/var/log/sre_prune.log"

{
  echo "Starting Docker Garbage Collection at $(date)"
  /usr/bin/docker image prune -a --filter "until=168h" -f
  echo "Finished at $(date)"
  echo "--------------------"
} >> "$LOG_FILE"
