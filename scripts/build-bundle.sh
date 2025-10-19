#!/bin/bash
set -e

PROJECT_ROOT="${SCRIPT_INPUT_FILE_0:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$PROJECT_ROOT"

# Find bun
BUN=$(which bun)
$BUN run hermes:build
$BUN run hermes:compile

if [ -n "$BUILT_PRODUCTS_DIR" ]; then
    cp ios/Resources/bundle.hbc "${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/"
fi
