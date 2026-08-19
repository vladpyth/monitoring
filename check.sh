#!/bin/bash
# Проверка мониторинга на Linux-сервере
# chmod +x check.sh && ./check.sh

GRAFANA_PORT="${GRAFANA_PORT:-13030}"

echo "=== Docker containers ==="
docker ps --filter "name=monitoring" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo ""
echo "=== Grafana (port $GRAFANA_PORT) ==="
if curl -sf "http://127.0.0.1:${GRAFANA_PORT}/login" >/dev/null; then
  echo "OK — Grafana отвечает локально"
else
  echo "FAIL — Grafana не отвечает на 127.0.0.1:${GRAFANA_PORT}"
fi

echo ""
echo "=== Prometheus ==="
curl -sf "http://127.0.0.1:9090/-/ready" && echo "OK" || echo "FAIL"

echo ""
echo "=== Spring Boot (actuator) ==="
for p in 8080 8081 8082 8083; do
  if curl -sf "http://127.0.0.1:${p}/actuator/health" >/dev/null; then
    echo "  :${p} OK"
  else
    echo "  :${p} DOWN"
  fi
done

echo ""
echo "=== IP для доступа из браузера ==="
hostname -I 2>/dev/null | tr ' ' '\n' | while read -r ip; do
  [ -n "$ip" ] && echo "  http://${ip}:${GRAFANA_PORT}"
done

echo ""
echo "Prometheus targets: http://127.0.0.1:9090/targets"
echo "Если с другого ПК не открывается — откройте порт ${GRAFANA_PORT}:"
echo "  sudo ufw allow ${GRAFANA_PORT}/tcp"
