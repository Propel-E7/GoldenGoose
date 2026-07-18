#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_FILE="$SCRIPT_DIR/packages-fedora.txt"

if [[ $(id -u) -eq 0 ]]; then
  echo "Please run this script as a regular user. It will use sudo when needed."
  exit 1
fi

if [[ ! -f /etc/os-release ]]; then
  echo "Unable to detect the operating system."
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release

if [[ "$ID" != "fedora" ]]; then
  echo "This installer is designed for Fedora. Detected: $ID"
  exit 1
fi

echo "Updating Fedora packages..."
sudo dnf upgrade -y

echo "Installing base packages from $PACKAGES_FILE..."
mapfile -t packages < <(grep -vE '^\s*(#|$)' "$PACKAGES_FILE")
for pkg in "${packages[@]}"; do
  echo "Installing $pkg..."
  if ! sudo dnf install -y "$pkg"; then
    echo "Skipping $pkg because it was not available or could not be installed."
  fi
done

echo "Installing dnf plugins..."
sudo dnf install -y dnf-plugins-core

echo "Enabling RPM Fusion repositories..."
sudo dnf install -y \
  "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
  "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"

echo "Adding Microsoft VS Code repository..."
sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
sudo tee /etc/yum.repos.d/vscode.repo >/dev/null <<'EOF'
[name=Visual Studio Code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
EOF

echo "Adding Brave repository..."
sudo dnf config-manager --add-repo https://brave.com/linux/brave-core.repo

echo "Adding Spotify repository..."
sudo dnf config-manager --add-repo=https://negativo17.org/repos/fedora-spotify.repo

echo "Adding NordVPN repository..."
sudo dnf config-manager --add-repo=https://repo.nordvpn.com/yum/nordvpn/fedora/nordvpn.repo
sudo rpm --import https://repo.nordvpn.com/gpg/nordvpn_public.asc

ensure_snap() {
  if command -v snap >/dev/null 2>&1; then
    return 0
  fi

  echo "Installing snapd so Snap-based apps can be installed..."
  if ! sudo dnf install -y snapd; then
    echo "Unable to install snapd via dnf."
    return 1
  fi

  sudo systemctl enable --now snapd || true
  sudo ln -s /var/lib/snapd/snap /snap || true
}

echo "Installing common applications with DNF..."
for pkg in brave-browser code virtualbox; do
  echo "Installing $pkg..."
  if ! sudo dnf install -y "$pkg"; then
    echo "Skipping $pkg because it was not available from the configured repositories."
  fi
done

echo "Installing selected applications with Snap..."
if ensure_snap; then
  for app in "spotify:spotify" "nordvpn:nordvpn" "discord:discord"; do
    name="${app%%:*}"
    snap_name="${app#*:}"
    echo "Installing $name via Snap..."
    if ! sudo snap install "$snap_name" --classic; then
      echo "Skipping $name because the Snap install failed."
    fi
  done
else
  echo "Snap is not available, so Snap-based apps were skipped."
fi

echo "Installing TwinGate from RPM..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
if ! curl -L -o "$TMP_DIR/twingate.rpm" "https://downloads.twingate.com/linux/twingate-client-latest.rpm"; then
  echo "Failed to download TwinGate RPM."
  echo "Continuing without TwinGate."
else
  sudo dnf install -y "$TMP_DIR/twingate.rpm"
fi

echo "Installation complete."
echo "Reboot if prompted so that newly installed drivers or kernel modules take effect."
