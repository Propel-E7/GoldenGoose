# Fedora KDE Bootstrap

This repo contains a bootstrap script and package definitions to set up a new Fedora KDE machine.

## What it installs

- Brave Browser
- Spotify
- Steam
- Visual Studio Code
- Oracle VirtualBox
- NordVPN
- TwinGate
- Discord

## Usage

1. Open this folder in VS Code.
2. Make the script executable:

```bash
chmod +x bootstrap.sh
```

3. Run the bootstrap script:

```bash
./bootstrap.sh
```

4. Reboot if VirtualBox kernel modules are installed.

## Files

- `bootstrap.sh` - installer script for Fedora KDE
- `packages-fedora.txt` - Fedora package list
- `extra-repos.sh` - adds third-party repositories and installs RPM packages

## Notes

- This script targets Fedora.
- It configures RPM Fusion, Microsoft, Brave, Spotify, and NordVPN repositories.
- TwinGate and Discord are installed from RPM package downloads.
- Review and customize before running.

git
curl
wget
vim
neofetch
htop
firefox

#!/usr/bin/env bash
set -euo pipefail

# Add RPM Fusion free and nonfree repos

sudo dnf install -y https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm

# Microsoft VS Code repo

sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
sudo sh -c 'cat <<EOF > /etc/yum.repos.d/vscode.repo
[name=Visual Studio Code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
EOF'

# Brave repo

sudo dnf config-manager --add-repo https://brave.com/linux/brave-core.repo

# Spotify repo

sudo dnf config-manager --add-repo=https://negativo17.org/repos/fedora-spotify.repo

# NordVPN repo

sudo dnf config-manager --add-repo=https://repo.nordvpn.com/yum/nordvpn/fedora/nordvpn.repo
sudo rpm --import https://repo.nordvpn.com/gpg/nordvpn_public.asc

# TwinGate package

TWINLOGATE_RPM="https://downloads.twingate.com/linux/twingate-client-latest.rpm"
if ! curl -L -o /tmp/twingate-client.rpm "$TWINLOGATE_RPM"; then
echo "Failed to download TwinGate client."
exit 1
fi
sudo dnf install -y /tmp/twingate-client.rpm

# Discord RPM

DISCORD_RPM_URL="https://discordapp.com/api/download?platform=linux&format=rpm"
if ! curl -L -o /tmp/discord.rpm "$DISCORD_RPM_URL"; then
echo "Failed to download Discord RPM."
exit 1
fi
sudo dnf install -y /tmp/discord.rpm

# Optional: clean up

rm -f /tmp/twingate-client.rpm /tmp/discord.rpm

#!/usr/bin/env bash
set -euo pipefail

if [[$(id -u) -eq 0]]; then
echo "Please run this script as a normal user, not root. It will use sudo when needed."
exit 1
fi

if [[-f /etc/os-release]]; then
source /etc/os-release
else
echo "Cannot detect Linux distribution."
exit 1
fi

if [["$ID" != "fedora"]]; then
echo "This bootstrap script is designed for Fedora. Detected: $ID"
exit 1
fi

echo "Updating Fedora packages..."
sudo dnf upgrade -y

echo "Installing base packages from packages-fedora.txt..."
sudo dnf install -y $(grep -vE '^\s*#|^$' packages-fedora.txt)

echo "Running extra repo configuration and third-party installs..."
sudo dnf install -y dnf-plugins-core
chmod +x extra-repos.sh
./extra-repos.sh

echo "Installing Fedora packages for requested apps..."
sudo dnf install -y brave-browser code virtualbox discord spotify-client nordvpn

cat <<'EOF' > /tmp/virtualbox-kernel-install.sh
#!/usr/bin/env bash
set -euo pipefail
sudo dnf install -y kernel-headers kernel-devel akmod-nvidia
sudo akmods
sudo systemctl restart systemd-modules-load
EOF

cat <<'EOF'
Bootstrap completed.
To finish VirtualBox setup:
sudo sh /tmp/virtualbox-kernel-install.sh
Then reboot your machine.
EOF
