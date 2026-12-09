#!/usr/bin/env bash
set -euo pipefail

# Build script de Nexus Mortis para Vercel (Linux x64).
# Instala el SDK oficial de Flutter exacto del proyecto solo si no está presente.

EXPECTED_REVISION="924134a44c189315be2148659913dda1671cbe99"
EXPECTED_CHANNEL="stable"
FLUTTER_VERSION="3.44.1"

ROOT_DIR="$(pwd)"
METADATA_FILE="$ROOT_DIR/.metadata"

if [[ ! -f "$METADATA_FILE" ]]; then
  echo "[ERROR] No se encontró .metadata en $ROOT_DIR." >&2
  exit 1
fi

DETECTED_CHANNEL="$(sed -n 's/^[[:space:]]*channel:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' "$METADATA_FILE" | head -n 1 | tr -d '\r')"
DETECTED_REVISION="$(sed -n 's/^[[:space:]]*revision:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' "$METADATA_FILE" | head -n 1 | tr -d '\r')"

if [[ -z "$DETECTED_CHANNEL" || -z "$DETECTED_REVISION" ]]; then
  echo "[ERROR] No se pudo detectar channel o revision desde .metadata." >&2
  exit 1
fi

if [[ "$DETECTED_CHANNEL" != "$EXPECTED_CHANNEL" || "$DETECTED_REVISION" != "$EXPECTED_REVISION" ]]; then
  echo "[ERROR] .metadata cambió (channel=$DETECTED_CHANNEL, revision=$DETECTED_REVISION). Actualiza FLUTTER_VERSION en scripts/vercel_build.sh antes de compilar." >&2
  exit 1
fi

echo "[Nexus Mortis Build] Proyecto verificado: Flutter $FLUTTER_VERSION ($DETECTED_CHANNEL / $DETECTED_REVISION)"

export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true

CACHE_BASE="${FLUTTER_CACHE_DIR:-$HOME/.flutter-sdk-${FLUTTER_VERSION}}"
SDK_DIR="$CACHE_BASE/flutter"
USE_SYSTEM_FLUTTER=0

if command -v flutter >/dev/null 2>&1; then
  if flutter --version 2>/dev/null | grep -q "Flutter ${FLUTTER_VERSION}"; then
    USE_SYSTEM_FLUTTER=1
    SDK_DIR="$(dirname "$(dirname "$(command -v flutter)")")"
    echo "[Nexus Mortis Build] Usando Flutter $FLUTTER_VERSION ya instalado en PATH ($SDK_DIR)."
  fi
fi

if [[ "$USE_SYSTEM_FLUTTER" -eq 0 ]]; then
  if [[ -x "$SDK_DIR/bin/flutter" ]] && "$SDK_DIR/bin/flutter" --version 2>/dev/null | grep -q "Flutter ${FLUTTER_VERSION}"; then
    echo "[Nexus Mortis Build] Reutilizando SDK cacheado en $SDK_DIR."
  else
    ARCHIVE_NAME="flutter_linux_${FLUTTER_VERSION}-${DETECTED_CHANNEL}.tar.xz"
    DOWNLOAD_URL="https://storage.googleapis.com/flutter_infra_release/releases/${DETECTED_CHANNEL}/linux/${ARCHIVE_NAME}"
    TMP_ARCHIVE="$(mktemp "/tmp/${ARCHIVE_NAME}.XXXXXX")"

    cleanup() {
      rm -f "$TMP_ARCHIVE"
    }
    trap cleanup EXIT

    echo "[Nexus Mortis Build] Descargando SDK oficial: $DOWNLOAD_URL"
    curl -fsSL --retry 3 --retry-delay 2 "$DOWNLOAD_URL" -o "$TMP_ARCHIVE"

    if [[ ! -s "$TMP_ARCHIVE" ]]; then
      echo "[ERROR] El archivo descargado está vacío o no existe: $TMP_ARCHIVE" >&2
      exit 1
    fi

    rm -rf "$SDK_DIR"
    mkdir -p "$CACHE_BASE"

    echo "[Nexus Mortis Build] Extrayendo SDK en $CACHE_BASE..."
    tar -xJf "$TMP_ARCHIVE" -C "$CACHE_BASE"

    if [[ ! -x "$SDK_DIR/bin/flutter" ]]; then
      echo "[ERROR] La extracción finalizó pero no se encontró ejecutable válido en $SDK_DIR/bin/flutter." >&2
      exit 1
    fi
  fi
  export PATH="$SDK_DIR/bin:$PATH"
fi

if command -v git >/dev/null 2>&1; then
  git config --global --add safe.directory "$SDK_DIR" 2>/dev/null || true
  git config --global --add safe.directory "$ROOT_DIR" 2>/dev/null || true
fi

flutter --version
flutter config --no-analytics >/dev/null 2>&1 || true

echo "[Nexus Mortis Build] Ejecutando flutter pub get..."
flutter pub get

echo "[Nexus Mortis Build] Compilando Web Release con CanvasKit local..."
flutter build web --release --no-web-resources-cdn

echo "[Nexus Mortis Build] Verificando artefactos en build/web..."
REQUIRED_FILES=(
  "build/web/index.html"
  "build/web/flutter_bootstrap.js"
  "build/web/main.dart.js"
  "build/web/manifest.json"
)

for file in "${REQUIRED_FILES[@]}"; do
  if [[ ! -s "$file" ]]; then
    echo "[ERROR] Falta el artefacto obligatorio o está vacío: $file" >&2
    exit 1
  fi
done

if [[ ! -d "build/web/canvaskit" ]] || ! find "build/web/canvaskit" -name "*.wasm" | grep -q .; then
  echo "[ERROR] No se encontraron binarios .wasm de CanvasKit en build/web/canvaskit." >&2
  exit 1
fi

if ! grep -q '"useLocalCanvasKit":true' "build/web/flutter_bootstrap.js"; then
  echo "[ERROR] build/web/flutter_bootstrap.js no contiene \"useLocalCanvasKit\":true." >&2
  exit 1
fi

echo "[Nexus Mortis Build] Compilación Web lista en build/web."
