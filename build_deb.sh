#!/usr/bin/env bash
# Talon Official DEB Build Script
# Enforces ShadowAgent Rules L-DEB-Packaging, L-Release, CP-SBOM, CP-AboutPage,
# CP-DefensiveShellScripting, CP-ShellDRYAndControlFlow, CP-SupplyChainPinning-HTTPS.
#
# Change Comment (2026-12-06, v1.0.17, L-DEB-Packaging / L-Release / CP-ChangeComments):
# - Bundled `bin/extract_gnome_theme.py` into `/usr/share/talon/bin/extract_gnome_theme.py`
#   and added Python Rsvg/Cairo runtime Depends + `Recommends: gnome-cards-data` so
#   card-face theme switching works out of the box from installed `.deb` packages.
# - Bundled `COPYING.GPL3` into `/usr/share/doc/talon/copyright` and `/usr/share/talon/COPYING.GPL3`.
# - Added `--no-publish` and `--no-bump` flags, Ubuntu 24.04 `t64` GTK3/GLib dependency
#   alternatives, `--enforce-lockfile`, `--root-owner-group`, `.deb.sig` & `.deb.sha512.asc`
#   GPG signatures, `chuck_pubkey.asc`, and sorted basename `SHA256SUMS` / `SHA512SUMS`.

set -euo pipefail

export PATH="${HOME}/.local/flutter/bin:${HOME}/flutter/bin:${HOME}/.local/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"
export DEBFULLNAME="Chuck Talk"
export DEBEMAIL="chuck@nordheim.online"
export KEY_ID="chuck@nordheim.online"
readonly PACKAGE_NAME="talon"

NO_BUMP=0
NO_PUBLISH=0
for arg in "$@"; do
    case "${arg}" in
        --no-bump) NO_BUMP=1 ;;
        --no-publish) NO_PUBLISH=1 ;;
        *)
            echo "ERROR: Unknown argument '${arg}'. Supported flags: --no-bump, --no-publish" >&2
            exit 1
            ;;
    esac
done

ARCH=$(dpkg --print-architecture)
UNAME_M=$(uname -m)
case "${UNAME_M}" in
    x86_64) FLUTTER_ARCH="x64" ;;
    aarch64) FLUTTER_ARCH="arm64" ;;
    *) FLUTTER_ARCH="${UNAME_M}" ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
cd "${SCRIPT_DIR}"

command -v dpkg-deb >/dev/null 2>&1 || { echo "ERROR: dpkg-deb is required but not installed." >&2; exit 1; }
command -v gpg >/dev/null 2>&1 || { echo "ERROR: gpg is required but not installed." >&2; exit 1; }

echo "==> Extracting version..."
CURRENT_VERSION=$(grep '^version: ' pubspec.yaml | awk '{print $2}' | cut -d'+' -f1)

if [[ "${NO_BUMP}" -eq 1 ]]; then
    NEW_VERSION="${CURRENT_VERSION}"
    echo "    Using existing version: ${NEW_VERSION} (no bump requested)"
else
    IFS='.' read -r -a VERSION_PARTS <<< "${CURRENT_VERSION}"
    MAJOR="${VERSION_PARTS[0]}"
    MINOR="${VERSION_PARTS[1]}"
    PATCH="${VERSION_PARTS[2]}"

    NEW_PATCH=$((PATCH + 1))
    NEW_VERSION="${MAJOR}.${MINOR}.${NEW_PATCH}"

    echo "    Current version: ${CURRENT_VERSION}"
    echo "    New version: ${NEW_VERSION}"

    sed -i.bak "s/^version: .*/version: ${NEW_VERSION}+1/" pubspec.yaml
    rm -f pubspec.yaml.bak
    sed -i.bak "s/Version [0-9]*\.[0-9]*\.[0-9]*/Version ${NEW_VERSION}/" lib/ui/dialogs/about_dialog.dart
    rm -f lib/ui/dialogs/about_dialog.dart.bak
    if [[ -f sonar-project.properties ]]; then
        sed -i.bak "s/^sonar\.projectVersion=.*/sonar.projectVersion=${NEW_VERSION}/" sonar-project.properties
        rm -f sonar-project.properties.bak
    fi
