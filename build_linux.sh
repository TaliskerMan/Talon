#!/usr/bin/env bash
# Talon Linux Build Script

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

echo "==> Building Talon Linux release..."
flutter pub get
flutter build linux --release

echo "==> Linux build complete!"
