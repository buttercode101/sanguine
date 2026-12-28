#!/usr/bin/env sh
# Sanguine install script — downloads the latest release binary from GitHub.
# Usage:
#   curl -fsSL https://github.com/buttercode101/sanguine/releases/latest/download/install.sh | sh
set -eu

REPO="buttercode101/sanguine"
GITHUB_API="${GITHUB_API:-https://api.github.com}"
BIN_NAME="sanguine"

# Map uname output to release asset suffixes that match the CI artifacts.
os="$(uname -s | tr '[:upper:]' '[:lower:]')"
arch="$(uname -m)"

case "$os" in
  linux) os=linux ;;
  darwin) os=macos ;;
  *) echo "Unsupported OS: $os"; exit 1 ;;
esac

case "$arch" in
  x86_64|amd64) arch=x86_64 ;;
  aarch64|arm64) arch=arm64 ;;
  *) echo "Unsupported arch: $arch"; exit 1 ;;
esac

tag="latest"

# Resolve the latest tag (handles pre-release vs latest).
if command -v curl >/dev/null 2>&1; then
  resolved="$(curl -fsSL "${GITHUB_API}/repos/${REPO}/releases/latest" 2>/dev/null \
    | grep '"tag_name"' | sed -E 's/.*"tag_name": "?([^",]+)".*/\1/' || true)"
  if [ -n "$resolved" ]; then tag="$resolved"; fi
elif command -v wget >/dev/null 2>&1; then
  resolved="$(wget -qO- "${GITHUB_API}/repos/${REPO}/releases/latest" 2>/dev/null \
    | grep '"tag_name"' | sed -E 's/.*"tag_name": "?([^",]+)".*/\1/' || true)"
  if [ -n "$resolved" ]; then tag="$resolved"; fi
fi

asset="${BIN_NAME}-${os}-${arch}"
url="https://github.com/${REPO}/releases/download/${tag}/${asset}"

echo "Installing ${asset} (tag ${tag}) into PATH..."

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

if command -v curl >/dev/null 2>&1; then
  curl -fsSL -o "${tmpdir}/${BIN_NAME}" "$url"
elif command -v wget >/dev/null 2>&1; then
  wget -qO "${tmpdir}/${BIN_NAME}" "$url"
else
  echo "curl or wget required"; exit 1
fi

chmod +x "${tmpdir}/${BIN_NAME}"

# Pick install location.
if [ -d "${HOME}/.local/bin" ] || command -v realpath >/dev/null 2>&1; then
  :
fi
install_dir="${HOME}/.local/bin"
mkdir -p "$install_dir"
cp "${tmpdir}/${BIN_NAME}" "${install_dir}/${BIN_NAME}"
chmod +x "${install_dir}/${BIN_NAME}"

echo "Installed ${BIN_NAME} to ${install_dir}/${BIN_NAME}"
case ":$PATH:" in
  *":$install_dir:"*) ;;
  *) echo "NOTE: add ${install_dir} to your PATH, e.g.:"; echo "  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

echo "Run: ${BIN_NAME}"
"${install_dir}/${BIN_NAME}" --version