fi

echo "==> Verifying locked dependencies and building Flutter Linux release..."
flutter pub get --enforce-lockfile
flutter build linux --release

echo "==> Generating SBOM via Syft..."
mkdir -p Audit
SYFT_BIN="syft"
if ! command -v syft >/dev/null 2>&1 && [[ -x "${HOME}/.local/bin/syft" ]]; then
    SYFT_BIN="${HOME}/.local/bin/syft"
fi
if command -v "${SYFT_BIN}" >/dev/null 2>&1 || [[ -x "${SYFT_BIN}" ]]; then
    "${SYFT_BIN}" dir:. \
        --source-name "${PACKAGE_NAME}" \
        --source-version "${NEW_VERSION}" \
        --exclude ./venv \
        --exclude ./android \
        --exclude ./ios \
        --exclude ./macos \
        --exclude ./build \
        --exclude ./packaging_output \
        --exclude ./artifacts \
        --exclude ./Audit \
        --exclude ./coverage \
        --exclude ./.scannerwork \
        --exclude ./dist \
        --exclude ./plan \
        --exclude ./.dart_tool \
        -o cyclonedx-json | sed "s|${SCRIPT_DIR}/||g; s|${SCRIPT_DIR}|.|g" > Audit/SBOM-Linux.json
    cp -f Audit/SBOM-Linux.json Audit/SBOM-Linux
    cp -f Audit/SBOM-Linux.json Audit/sbom.json
else
    echo "ERROR: syft not found; cannot generate CycloneDX SBOM." >&2
    exit 1
fi

echo "==> Preparing DEB staging area..."
TIMESTAMP=$(date +%Y%m%d%H%M%S)
BUILD_OUT_DIR="${SCRIPT_DIR}/packaging_output/deb_build_${TIMESTAMP}"
STAGING_DIR="${BUILD_OUT_DIR}/${PACKAGE_NAME}_${NEW_VERSION}_${ARCH}"
ARTIFACTS_DIR="${BUILD_OUT_DIR}/artifacts"

mkdir -p \
    "${STAGING_DIR}/DEBIAN" \
    "${STAGING_DIR}/usr/bin" \
    "${STAGING_DIR}/usr/share/${PACKAGE_NAME}/bin" \
    "${STAGING_DIR}/usr/share/applications" \
    "${STAGING_DIR}/usr/share/pixmaps" \
    "${STAGING_DIR}/usr/share/icons/hicolor/256x256/apps" \
    "${STAGING_DIR}/usr/share/doc/${PACKAGE_NAME}" \
    "${ARTIFACTS_DIR}"

APP_SOURCE="${SCRIPT_DIR}/build/linux/${FLUTTER_ARCH}/release/bundle"
if [[ ! -d "${APP_SOURCE}" ]]; then
    echo "ERROR: Build output not found at ${APP_SOURCE}" >&2
    exit 1
fi

echo "==> Structuring Package Layout..."
cp -R "${APP_SOURCE}/"* "${STAGING_DIR}/usr/share/${PACKAGE_NAME}/"
ln -sf "/usr/share/${PACKAGE_NAME}/talon" "${STAGING_DIR}/usr/bin/talon"

# Bundle GNOME card-theme extractor so card-face switching works in installed DEB packages.
if [[ -f "${SCRIPT_DIR}/bin/extract_gnome_theme.py" ]]; then
    install -m 0755 "${SCRIPT_DIR}/bin/extract_gnome_theme.py" \
        "${STAGING_DIR}/usr/share/${PACKAGE_NAME}/bin/extract_gnome_theme.py"
fi

if [[ -f "${SCRIPT_DIR}/assets/talon.png" ]]; then
    cp "${SCRIPT_DIR}/assets/talon.png" "${STAGING_DIR}/usr/share/pixmaps/talon.png"
    cp "${SCRIPT_DIR}/assets/talon.png" "${STAGING_DIR}/usr/share/icons/hicolor/256x256/apps/talon.png"
fi

