# observabilityprometheus

Адаптер Prometheus `client_golang` к интерфейсу `observability.Metrics`.

## Использование

```go
import (
    "github.com/prometheus/client_golang/prometheus"
    "github.com/TraumTech/paas-observability-sdk/sdk/observabilityprometheus"
)

metrics := observabilityprometheus.New(prometheus.DefaultRegisterer)
```

## Создание метрик

```go
counter := metrics.Counter("http_requests_total",
    observability.WithDescription("Total HTTP requests"),
    observability.WithLabels("method", "status"),
)

histogram := metrics.Histogram("http_request_duration_seconds",
    observability.WithDescription("HTTP request duration"),
    observability.WithLabels("method", "status"),
    observability.WithBuckets([]float64{0.01, 0.05, 0.1, 0.5, 1, 5}),
)

counter.Inc(ctx, observability.KeyValue{Key: "method", Value: "GET"}, ...)
histogram.Observe(ctx, duration.Seconds(), ...)
```

Метрики создаются лениво и регистрируются в переданном `prometheus.Registerer` при первом вызове.

## Нативные гистограммы

По умолчанию гистограммы эмитят только классические бакеты (`_bucket{le=...}`).
Нативные (sparse) гистограммы включаются опционально. При включении используется
режим **dual-emission**: вместе с классическими бакетами эмитится нативное
представление с экспоненциальными бакетами. Это безопасно для существующих
дашбордов и алертов — классические бакеты сохраняются, — а бэкенды с поддержкой
нативных гистограмм (Thanos, Prometheus с `--enable-feature=native-histograms`,
Mimir) дополнительно хранят нативное представление.

```go
// По умолчанию: только классические бакеты.
metrics := observabilityprometheus.New(reg)

// Включить нативные гистограммы (dual-emission, фактор 1.1 — schema 3).
metrics := observabilityprometheus.New(reg,
    observabilityprometheus.WithNativeHistograms(),
)

// Включить с тонкой настройкой разрешения (фактор должен быть > 1; меньше — точнее).
metrics := observabilityprometheus.New(reg,
    observabilityprometheus.WithNativeHistogramBucketFactor(1.05),
)
```

Параметры по умолчанию: фактор `1.1`, лимит бакетов на серию `160`,
минимальный интервал сброса `1h` — это ограничивает рост числа бакетов при
наблюдениях с высокой дисперсией.

### Что нужно на стороне инфраструктуры

- **Скрейп через protobuf.** Нативные гистограммы передаются только в
  protobuf-формате экспозиции; `promhttp` согласует его автоматически, если
  Prometheus запрашивает (включается `--enable-feature=native-histograms`).
  Без этого скрейпер получит только классические бакеты — изменений в поведении
  не будет.
- **Хранилище.** Thanos (используемый бэкенд) хранит нативные гистограммы;
  убедитесь, что receive/store достаточно свежей версии.
- **PromQL.** Для нативных гистограмм квантиль считается без агрегации по `le`:
  `histogram_quantile(0.95, sum(rate(metric[5m])))`. Классические запросы по
  `metric_bucket`/`le` продолжают работать, пока включено dual-emission.
