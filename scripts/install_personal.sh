#!/usr/bin/env bash
set -euo pipefail

REPO="${ALTTAB_REPO:-amkulikov/alt-tab-macos}"
ZIP_URL="${ALTTAB_ZIP_URL:-https://github.com/${REPO}/releases/latest/download/AltTab.zip}"
CERT_NAME="${LOCAL_CODESIGN_CERT:-Personal macOS Local}"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
APP_DST="/Applications/AltTab.app"

TMPDIR_WORK="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_WORK"' EXIT

echo "==> Downloading AltTab.zip from $ZIP_URL"
curl -fsSL -o "$TMPDIR_WORK/AltTab.zip" "$ZIP_URL"

echo "==> Extracting AltTab.app"
ditto -x -k "$TMPDIR_WORK/AltTab.zip" "$TMPDIR_WORK/extracted"
APP_SRC="$TMPDIR_WORK/extracted/AltTab.app"
if [ ! -d "$APP_SRC" ]; then
  echo "Error: AltTab.app not found in archive" >&2
  exit 1
fi
xattr -cr "$APP_SRC"

if ! security find-identity -v -p codesigning "$KEYCHAIN" 2>/dev/null | grep -Fq "\"$CERT_NAME\""; then
  echo "==> Creating local self-signed code signing certificate '$CERT_NAME'"
  CERT_DIR="$TMPDIR_WORK/cert"
  mkdir -p "$CERT_DIR"
  cat > "$CERT_DIR/alttab.conf" <<EOL
[ req ]
distinguished_name = req_name
prompt = no
[ req_name ]
CN = $CERT_NAME
[ extensions ]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,1.3.6.1.5.5.7.3.3
1.2.840.113635.100.6.1.14=critical,DER:0500
EOL
  /usr/bin/openssl genrsa -out "$CERT_DIR/alttab.key" 2048 2>/dev/null
  /usr/bin/openssl req -x509 -new -config "$CERT_DIR/alttab.conf" -nodes \
    -key "$CERT_DIR/alttab.key" -extensions extensions -days 3650 -sha256 \
    -out "$CERT_DIR/alttab.crt"
  /usr/bin/openssl pkcs12 -export \
    -inkey "$CERT_DIR/alttab.key" -in "$CERT_DIR/alttab.crt" \
    -out "$CERT_DIR/alttab.p12" -passout pass:alttab-local-import \
    -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1

  security import "$CERT_DIR/alttab.p12" -k "$KEYCHAIN" -P alttab-local-import -T /usr/bin/codesign
  echo "==> Trusting '$CERT_NAME' for code signing (macOS may prompt for Touch ID / password)"
  security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$CERT_DIR/alttab.crt"
else
  echo "==> Reusing existing '$CERT_NAME' certificate from Keychain"
fi

cat > "$TMPDIR_WORK/entitlements.plist" <<'EOL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.security.app-sandbox</key>
	<false/>
	<key>com.apple.security.cs.disable-library-validation</key>
	<true/>
</dict>
</plist>
EOL

echo "==> Signing AltTab.app inside-out with '$CERT_NAME'"
codesign --force --timestamp=none --options runtime --sign "$CERT_NAME" \
  "$APP_SRC/Contents/Frameworks/CrashReporter.framework"
codesign --force --timestamp=none --options runtime --sign "$CERT_NAME" \
  "$APP_SRC/Contents/Frameworks/Sparkle.framework/Versions/A/Autoupdate"
codesign --force --timestamp=none --options runtime --sign "$CERT_NAME" \
  "$APP_SRC/Contents/Frameworks/Sparkle.framework/Versions/A/Updater.app"
codesign --force --timestamp=none --options runtime --sign "$CERT_NAME" \
  "$APP_SRC/Contents/Frameworks/Sparkle.framework"
codesign --force --timestamp=none --options runtime \
  --entitlements "$TMPDIR_WORK/entitlements.plist" \
  --sign "$CERT_NAME" \
  "$APP_SRC"

echo "==> Verifying signature"
codesign --verify --deep --strict "$APP_SRC"

echo "==> Stopping running AltTab (if any)"
osascript -e 'tell application "AltTab" to quit' 2>/dev/null || true
sleep 1
pkill -x AltTab 2>/dev/null || true

echo "==> Installing to $APP_DST"
rm -rf "$APP_DST"
ditto "$APP_SRC" "$APP_DST"
xattr -cr "$APP_DST"

VERSION="$(defaults read "$APP_DST/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "unknown")"
echo "==> Launching AltTab $VERSION"
open "$APP_DST"
echo "==> Done! If macOS prompts for Accessibility permission, enable AltTab in System Settings -> Privacy & Security -> Accessibility."