if [[ -f "${SCRIPT_DIR}/COPYING.GPL3" ]]; then
    cp "${SCRIPT_DIR}/COPYING.GPL3" "${STAGING_DIR}/usr/share/doc/${PACKAGE_NAME}/copyright"
    cp "${SCRIPT_DIR}/COPYING.GPL3" "${STAGING_DIR}/usr/share/${PACKAGE_NAME}/COPYING.GPL3"
elif [[ -f "${SCRIPT_DIR}/LICENSE" ]]; then
    cp "${SCRIPT_DIR}/LICENSE" "${STAGING_DIR}/usr/share/doc/${PACKAGE_NAME}/copyright"
fi

cat <<EOF > "${STAGING_DIR}/usr/share/applications/online.nordheim.talon.desktop"
[Desktop Entry]
Version=1.0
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

INSTALLED_SIZE=$(du -sk "${STAGING_DIR}" | awk '{print $1}')
cat <<EOF > "${STAGING_DIR}/DEBIAN/control"
Package: ${PACKAGE_NAME}
Version: ${NEW_VERSION}-1
Section: games
Priority: optional
Architecture: ${ARCH}
Maintainer: ${DEBFULLNAME} <${DEBEMAIL}>
Homepage: https://nordheim.online/talon/
Installed-Size: ${INSTALLED_SIZE}
Depends: libgtk-3-0t64 | libgtk-3-0, libglib2.0-0t64 | libglib2.0-0, libc6, python3, python3-gi, gir1.2-rsvg-2.0, python3-cairo
Recommends: gnome-cards-data
Description: Talon Modernized Klondike Solitaire
 A modernized Klondike solitaire card game built with Flutter, forked from aisleriot
 to eliminate rendering glitches and support GNOME card deck themes.
 Licensed under GNU GPL-3.0-or-later.
EOF

echo "==> Building DEB Archive..."
DEB_FILE_NAME="${PACKAGE_NAME}_${NEW_VERSION}_${ARCH}.deb"
DEB_FILE="${ARTIFACTS_DIR}/${DEB_FILE_NAME}"
dpkg-deb --root-owner-group --build "${STAGING_DIR}" "${DEB_FILE}"

if [[ ! -f "${DEB_FILE}" ]]; then
    echo "ERROR: DEB file not generated." >&2
    exit 1
fi

echo "==> Generating Checksums & GPG Detached Signatures (L-DEB-Packaging)..."
(
    cd "${ARTIFACTS_DIR}"
    sha512sum "${DEB_FILE_NAME}" > "${DEB_FILE_NAME}.sha512"
    sha256sum "${DEB_FILE_NAME}" > "${DEB_FILE_NAME}.sha256"
)
gpg --batch --yes --armor --detach-sign --local-user "${KEY_ID}" --output "${DEB_FILE}.asc" "${DEB_FILE}"
gpg --batch --yes --detach-sign --local-user "${KEY_ID}" --output "${DEB_FILE}.sig" "${DEB_FILE}"
gpg --batch --yes --armor --detach-sign --local-user "${KEY_ID}" --output "${DEB_FILE}.sha512.asc" "${DEB_FILE}.sha512"
gpg --batch --yes --armor --export "${KEY_ID}" > "${ARTIFACTS_DIR}/chuck_pubkey.asc"
cp -f "${ARTIFACTS_DIR}/chuck_pubkey.asc" "${ARTIFACTS_DIR}/pubkey.asc"

echo "==> Staging Release Archive in NOBuilds directory (L-Release)..."
DATE_STR=$(date +%m-%d-%Y)
NOBUILDS_DIR="${HOME}/NOBuilds/Talon-${DATE_STR}-${NEW_VERSION}"
rm -rf "${NOBUILDS_DIR}"
mkdir -p "${NOBUILDS_DIR}"

cp -f "${ARTIFACTS_DIR}/"* "${NOBUILDS_DIR}/"
if [[ -f COPYING.GPL3 ]]; then
    cp -f COPYING.GPL3 "${NOBUILDS_DIR}/LICENSE"
