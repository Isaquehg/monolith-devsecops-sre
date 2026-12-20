#!/bin/bash
# Phase 1 SRE Foundational Telemetry Script (Daily Cron Job)
# Parses Nginx reverse proxy logs and host resource counters to produce
# daily Service Level Indicator (SLI) snapshots in CSV format.

set -euo pipefail

LOG_FILE="${NGINX_ACCESS_LOG:-/opt/docker/nginx/logs/crm_access.log}"
OUTPUT_CSV="${SLO_OUTPUT_CSV:-/opt/crm/logs/slo_results.csv}"
YESTERDAY=$(date -d "yesterday" '+%d/%b/%Y')

mkdir -p "$(dirname "$OUTPUT_CSV")"

if [ ! -f "$OUTPUT_CSV" ]; then
  echo "Date,Total_Requests,Success_Rate_Percent,P90_Latency_Seconds,CPU_Load_1m,RAM_Usage_Percent,Disk_Usage_Percent" > "$OUTPUT_CSV"
fi

# --- Availability & P90 Latency (from Nginx access logs) ---
TMP_LOG=$(mktemp)
trap 'rm -f "$TMP_LOG"' EXIT

grep "$YESTERDAY" "$LOG_FILE" > "$TMP_LOG" || true
TOTAL_REQS=$(wc -l < "$TMP_LOG")

if [ "$TOTAL_REQS" -eq 0 ]; then
  SUCCESS_RATE=100
  P90_LATENCY=0
else
  ERRORS_5XX=$(awk '($9 ~ /^5/) {print $9}' "$TMP_LOG" | wc -l)
  SUCCESS_RATE=$(awk -v t="$TOTAL_REQS" -v e="$ERRORS_5XX" 'BEGIN { printf "%.2f", ((t - e) / t) * 100 }')
  P90_LATENCY=$(awk '{print $NF}' "$TMP_LOG" | sed 's/rt=//' | tr -d '"' | sort -n | awk -v total="$TOTAL_REQS" '
    BEGIN { p90_idx = int(total * 0.90); if (p90_idx == 0) p90_idx = 1 }
    { val[NR] = $1 }
    END { printf "%.3f", val[p90_idx] }
  ')
fi

# --- Saturation (Host CPU, RAM, Docker /var Disk) ---
CPU_LOAD=$(uptime | awk -F'load average:' '{ print $2 }' | cut -d, -f1 | xargs)
RAM_USAGE=$(free -m | awk 'NR==2 {printf "%.2f", $3*100/$2 }')
DISK_USAGE=$(df -h /var | awk 'NR==2 {print $5}' | sed 's/%//')

echo "$YESTERDAY,$TOTAL_REQS,$SUCCESS_RATE,$P90_LATENCY,$CPU_LOAD,$RAM_USAGE,$DISK_USAGE" >> "$OUTPUT_CSV"
