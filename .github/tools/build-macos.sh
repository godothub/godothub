#!/usr/bin/env bash
set -euo pipefail

output_dir=${1:?需要指定产物目录}
: "${RELEASE_VERSION:?缺少发布版本号}"
: "${MACOS_SIGNING_P12_BASE64:?缺少 MACOS_SIGNING_P12_BASE64}"
: "${MACOS_SIGNING_P12_PASSWORD:?缺少 MACOS_SIGNING_P12_PASSWORD}"
: "${MACOS_NOTARY_APPLE_ID:?缺少 MACOS_NOTARY_APPLE_ID}"
: "${MACOS_NOTARY_APP_PASSWORD:?缺少 MACOS_NOTARY_APP_PASSWORD}"

signing_dir=$(mktemp -d "$RUNNER_TEMP/godothub-signing-XXXXXXXX")
keychain="$signing_dir/release.keychain-db"
trap 'security delete-keychain "$keychain" 2>/dev/null || true; rm -rf -- "$signing_dir"' EXIT
keychain_password=$(openssl rand -hex 32)
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 7200 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"

printf '%s' "$MACOS_SIGNING_P12_BASE64" | base64 --decode > "$signing_dir/identity.p12"
security import "$signing_dir/identity.p12" -f pkcs12 -P "$MACOS_SIGNING_P12_PASSWORD" \
    -k "$keychain" -T /usr/bin/codesign
rm "$signing_dir/identity.p12"
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null

if ! security find-identity -v -p codesigning "$keychain" | grep -F 'Developer ID Application:' >/dev/null; then
    curl -fsSL https://images.apple.com/certificateauthority/DeveloperIDG2CA.cer -o "$signing_dir/DeveloperIDG2CA.cer"
    security import "$signing_dir/DeveloperIDG2CA.cer" -k "$keychain"
fi
export GODOTHUB_MACOS_CERTIFICATE="$signing_dir/Developer-ID-Application.cer"
export GODOTHUB_MACOS_KEYCHAIN="$keychain"
security find-certificate -c 'Developer ID Application:' -p "$keychain" \
    | openssl x509 -outform DER -out "$GODOTHUB_MACOS_CERTIFICATE"
xcrun notarytool store-credentials godothub-notary --keychain "$keychain" \
    --apple-id "$MACOS_NOTARY_APPLE_ID" --team-id ZTKKUU3679 --password "$MACOS_NOTARY_APP_PASSWORD"
unset MACOS_SIGNING_P12_BASE64 MACOS_SIGNING_P12_PASSWORD MACOS_NOTARY_APPLE_ID MACOS_NOTARY_APP_PASSWORD

./tool/build_macos_dmg.sh --output-dir "$signing_dir/build"
dmg=$(find "$signing_dir/build" -mindepth 2 -maxdepth 2 -type f \
    -name "godothub-$RELEASE_VERSION-macos-universal.dmg" -print -quit)
if [[ -z $dmg ]]; then
    echo '::error::找不到与输入版本对应的 Universal DMG。'
    exit 1
fi
mkdir -p "$output_dir"
cp "$dmg" "$output_dir/"
