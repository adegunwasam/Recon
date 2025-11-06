#!/usr/bin/env bash
# tools/setup_tools.sh
# Lightweight installer to populate this repo with common recon tool binaries (lab use only).
# Usage: sudo ./tools/setup_tools.sh   # some installs need root
set -euo pipefail

echo "=== Recon tools installer (lab-only) ==="
OS=""
PKG=""
if command -v apt >/dev/null 2>&1; then
  OS="debian"
  PKG="apt"
elif command -v dnf >/dev/null 2>&1; then
  OS="fedora"
  PKG="dnf"
elif command -v yum >/dev/null 2>&1; then
  OS="rhel"
  PKG="yum"
elif command -v brew >/dev/null 2>&1; then
  OS="mac"
  PKG="brew"
else
  echo "Unsupported package manager. Install dependencies manually (git, curl, wget, jq, nmap, unzip, go, python3, pip)."
  exit 1
fi

echo "Detected package manager: $PKG"

install_pkgs_debian() {
  sudo apt update
  sudo apt install -y git curl wget jq unzip nmap python3 python3-pip build-essential
  # masscan
  sudo apt install -y masscan || true
}
install_pkgs_fedora() {
  sudo dnf install -y git curl wget jq unzip nmap python3 python3-pip gcc make
}
install_pkgs_mac() {
  brew install git curl wget jq nmap python3
  # masscan may not be available via brew by default
}

echo "Installing system packages (may prompt for sudo)..."
case "$PKG" in
  apt) install_pkgs_debian ;;
  dnf|yum) install_pkgs_fedora ;;
  brew) install_pkgs_mac ;;
esac

# Python tools (user scope)
echo "Installing Python packages..."
python3 -m pip install --user theHarvester requests dnspython tldextract

# Check for Go; many modern recon tools are Go-based
if ! command -v go >/dev/null 2>&1; then
  echo ""
  echo "WARNING: go not found. Many tools below require Go (>=1.18)."
  echo "If you want the script to auto-install Go, install it manually or use your OS package manager, then re-run this script."
  echo ""
else
  GOPATH="${GOPATH:-$HOME/go}"
  export PATH="$PATH:$GOPATH/bin:$(go env GOPATH 2>/dev/null)/bin"

  echo "Installing Go-based recon tools (into \$GOPATH/bin)..."
  # ProjectDiscovery / common tools - pinned to @latest for simplicity
  go install github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest
  go install github.com/OWASP/Amass/v3/...
  go install github.com/projectdiscovery/httpx/cmd/httpx@latest
  go install github.com/projectdiscovery/dnsx/cmd/dnsx@latest
  go install github.com/projectdiscovery/naabu/v2/cmd/naabu@latest
  go install github.com/projectdiscovery/nuclei/v2/cmd/nuclei@latest
  go install github.com/projectdiscovery/chaos-client/cmd/chaos@latest
  go install github.com/lc/gau/v2/cmd/gau@latest
  # optional: golang-based subdomain discovery alternatives
  go install github.com/tomnomnom/assetfinder@latest
fi

# Optionally download/amass release binary if go not desired / amass too heavy
AMASS_BIN="./tools/amass"
if ! command -v amass >/dev/null 2>&1 && [ ! -f "$AMASS_BIN" ]; then
  echo "Attempting to download amass release (prebuilt) into tools/ (best-effort)..."
  TMP="/tmp/amass_download"
  mkdir -p "$TMP"
  # Try a known GitHub releases pattern (best-effort) - user may need to update if OS mismatches
  if [ "$(uname -s)" = "Linux" ]; then
    URL="https://github.com/OWASP/Amass/releases/latest/download/amass_linux_amd64.zip"
  elif [ "$(uname -s)" = "Darwin" ]; then
    URL="https://github.com/OWASP/Amass/releases/latest/download/amass_darwin_amd64.zip"
  else
    URL=""
  fi
  if [ -n "$URL" ]; then
    echo "Downloading $URL ..."
    curl -L -o "$TMP/amass.zip" "$URL" || true
    unzip -o "$TMP/amass.zip" -d "$TMP" || true
    if [ -f "$TMP/amass" ]; then
      mv "$TMP/amass" "$AMASS_BIN"
      chmod +x "$AMASS_BIN"
      echo "amass downloaded to $AMASS_BIN (add to PATH or call directly)."
    fi
  fi
fi

# Create a small README for tools directory
TOOLS_README="./tools/README.md"
cat > "$TOOLS_README" <<'README'
# tools/
This directory contains setup helpers and notes for reconnaissance tooling (lab-only).

Installed:
- Python: theHarvester, requests, dnspython, tldextract
- Go-based: subfinder, httpx, dnsx, naabu, nuclei, gau, chaos (if Go available)
- System: nmap, masscan (if available), jq, curl, wget

Notes:
- Add $GOPATH/bin (usually ~/go/bin) to your PATH to run go-installed tools.
- Amass: large tool; may be installed via package manager or downloaded from releases.
- Use these tools only on authorized targets.

README

echo "=== Done. Tools helper populated. ==="
echo "Next steps:"
echo "- Ensure your PATH includes: \$HOME/.local/bin and \$(go env GOPATH 2>/dev/null)/bin (if using Go)."
echo "- Run 'subfinder -h' 'httpx -h' etc. to validate installs."
