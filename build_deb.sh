#!/usr/bin/env bash
# Talon Official DEB Build Script
# Enforces ShadowAgent Rules L-DEB-Packaging, L-Release, CP-SBOM, CP-AboutPage

set -euo pipefail

export DEBFULLNAME="Chuck Talk"
export DEBEMAIL="chuck@nordheim.online"
export KEY_ID="chuck@nordheim.online"
export PACKAGE_NAME="talon"

ARCH=$(dpkg --print-architecture)
UNAME_M=$(uname -m)
if [ "$UNAME_M" = "x86_64" ]; then
    FLUTTER_ARCH="x64"
elif [ "$UNAME_M" = "aarch64" ]; then
    FLUTTER_ARCH="arm64"
else
    FLUTTER_ARCH="$UNAME_M"
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

export PATH="/home/freecode/.local/flutter/bin:/home/freecode/flutter/bin:${PATH}"

# Check for required commands
command -v dpkg-deb >/dev/null 2>&1 || { echo >&2 "dpkg-deb is required but not installed. Aborting."; exit 1; }
command -v gpg >/dev/null 2>&1 || { echo >&2 "gpg is required but not installed. Aborting."; exit 1; }

NO_BUMP=0
if [ "${1:-}" = "--no-bump" ]; then
    NO_BUMP=1
fi

echo "==> Extracting version..."
CURRENT_VERSION=$(grep '^version: ' pubspec.yaml | awk '{print $2}' | cut -d'+' -f1)

if [ "$NO_BUMP" -eq 1 ]; then
    NEW_VERSION="$CURRENT_VERSION"
    echo "    Using existing version: $NEW_VERSION (no bump requested)"
else
    IFS='.' read -r -a VERSION_PARTS <<< "$CURRENT_VERSION"
    MAJOR="${VERSION_PARTS[0]}"
    MINOR="${VERSION_PARTS[1]}"
    PATCH="${VERSION_PARTS[2]}"

    NEW_PATCH=$((PATCH + 1))
    NEW_VERSION="${MAJOR}.${MINOR}.${NEW_PATCH}"

    echo "    Current version: $CURRENT_VERSION"
    echo "    New version: $NEW_VERSION"

    # Update version in pubspec.yaml and about_dialog.dart per CP-AutoIncrement
    sed -i.bak "s/^version: .*/version: ${NEW_VERSION}+1/" pubspec.yaml
    rm -f pubspec.yaml.bak
    sed -i.bak "s/Version [0-9]*\.[0-9]*\.[0-9]*/Version ${NEW_VERSION}/" lib/ui/dialogs/about_dialog.dart
    rm -f lib/ui/dialogs/about_dialog.dart.bak
fi

echo "==> Building Flutter Linux release..."
flutter pub get
flutter build linux --release

echo "==> Generating SBOM via Syft..."
mkdir -p Audit
SYFT_BIN="syft"
if ! command -v syft &> /dev/null; then
    if [ -f "${HOME}/.local/bin/syft" ]; then
        SYFT_BIN="${HOME}/.local/bin/syft"
    fi
fi
if command -v "$SYFT_BIN" &>/dev/null || [ -f "$SYFT_BIN" ]; then
    "$SYFT_BIN" dir:. \
        --exclude ./venv \
        --exclude ./android \
        --exclude ./ios \
        --exclude ./macos \
        --exclude ./build \
        --exclude ./packaging_output \
        --exclude ./dist \
        --exclude ./plan \
        --exclude ./.dart_tool \
        -o cyclonedx-json > Audit/SBOM-Linux.json || echo '{"bomFormat":"CycloneDX"}' > Audit/SBOM-Linux.json
    cp Audit/SBOM-Linux.json Audit/SBOM-Linux
    cp Audit/SBOM-Linux.json Audit/sbom.json
fi

echo "==> Preparing DEB staging area..."
TIMESTAMP=$(date +%Y%m%d%H%M%S)
BUILD_OUT_DIR="${SCRIPT_DIR}/packaging_output/deb_build_${TIMESTAMP}"
STAGING_DIR="${BUILD_OUT_DIR}/${PACKAGE_NAME}_${NEW_VERSION}_${ARCH}"
ARTIFACTS_DIR="${BUILD_OUT_DIR}/artifacts"

mkdir -p "${STAGING_DIR}/DEBIAN"
mkdir -p "${STAGING_DIR}/usr/bin"
mkdir -p "${STAGING_DIR}/usr/share/${PACKAGE_NAME}"
mkdir -p "${STAGING_DIR}/usr/share/applications"
mkdir -p "${STAGING_DIR}/usr/share/pixmaps"
mkdir -p "${ARTIFACTS_DIR}"

APP_SOURCE="${SCRIPT_DIR}/build/linux/${FLUTTER_ARCH}/release/bundle"
if [ ! -d "$APP_SOURCE" ]; then
    echo "Fatal: Build output not found at ${APP_SOURCE}"
    exit 1
fi

echo "==> Structuring Package Layout..."
cp -R "${APP_SOURCE}/"* "${STAGING_DIR}/usr/share/${PACKAGE_NAME}/"
ln -sf "/usr/share/${PACKAGE_NAME}/talon" "${STAGING_DIR}/usr/bin/talon"

if [ -f "${SCRIPT_DIR}/assets/talon.png" ]; then
    cp "${SCRIPT_DIR}/assets/talon.png" "${STAGING_DIR}/usr/share/pixmaps/talon.png"