elif [[ -f LICENSE ]]; then
    cp -f LICENSE "${NOBUILDS_DIR}/LICENSE"
fi
cp -f README.md "${NOBUILDS_DIR}/README.md"
cp -f Audit/SBOM-Linux.json "${NOBUILDS_DIR}/SBOM-Linux.json"
cp -f Audit/SBOM-Linux "${NOBUILDS_DIR}/SBOM-Linux"
cp -f Audit/sbom.json "${NOBUILDS_DIR}/sbom.json"
if [[ -f Audit/SBOM-macOS.json ]]; then
    cp -f Audit/SBOM-macOS.json "${NOBUILDS_DIR}/SBOM-macOS.json"
fi
if [[ -f Audit/security_report.md ]]; then
    cp -f Audit/security_report.md "${NOBUILDS_DIR}/security_report.md"
fi

echo "==> Generating Clean Source Tarball..."
tar \
    --exclude=./build \
    --exclude=./.dart_tool \
    --exclude=./.git \
    --exclude=./packaging_output \
    --exclude=./artifacts \
    --exclude=./Audit \
    --exclude=./coverage \
    --exclude=./.scannerwork \
    --exclude=./__pycache__ \
    --exclude=./bin/__pycache__ \
    -czf "${NOBUILDS_DIR}/talon_source.tar.gz" .

(
    cd "${NOBUILDS_DIR}"
    mapfile -t sum_files < <(find . -maxdepth 1 -type f ! -name 'SHA512SUMS' ! -name 'SHA256SUMS' -printf '%f\n' | LC_ALL=C sort)
    sha512sum -- "${sum_files[@]}" > SHA512SUMS
    sha256sum -- "${sum_files[@]}" > SHA256SUMS
    sha512sum -c "${DEB_FILE_NAME}.sha512"
    sha512sum -c SHA512SUMS >/dev/null
)

if [[ "${NO_PUBLISH}" -eq 1 ]]; then
    echo "==> Staged signed Talon v${NEW_VERSION} archive at ${NOBUILDS_DIR} (--no-publish)."
    exit 0
fi

command -v gh >/dev/null 2>&1 || { echo "ERROR: gh cli is required to publish release." >&2; exit 1; }

echo "==> Pushing Release to GitHub..."
git tag -a "v${NEW_VERSION}" -m "Release v${NEW_VERSION}" || true
git push origin "v${NEW_VERSION}" || true

NOTES_ARG=()
if [[ -f "Audit/release_notes_v${NEW_VERSION}.md" ]]; then
    NOTES_ARG=(--notes-file "Audit/release_notes_v${NEW_VERSION}.md")
else
    NOTES_ARG=(--notes "Talon Official Linux Release v${NEW_VERSION}")
fi

gh release create "v${NEW_VERSION}" \
    "${NOBUILDS_DIR}/${DEB_FILE_NAME}" \
    "${NOBUILDS_DIR}/${DEB_FILE_NAME}.asc" \
    "${NOBUILDS_DIR}/${DEB_FILE_NAME}.sig" \
    "${NOBUILDS_DIR}/${DEB_FILE_NAME}.sha256" \
    "${NOBUILDS_DIR}/${DEB_FILE_NAME}.sha512" \
    "${NOBUILDS_DIR}/${DEB_FILE_NAME}.sha512.asc" \
    "${NOBUILDS_DIR}/talon_source.tar.gz" \
    "${NOBUILDS_DIR}/LICENSE" \
    "${NOBUILDS_DIR}/chuck_pubkey.asc" \
    "${NOBUILDS_DIR}/pubkey.asc" \
    "${NOBUILDS_DIR}/SBOM-Linux.json" \
    "${NOBUILDS_DIR}/sbom.json" \
    "${NOBUILDS_DIR}/SHA256SUMS" \
    "${NOBUILDS_DIR}/SHA512SUMS" \
    --title "Talon Official Release v${NEW_VERSION} (Linux)" \
    "${NOTES_ARG[@]}"

echo "==> ShadowAgent Controlled Release Finished. Version ${NEW_VERSION} is Live at ${NOBUILDS_DIR}!"
