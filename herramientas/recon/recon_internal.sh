#!/bin/bash
# recon_internal.sh
# Recon de red interna desde foothold sin root ni nmap.
# Usa bash /dev/tcp con timeout de 1s por puerto.
#
# Uso: bash recon_internal.sh
# Desde: beachhead (172.16.1.10) post-explotacion Log4Shell

HOSTS=(172.16.1.1 172.16.1.20 172.16.1.30)
PORTS=(22 80 135 389 443 445 3389 9200)

for host in "${HOSTS[@]}"; do
  echo "=== $host ==="
  for port in "${PORTS[@]}"; do
    timeout 1 bash -c "echo >/dev/tcp/$host/$port" 2>/dev/null && echo "  $port OPEN"
  done
done
