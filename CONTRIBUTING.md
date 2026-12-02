# Contributing

## Структура проекта

```
observability/                        # Корневой модуль — интерфейсы (Logger, Metrics, Tracer)
├── apitest/                          # Mock-реализации для тестирования
├── sdk/
│   ├── observabilitydefault/         # Observer с реализациями по умолчанию
│   ├── observabilityzerolog/         # Logger → zerolog
│   ├── observabilityprometheus/      # Metrics → Prometheus
│   ├── observabilityotel/            # Tracer → OpenTelemetry
│   ├── observabilitygrpc/            # gRPC интерсепторы
│   ├── observabilityhttp/            # HTTP middleware
│   ├── observabilitymongo/           # MongoDB monitor (mongo-driver v1)
│   ├── observabilitymongov2/         # MongoDB monitor (mongo-driver/v2)
│   ├── observabilitypgx/             # PostgreSQL tracer (pgx/v5)
│   ├── observabilityredis/           # Redis hook
│   ├── observabilityfranzgo/         # Kafka producer/consumer + hooks (franz-go)
│   └── observabilitysentry/          # Ошибки/breadcrumbs из логов → Sentry
├── go.work                           # Go workspace для мульти-модульной разработки
└── tag.sh                            # Создание git-тегов
```

Каждый пакет в `sdk/` — отдельный Go-модуль со своим `go.mod`.

## Локальная разработка

`go.work` закоммичен в репозиторий — Go резолвит зависимости между модулями локально, без обращения к GitLab. После клона всё работает сразу.

### Сборка и проверка

```bash
# Все модули
go build ./... ./sdk/observabilityredis/... ./sdk/observabilitygrpc/... # и т.д.
go vet ./... ./sdk/observabilityredis/... ./sdk/observabilitygrpc/...

# Один модуль
cd sdk/observabilityredis && go build ./... && go vet ./...
```

## Добавление нового SDK

Пример: добавление SDK для Kafka.

### 1. Создать директорию и go.mod

```bash
mkdir sdk/observabilityfranzgo
```

```
# sdk/observabilityfranzgo/go.mod
module github.com/TraumTech/paas-observability-sdk/sdk/observabilityfranzgo

go 1.24

require (
    github.com/segmentio/kafka-go v0.4.40
    github.com/TraumTech/paas-observability-sdk v0.0.1-TEB-2273
)
```

### 2. Имя пакета = имя директории

```go
package observabilityfranzgo
```

Это обязательное правило — без него потребителям придётся использовать import-алиасы.

### 3. Структура файлов

Стандартный набор для SDK:

| Файл                                       | Содержимое                    |
|--------------------------------------------|-------------------------------|
| `hook.go` / `middleware.go` / `monitor.go` | Точка входа, конструктор      |
| `tracing.go`                               | Создание спанов               |
| `logging.go`                               | Структурированное логирование |
| `metrics.go`                               | Счётчики и гистограммы        |

Конструктор принимает `observability.Observer` (интерфейс, наследующий `Logger`, `Metrics`, `Tracer`):

```go
func NewHook(obs observability.Observer) *Hook {
    return &Hook{
        logging: newLoggingCollector(obs),
        metrics: newMetricsCollector(obs),
        tracer:  newTracingCollector(obs),
    }
}
```

### 4. Добавить в go.work

```bash
go work use ./sdk/observabilityfranzgo
```

### 5. Проверить

```bash
cd sdk/observabilityfranzgo && go build ./... && go vet ./...
```

## Версии зависимостей

**Указывайте минимальную совместимую версию** внешней библиотеки, а не последнюю.

Go использует MVS (Minimum Version Selection) — при сборке выбирается максимум из версий, указанных приложением и нашим SDK. Если мы требуем `go-redis v9.7.3`, а у пользователя `v9.6.0`, Go принудительно повысит версию в приложении.

Правила:
- Требуйте минимальную версию, в которой есть нужные вам API
- Проверяйте сборку: `go mod tidy && go build ./...`
- Не обновляйте зависимости без причины

Текущие минимальные версии:

| SDK                     | Зависимость                  | Минимальная версия               |
|-------------------------|------------------------------|----------------------------------|
| observabilityredis      | `go-redis/v9`                | v9.0.2                           |
| observabilitygrpc       | `google.golang.org/grpc`     | v1.60.0                          |
| observabilityprometheus | `prometheus/client_golang`   | v1.20.4                          |
| observabilityotel       | `otel` + `otel/trace`        | v1.21.0                          |
| observabilitydefault    | `otlptracegrpc`              | v1.21.0                          |
| observabilitymongo      | `mongo-driver`               | v1.12.0                          |
| observabilitymongov2    | `mongo-driver/v2`            | v2.0.0                           |
| observabilitypgx        | `pgx/v5`                     | v5.0.0                           |
| observabilityfranzgo    | `twmb/franz-go`              | v1.20.7                          |
| observabilitykafkago    | `segmentio/kafka-go`         | v0.4.49                          |
| observabilityriver      | `riverqueue/river/rivertype` | v0.30.2 (последняя на `go 1.24`) |
| observabilitysentry     | `getsentry/sentry-go`        | v0.39.0                          |

## Версионирование и теги

Каждый модуль версионируется **независимо**. Поправил один SDK — тегируешь только его.

### Формат тегов

```
v0.1.0                                  # корневой модуль
sdk/observabilityredis/v0.1.1           # SDK
sdk/observabilitydefault/v0.1.0         # default
```

### Процесс выпуска

```bash
# 1. Внести изменения, закоммитить
git add -A && git commit -m "fix: observabilityredis duration metric"

# 2. Создать тег
./tag.sh sdk/observabilityredis v0.1.1

# 3. Запушить
git push origin <branch> --tags
```

### Когда обновлять корневой модуль

Корневой модуль (`observability`) содержит интерфейсы. При его изменении:

1. Выпустить новую версию корня: `./tag.sh . v0.2.0`
2. Обновить `require` в зависимых SDK:
   ```
   require .../.../observability v0.2.0
   ```
3. Выпустить новые версии обновлённых SDK

Если изменение только внутри SDK — другие модули трогать не нужно.

## Соглашения

### Трассировка
- Используйте `SpanKindClient` для исходящих вызовов (DB, HTTP client, gRPC client)
- Используйте `SpanKindServer` для входящих запросов
- `db.system`, `db.operation` — стандартные атрибуты для баз данных
- Ошибки-не-ошибки (например `redis.Nil`) не должны помечать span как Error

### Логирование
- Успех → `Info`, ошибка → `Error`
- Поля: `db.system`, `db.operation`, `db.duration`, `error`

### Метрики
- Counter `*_total` + Histogram `*_duration_seconds` — стандартная пара
- Labels: `command`/`method`, `status` (`ok`/`error`)
- Buckets: `{0.001, 0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10}`
