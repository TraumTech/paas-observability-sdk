#!/bin/bash
set -euo pipefail

VERSION="${1:?Usage: ./release.sh <version>  (e.g. ./release.sh v0.7.0)}"

ROOT_MODULE="github.com/TraumTech/paas-observability-sdk"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# SDK, которые НЕ зависят от других SDK (только от корневого модуля).
NON_DEFAULT_SDKS=(
  observabilitygrpc
  observabilityhttp
  observabilitymongo
  observabilitymongov2
  observabilityotel
  observabilitypgx
  observabilityprometheus
  observabilityredis
  observabilityriver
  observabilityzerolog
  observabilityfranzgo
  observabilitykafkago
  observabilitysentry
)

# SDK-зависимости default SDK (кроме корневого модуля).
DEFAULT_INTERNAL_DEPS=(
  observabilityotel
  observabilityprometheus
  observabilityzerolog
  observabilitysentry
)

ALL_SDKS=("${NON_DEFAULT_SDKS[@]}" observabilitydefault)

echo "=== Release ${VERSION} ==="

# --- Фаза 1: тег корневого пакета ---
# Идемпотентно: при запуске из CI по событию release тег корня уже создан
# самим релизом — тогда просто пропускаем создание.
echo ""
echo "--- Фаза 1: тег корневого пакета ---"
if git rev-parse -q --verify "refs/tags/${VERSION}" >/dev/null; then
  echo "  тег ${VERSION} уже существует — пропускаю создание"
else
  "${SCRIPT_DIR}/tag.sh" . "${VERSION}"
  git push origin --tags
fi

# --- Фаза 2: обновить корневую зависимость во всех SDK ---
echo ""
echo "--- Фаза 2: обновить корневую зависимость во всех SDK ---"
for sdk in "${NON_DEFAULT_SDKS[@]}"; do
  echo "  ${sdk}: go get ${ROOT_MODULE}@${VERSION}"
  (cd "${SCRIPT_DIR}/sdk/${sdk}" && go get "${ROOT_MODULE}@${VERSION}" && go mod tidy)
done

git add -A
if git diff --cached --quiet; then
  echo "  нет изменений для коммита (go.mod уже на ${VERSION})"
else
  git commit -m "release: update root dependency to ${VERSION} in non default SDKs"
  git push origin HEAD
fi

# Теги SDK ставим ТОЛЬКО после коммита обновлённых go.mod,
# иначе тег укажет на коммит со стахшей корневой зависимостью.
for sdk in "${NON_DEFAULT_SDKS[@]}"; do
  "${SCRIPT_DIR}/tag.sh" "sdk/${sdk}" "${VERSION}"
done
git push origin --tags

# --- Фаза 3: обновить SDK-зависимости в default SDK ---
echo ""
echo "--- Фаза 3: обновить SDK-зависимости в observabilitydefault ---"
# Сначала поднимаем ВСЕ зависимости (корень + внутренние SDK) до VERSION
# и только потом tidy — иначе tidy упрётся в стахшие теги внутренних SDK.
echo "  go get ${ROOT_MODULE}@${VERSION}"
(cd "${SCRIPT_DIR}/sdk/observabilitydefault" && go get "${ROOT_MODULE}@${VERSION}")
for dep in "${DEFAULT_INTERNAL_DEPS[@]}"; do
  echo "  go get ${ROOT_MODULE}/sdk/${dep}@${VERSION}"
  (cd "${SCRIPT_DIR}/sdk/observabilitydefault" && go get "${ROOT_MODULE}/sdk/${dep}@${VERSION}")
done
(cd "${SCRIPT_DIR}/sdk/observabilitydefault" && go mod tidy)

echo "  go work sync"
(cd "${SCRIPT_DIR}" && go work sync)

git add -A
if git diff --cached --quiet; then
  echo "  нет изменений для коммита (go.mod уже на ${VERSION})"
else
  git commit -m "release: update SDK dependencies to ${VERSION} in observabilitydefault"
  git push origin HEAD
fi

# --- Фаза 4: тег default SDK ---
echo ""
echo "--- Фаза 4: тег observabilitydefault ---"
"${SCRIPT_DIR}/tag.sh" "sdk/observabilitydefault" "${VERSION}"
git push origin --tags

echo ""
echo "=== Release ${VERSION} complete ==="
