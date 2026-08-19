# Мониторинг Eco (Prometheus + Grafana + Loki)

Стек для диагностики «работает через раз», 504 Gateway Timeout и медленных запросов к БД.

## Что включено

| Компонент | Порт | Назначение |
|-----------|------|------------|
| **Grafana** | http://localhost:13030 | Дашборды, логи (login: `admin` / `admin`) |
| **Prometheus** | http://localhost:9090 | Сбор метрик |
| **Loki** | http://localhost:3100 | Хранение логов |
| **postgres_exporter** | 9187–9190 | Метрики PostgreSQL (по одной БД на сервис) |

Spring Boot сервисы отдают метрики на `/actuator/prometheus` и пишут логи в `logs/application.log`.

## Быстрый старт

### 1. Запустите backend-сервисы (на хосте)

```powershell
# РХЗО — порт 8080
cd eco_service && .\gradlew.bat bootRun

# РОО — порт 8081 (magasin-factory)
cd Eco_back_POO && .\gradlew.bat bootRun

# РОИО — 8082, внесение — 8083
```

Проверка метрик:
- http://localhost:8081/actuator/health
- http://localhost:8081/actuator/prometheus

### 2. Запустите PostgreSQL (если в Docker)

```powershell
cd Eco_back_POO && docker compose up -d postgres
# Аналогично для других модулей
```

### 3. Запустите мониторинг

```powershell
cd monitoring
docker compose up -d
```

Откройте Grafana: http://localhost:13030 → Dashboard **Eco Services Overview**.

## Доступ на сервере (удалённо)

### Диагностика: команды только на test-server (не с vbox/ПК)

```bash
# 1. IP сервера
hostname -I

# 2. Grafana локально и по LAN IP (оба на test-server!)
curl -I http://127.0.0.1:13030/login
curl -I http://192.168.100.55:13030/login   # подставьте IP из hostname -I

# 3. На каком интерфейсе слушает порт
ss -tlnp | grep 13030
docker port monitoring-grafana-1 2>/dev/null || docker port monitoring_grafana_1
```

| curl 127.0.0.1 | curl LAN IP | ss показывает | Причина |
|----------------|-------------|---------------|---------|
| 200 | FAIL | 127.0.0.1:13030 | Docker слушает только localhost → `docker compose down && up -d` с `0.0.0.0:13030` |
| 200 | 200 | 0.0.0.0:13030 | На сервере OK → проблема сети между ПК и сервером |
| FAIL | FAIL | — | Grafana не запущен |

### Если с ПК/vbox timeout, а на test-server LAN IP работает

Проверьте маршрут: `ping 192.168.100.55`, `Test-NetConnection -Port 13030` (Windows).

### SSH-туннель (обход, если LAN не пускает)

```powershell
ssh -L 13030:127.0.0.1:13030 testsoft@192.168.100.55
```

Браузер: http://localhost:13030

## Что смотреть при 504 на `/api/magasin-factory`

1. **Grafana → панель «Сервисы (up)»** — `eco-poo` должен быть UP. Если DOWN — Spring на 8081 не запущен или недоступен из Docker (`host.docker.internal`).

2. **Медленные запросы p95** — если `/api/magasin-factory` > 60 сек, nginx отдаёт 504. Смотрите рост времени ответа.

3. **HikariCP pending** — если растёт очередь на соединение с БД, PostgreSQL перегружен или завис.

4. **Логи (Loki)** — фильтр по `magasin-factory`, `ERROR`, `timeout`.

5. **Фронт и nginx** — запросы РОО идут через `/api-poo/`, не `/api/`:
   - браузер: `/api-poo/magasin-factory?...`
   - nginx проксирует на `host.docker.internal:8081`

   Если в ошибке указан путь `GET /api/magasin-factory` без `-poo`, проверьте что в UI выбран модуль **РОО** (`setApiModule('roo')`).

## Порты PostgreSQL (для postgres_exporter)

| Сервис | Порт на хосте | База |
|--------|---------------|------|
| eco_service | 5438 | eco_postgres |
| Eco_back_POO | 5439 | eco_postgres_POO |
| Eco_back_PONOd | 5440 | eco_postgres_PONOd |
| Eco_back_PONOinput | 5441 | eco_postgres_PONOinput |

Если пароль/порт другие — измените `DATA_SOURCE_NAME` в `monitoring/docker-compose.yml`.

## Логи

Файлы: `{модуль}/logs/application.log`  
Promtail читает их и отправляет в Loki. После первого запуска Spring создаст каталог `logs/` автоматически.

## Остановка

```powershell
cd monitoring
docker compose down
```
