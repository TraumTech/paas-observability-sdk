# observabilitydefault

Observer со стандартными реализациями: zerolog логгер, Prometheus метрики, OpenTelemetry трейсер (OTLP gRPC).

## Использование

```go
import "github.com/TraumTech/paas-observability-sdk/sdk/observabilitydefault"

ctx, cancel := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
defer cancel()

obs, err := observabilitydefault.New("my-service", "production")
go obs.Run(ctx)
```

С явной конфигурацией:

```go
obs, err := observabilitydefault.New("my-service", "production",
    observabilitydefault.WithLogLevel(observability.LevelDebug),
    observabilitydefault.WithLogEncoding(observability.LogEncodingPlain),
    observabilitydefault.WithTraceSampleRate(0.1), // 10% трассировок
    observabilitydefault.WithTracer(otelTracer),
    observabilitydefault.WithMetricsPort("9090"),
)
```

## Переменные окружения

Приоритет: опция > переменная окружения > значение по умолчанию.

| Переменная                                | Описание                                               | По умолчанию     |
|-------------------------------------------|--------------------------------------------------------|------------------|
| `OBSERVABILITY_LOG_LEVEL`                 | Уровень логирования (`DEBUG`, `INFO`, `WARN`, `ERROR`) | `INFO`           |
| `OBSERVABILITY_LOG_ENCODING`              | Формат логов (`JSON`, `PLAIN`)                         | `JSON`           |
| `OBSERVABILITY_METRICS_PORT`              | Порт Prometheus HTTP сервера                           | `8003`           |
| `OBSERVABILITY_METRICS_PATH`              | Путь endpoint метрик                                   | `/metrics`       |
| `OBSERVABILITY_METRICS_NATIVE_HISTOGRAMS` | Native histograms для гистограмм (`true`/`false`)      | `false`          |
| `OBSERVABILITY_METRICS_VM_HISTOGRAMS`     | Гистограммы в формате VictoriaMetrics — vmrange-бакеты вместо классических `le` (`true`/`false`) | `false`          |
| `OBSERVABILITY_TRACE_SAMPLE_RATE`         | Доля сэмплирования трассировок (`0.0`–`1.0`)           | `1.0`            |
| `OBSERVABILITY_OTLP_GRPC_ENDPOINT`        | Адрес OTLP gRPC collector                              | `localhost:4317` |
| `OBSERVABILITY_OTLP_GRPC_INSECURE`        | Отключить TLS (`true`)                                 | —                |
| `OBSERVABILITY_OTLP_GRPC_HEADERS`         | Заголовки (`key=value,key2=value2`)                    | —                |

Если `OBSERVABILITY_OTLP_GRPC_*` не заданы, exporter использует стандартные OTel env vars (`OTEL_EXPORTER_OTLP_*`) как fallback.

## Сэмплирование трассировок

Используется `ParentBased(TraceIDRatioBased(rate))`:
- Входящие трейсы наследуют решение родительского сервиса
- Для корневых спанов (без родителя) применяется `TraceIDRatioBased` с указанной долей

При `rate=0.1` примерно 10% корневых трейсов будут записаны. Дочерние спаны всегда следуют решению родителя.

## Lifecycle

- `New()` — только конфигурирует компоненты, без запуска фоновых сервисов
- `Run(ctx)` — запускает Prometheus HTTP сервер в горутине; при завершении ctx автоматически останавливает сервер и TracerProvider

## Создание Observer вручную

Если стандартные реализации не подходят, можно собрать Observer из компонентов:

```go
import (
    "github.com/TraumTech/paas-observability-sdk"
    "github.com/TraumTech/paas-observability-sdk/sdk/observabilityzerolog"
    "github.com/TraumTech/paas-observability-sdk/sdk/observabilityprometheus"
    "github.com/TraumTech/paas-observability-sdk/sdk/observabilityotel"
)

logger := observabilityzerolog.New(zerologInstance)
metrics := observabilityprometheus.New(prometheus.DefaultRegisterer)
tracer := observabilityotel.New(otelTracer)

obs := observability.New("my-service", "production", logger, metrics, tracer)
```
