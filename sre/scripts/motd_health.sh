#!/bin/bash
# SRE Local Health Banner (SSH Message of the Day / MOTD)
# Surfaces the latest Golden Signal snapshot directly upon SSH login.

LOG_FILE="${SLO_OUTPUT_CSV:-/opt/crm/logs/slo_results.csv}"

if [ -f "$LOG_FILE" ]; then
  LAST_LINE=$(tail -n 1 "$LOG_FILE")
  IFS=',' read -r DATE REQ SUCCESS P90 CPU RAM DISK <<< "$LAST_LINE"

  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  NC='\033[0m'

  if [ "${DISK:-0}" -gt 80 ]; then
    DISK_STATUS="${RED}${DISK}% (WARNING: High Saturation)${NC}"
  else
    DISK_STATUS="${GREEN}${DISK}% (Healthy)${NC}"
  fi

  echo -e "==================================================="
  echo -e " SERVER HEALTH STATUS (Last Update: ${DATE})"
  echo -e "==================================================="
  echo -e " - Success Rate        : ${GREEN}${SUCCESS}%${NC} (${REQ} reqs)"
  echo -e " - P90 Latency         : ${YELLOW}${P90}s${NC}"
  echo -e " - CPU Load (1m)       : ${CPU}"
  echo -e " - RAM Usage           : ${RAM}%"
  echo -e " - Docker Storage (/var): ${DISK_STATUS}"
  echo -e "==================================================="
fi
