#!/usr/bin/env bash
# NUC Mediacenter — Foundation (Debian 12)
set -Eeuo pipefail

MEDIA_USER="media"
DO_NONFREE=0
DO_AUTOLOGIN=0
DO_UPGRADE=1

while (("$#")); do
  case "$1" in
    --user) MEDIA_USER="${2:?}"; shift 2;;
    --enable-nonfree) DO_NONFREE=1; shift;;
    --with-autologin) DO_AUTOLOGIN=1; shift;;
    --no-upgrade) DO_UPGRADE=0; shift;;
    *) echo "Unknown flag: $1"; exit 1;;
  esac
done

[[ $EUID -eq 0 ]] || { echo "Run with sudo/root."; exit 1; }
id -u "$MEDIA_USER" >/dev/null 2>&1 || { echo "User '$MEDIA_USER' missing"; exit 1; }

apt-get update -y
[[ "$DO_UPGRADE" -eq 1 ]] && apt-get upgrade -y

if [[ "$DO_NONFREE" -eq 1 ]]; then
  sed -i -E 's/^(deb .* bookworm main)(.*)$/\1\2 contrib non-free non-free-firmware/' /etc/apt/sources.list || true
  apt-get update -y
fi

dpkg --add-architecture i386 || true
apt-get update -y

DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  steam kodi retroarch chromium \
  flatpak gnome-software-plugin-flatpak \
  x11-xserver-utils libnotify-bin dialog \
  network-manager wireguard-tools \
  mesa-vulkan-drivers mesa-vulkan-drivers:i386 \
  libgl1-mesa-dri libgl1-mesa-dri:i386 libgl1:i386 \
  gamemode curl ca-certificates

systemctl enable NetworkManager --now || true

MEDIA_HOME="$(eval echo ~${MEDIA_USER})"
APPS_DIR="${MEDIA_HOME}/.local/share/applications"
BIN_DIR="${MEDIA_HOME}/bin"
install -d -m 755 "${BIN_DIR}/display" "${BIN_DIR}/network" "${BIN_DIR}/system" "${APPS_DIR}" "${MEDIA_HOME}/.config/systemd/user" "${MEDIA_HOME}/Games"
chown -R "${MEDIA_USER}:${MEDIA_USER}" "${MEDIA_HOME}"

usermod -aG video,render,audio,input,plugdev,netdev "${MEDIA_USER}"

sudo -u "${MEDIA_USER}" flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
sudo -u "${MEDIA_USER}" flatpak install -y flathub com.github.iwalton3.jellyfin-media-player || true
sudo -u "${MEDIA_USER}" flatpak install -y flathub org.es_de.EmulationStation || true
sudo -u "${MEDIA_USER}" flatpak install -y flathub com.moonlight_stream.Moonlight || true

UNIT="${MEDIA_HOME}/.config/systemd/user/steam-bpm.service"
cat > "$UNIT" <<'EOF'
[Unit]
Description=Steam Big Picture (Deck UI)
After=graphical-session.target
[Service]
Type=simple
ExecStart=/usr/games/steam -tenfoot -fulldesktopres
Restart=on-failure
Environment=SDL_GAMECONTROLLERCONFIG=
[Install]
WantedBy=default.target
EOF
chown "${MEDIA_USER}:${MEDIA_USER}" "$UNIT"

# Basic shortcuts
cat > "${APPS_DIR}/wifi-menu.desktop" <<'EOF'
[Desktop Entry]
Name=WiFi Menu
Exec=sh -c 'TERM=xterm-256color nmtui'
Terminal=true
Type=Application
Icon=network-wireless
Categories=System;
EOF
cat > "${APPS_DIR}/reboot.desktop" <<'EOF'
[Desktop Entry]
Name=Reboot
Exec=systemctl reboot
Terminal=false
Type=Application
Icon=system-reboot
Categories=System;
EOF
cat > "${APPS_DIR}/shutdown.desktop" <<'EOF'
[Desktop Entry]
Name=Shutdown
Exec=systemctl poweroff
Terminal=false
Type=Application
Icon=system-shutdown
Categories=System;
EOF
update-desktop-database "${APPS_DIR}" || true
chown -R "${MEDIA_USER}:${MEDIA_USER}" "${APPS_DIR}"

if [[ "$DO_AUTOLOGIN" -eq 1 ]]; then
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends lightdm lightdm-gtk-greeter
  install -d -m 755 /etc/lightdm/lightdm.conf.d
  cat > /etc/lightdm/lightdm.conf.d/50-autologin-mediacenter.conf <<EOF
[Seat:*]
autologin-user=${MEDIA_USER}
autologin-user-timeout=0
greeter-session=lightdm-gtk-greeter
user-session=default
EOF
  systemctl enable lightdm --now
fi

echo "[✓] Foundation done for user ${MEDIA_USER}"
