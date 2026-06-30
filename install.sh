#!/usr/bin/env bash
set -euo pipefail

APP_NAME="NetPin"
REPO="${NETPIN_REPO:-BenGuanRan/NetPin}"
INSTALL_DIR="${NETPIN_INSTALL_DIR:-$HOME/Applications}"
TMP_DIR="$(mktemp -d)"

usage() {
  cat <<USAGE
NetPin installer

Usage:
  install.sh              Install or update NetPin
  install.sh --uninstall  Remove NetPin
  install.sh --help       Show help

Environment:
  NETPIN_REPO             GitHub repo, default: BenGuanRan/NetPin
  NETPIN_INSTALL_DIR      Install dir, default: ~/Applications
USAGE
}

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

uninstall() {
  local app_path="$INSTALL_DIR/$APP_NAME.app"
  if [[ -d "$app_path" ]]; then
    echo "Removing $app_path"
    rm -rf "$app_path"
  else
    echo "$APP_NAME is not installed at $app_path"
  fi
}

case "${1:-}" in
  --help|-h)
    usage
    exit 0
    ;;
  --uninstall)
    uninstall
    exit 0
    ;;
  "")
    ;;
  *)
    echo "Unknown option: $1"
    usage
    exit 1
    ;;
esac

arch="$(uname -m)"
case "$arch" in
  arm64) asset="$APP_NAME-macOS-arm64.zip" ;;
  x86_64) asset="$APP_NAME-macOS-x86_64.zip" ;;
  *) echo "Unsupported architecture: $arch"; exit 1 ;;
esac

url="https://github.com/$REPO/releases/latest/download/$asset"
app_path="$INSTALL_DIR/$APP_NAME.app"

echo "Downloading $APP_NAME from $url"
curl -fL "$url" -o "$TMP_DIR/$asset"

echo "Installing to $INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
unzip -q "$TMP_DIR/$asset" -d "$TMP_DIR"

if [[ ! -d "$TMP_DIR/$APP_NAME.app" ]]; then
  echo "Archive does not contain $APP_NAME.app"
  exit 1
fi

if [[ -d "$app_path" ]]; then
  rm -rf "$app_path"
fi

mv "$TMP_DIR/$APP_NAME.app" "$app_path"
xattr -dr com.apple.quarantine "$app_path" 2>/dev/null || true

echo "Launching $APP_NAME"
open "$app_path"
echo "$APP_NAME installed successfully."