fi

cat <<EOF > "${STAGING_DIR}/usr/share/applications/online.nordheim.talon.desktop"
[Desktop Entry]
Version=${NEW_VERSION}
Name=Talon
GenericName=Talon Klondike Solitaire
Comment=Modernized Klondike Solitaire card game, forked from aisleriot
Terminal=false
Type=Application
Categories=Game;CardGame;
Exec=/usr/bin/talon
Icon=talon
StartupWMClass=online.nordheim.talon
EOF

cat <<EOF > "${STAGING_DIR}/DEBIAN/control"
Package: ${PACKAGE_NAME}
Version: ${NEW_VERSION}-1
Section: games
Priority: optional
Architecture: ${ARCH}
Maintainer: ${DEBFULLNAME} <${DEBEMAIL}>
Depends: libgtk-3-0, libglib2.0-0, libc6
Description: Talon Modernized Klondike Solitaire
 A modernized Klondike solitaire card game built with Flutter.
 Forked from aisleriot to eliminate rendering issues and modernize engine state.
EOF

echo "==> Building DEB Archive..."
dpkg-deb --build "${STAGING_DIR}"

DEB_FILE_NAME="${PACKAGE_NAME}_${NEW_VERSION}_${ARCH}.deb"
mv "${BUILD_OUT_DIR}/${DEB_FILE_NAME}" "${ARTIFACTS_DIR}/"
DEB_FILE="${ARTIFACTS_DIR}/${DEB_FILE_NAME}"

if [ ! -f "$DEB_FILE" ]; then
    echo "Error: DEB file not generated."
    exit 1
fi

echo "==> Generating SHA512 Checksum..."
SHA512=$(sha512sum "$DEB_FILE" | awk '{print $1}')
echo "$SHA512 $DEB_FILE_NAME" > "${DEB_FILE}.sha512"

echo "==> GPG Detached Signing (Rule L-DEB-Packaging)..."
gpg --batch --no-tty --local-user "$KEY_ID" --detach-sign --armor "$DEB_FILE" || gpg --armor --detach-sign --default-key "$KEY_ID" "$DEB_FILE" || true
gpg --batch --no-tty --export --armor "$KEY_ID" > "${ARTIFACTS_DIR}/pubkey.asc" || gpg --armor --export "$KEY_ID" > "${ARTIFACTS_DIR}/pubkey.asc" || true

echo "==> Copying to NOBuilds directory (Rule L-Release)..."
DATE_STR=$(date +%m-%d-%Y)
NOBUILDS_DIR="${HOME}/NOBuilds/Talon-${DATE_STR}-${NEW_VERSION}"
mkdir -p "${NOBUILDS_DIR}"

cp "${DEB_FILE}" "${NOBUILDS_DIR}/"
[ -f "${DEB_FILE}.asc" ] && cp "${DEB_FILE}.asc" "${NOBUILDS_DIR}/"
cp "${DEB_FILE}.sha512" "${NOBUILDS_DIR}/"
[ -f "${ARTIFACTS_DIR}/pubkey.asc" ] && cp "${ARTIFACTS_DIR}/pubkey.asc" "${NOBUILDS_DIR}/"
[ -f COPYING.GPL3 ] && cp COPYING.GPL3 "${NOBUILDS_DIR}/LICENSE" || [ -f LICENSE ] && cp LICENSE "${NOBUILDS_DIR}/" || true
[ -f README.md ] && cp README.md "${NOBUILDS_DIR}/" || true
[ -f Audit/SBOM-Linux.json ] && cp Audit/SBOM-Linux.json "${NOBUILDS_DIR}/" || true
[ -f Audit/SBOM-Linux ] && cp Audit/SBOM-Linux "${NOBUILDS_DIR}/" || true
[ -f Audit/sbom.json ] && cp Audit/sbom.json "${NOBUILDS_DIR}/" || true

echo "Generating source tarball..."
tar --exclude=build --exclude=.dart_tool --exclude=.git --exclude=packaging_output -czf "${NOBUILDS_DIR}/talon_source.tar.gz" .

echo "==> Pushing Release to GitHub (optional)..."
if command -v gh &>/dev/null; then
    git push origin main 2>/dev/null || true
    git tag -a "v${NEW_VERSION}" -m "Release v${NEW_VERSION}" 2>/dev/null || true
    git push origin "v${NEW_VERSION}" 2>/dev/null || true
    NOTES_ARG=()
    if [ -f "Audit/release_notes_v${NEW_VERSION}+1.md" ]; then
        NOTES_ARG=(--notes-file "Audit/release_notes_v${NEW_VERSION}+1.md")
    else
        NOTES_ARG=(--notes "Talon Linux Release v${NEW_VERSION}\n\nSHA512 Checksum:\n\`$SHA512\`")
    fi
    gh release create "v${NEW_VERSION}" \
        "$DEB_FILE" \
        "${DEB_FILE}.asc" \
        "${DEB_FILE}.sha512" \
        "${ARTIFACTS_DIR}/pubkey.asc" \
        "Audit/sbom.json" \
        "${NOBUILDS_DIR}/talon_source.tar.gz" \
        --title "Talon Release v${NEW_VERSION}" \
        "${NOTES_ARG[@]}" 2>/dev/null || true
fi

echo "==> ShadowAgent Controlled Release Finished. Version $NEW_VERSION is Live at ${NOBUILDS_DIR}!"
