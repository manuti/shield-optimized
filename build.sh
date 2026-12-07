#!/bin/bash
# Build script for shield-optimized Magisk module
# Generates flashable ZIP in ./out/

set -euo pipefail

MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${MODULE_DIR}/out"
MODULE_ID="shield-optimized"
VERSION="1.0"
VERSION_CODE="1"

ZIP_NAME="${MODULE_ID}-v${VERSION}.zip"

echo "========================================"
echo "Building ${MODULE_ID} v${VERSION} (code ${VERSION_CODE})"
echo "========================================"

# Limpiar y crear directorio de salida
rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}"

# Crear estructura temporal
TMP_DIR=$(mktemp -d)
MODULE_TMP="${TMP_DIR}/${MODULE_ID}"
mkdir -p "${MODULE_TMP}"

# Copiar archivos del módulo
cp "${MODULE_DIR}/module.prop" "${MODULE_TMP}/"
cp "${MODULE_DIR}/service.sh" "${MODULE_TMP}/"
mkdir -p "${MODULE_TMP}/service.d"

# Verificar que service.sh es ejecutable
chmod +x "${MODULE_TMP}/service.sh"

# Crear ZIP (formato Magisk: módulo en raíz del ZIP)
cd "${TMP_DIR}"
zip -r9 "${OUT_DIR}/${ZIP_NAME}" "${MODULE_ID}/"

# Limpiar
rm -rf "${TMP_DIR}"

# Verificar
echo ""
echo "✅ Build completado:"
echo "   ${OUT_DIR}/${ZIP_NAME}"
ls -lh "${OUT_DIR}/${ZIP_NAME}"

# Verificar contenido
echo ""
echo "Contenido del ZIP:"
unzip -l "${OUT_DIR}/${ZIP_NAME}"