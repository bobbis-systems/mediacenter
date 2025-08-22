#!/usr/bin/env bash
# mcctl — Mediacenter control for Debian 12
set -Eeuo pipefail

REPO_DIR="${REPO_DIR:-/opt/mediacenter}"
MEDIA_USER="${MEDIA_USER:-media}"
MEDIA_HOME="$(eval echo ~${MEDIA_USER})"
APPS_DIR="${MEDIA_HOME}/.local/share/applications"
BIN_DIR="${MEDIA_HOME}/bin"

require_root() { [[ $EUID -eq 0 ]] || { echo "Run as root (sudo)"; exit 1; }; }
as_media() { sudo -u "$MEDIA_USER" env -i HOME="$MEDIA_HOME" bash -lc "$*"; }

usage() {
  cat <<EOF
Usage: mcctl <cmd> [--user USER]

Commands:
  install              Run foundation installer (packages, folders, flatpaks)
  deploy               Copy scripts to ${BIN_DIR} + install .desktop shortcuts
  update               git pull in ${REPO_DIR} then deploy
  bpm enable|disable   Enable/disable Steam Big Picture user service
  autologin on|off     Configure LightDM autologin for MEDIA_USER
  status               Print summary

Env:
  MEDIA_USER (default: media), REPO_DIR (default: /opt/mediacenter)
EOF
}

CMD="${1:-}"; shift || true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --user) MEDIA_USER="${2:?}"; MEDIA_HOME="$(eval echo ~${MEDIA_USER})"; APPS_DIR="${MEDIA_HOME}/.local/share/applications"; BIN_DIR="${MEDIA_HOME}/bin"; shift 2;;
    *) break;;
  esac
done

install_foundation() {
  require_root
  "$REPO_DIR/install/setup-foundation.sh" --user "$MEDIA_USER" --enable-nonfree
}

deploy_tools() {
  require_root
  install -d -m 755 "${BIN_DIR}/display" "${BIN_DIR}/network" "${BIN_DIR}/system" "${APPS_DIR}"
  install -m 755 "$REPO_DIR/scripts/display/"*.sh  "${BIN_DIR}/display/"  2>/dev/null || true
  install -m 755 "$REPO_DIR/scripts/network/"*.sh  "${BIN_DIR}/network/"  2>/dev/null || true
  install -m 755 "$REPO_DIR/scripts/system/"*.sh   "${BIN_DIR}/system/"   2>/dev/null || true
  if [[ -d "$REPO_DIR/assets/desktop-entries" ]]; then
    install -m 644 "$REPO_DIR/assets/desktop-entries/"*.desktop "${APPS_DIR}/" 2>/dev/null || true
  fi
  as_media "update-desktop-database '${APPS_DIR}' || true"
  chown -R "${MEDIA_USER}:${MEDIA_USER}" "${BIN_DIR}" "${APPS_DIR}"
  echo "[✓] Deployed to ${BIN_DIR} and ${APPS_DIR}"
}

update_repo() {
  require_root
  git -C "$REPO_DIR" pull --ff-only
  deploy_tools
}

bpm_ctrl() {
  require_root
  local sub="${1:-}"; [[ -z "$sub" ]] && { echo "bpm enable|disable"; exit 1; }
  local unit="${MEDIA_HOME}/.config/systemd/user/steam-bpm.service"
  if [[ ! -f "$unit" ]]; then
    install -d -m 755 "$(dirname "$unit")"
    cat > "$unit" <<'EOF'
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
    chown "${MEDIA_USER}:${MEDIA_USER}" "$unit"
  fi
  case "$sub" in
    enable) as_media "systemctl --user enable --now steam-bpm.service" ;;
    disable) as_media "systemctl --user disable --now steam-bpm.service || true" ;;
    *) echo "bpm enable|disable"; exit 1;;
  esac
  echo "[✓] BPM $sub"
}

autologin_ctrl() {
  require_root
  local sub="${1:-}"; [[ -z "$sub" ]] && { echo "autologin on|off"; exit 1; }
  install -d -m 755 /etc/lightdm/lightdm.conf.d
  local f=/etc/lightdm/lightdm.conf.d/50-autologin-mediacenter.conf
  case "$sub" in
    on)
      apt-get update -y && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends lightdm lightdm-gtk-greeter
      cat > "$f" <<EOF
[Seat:*]
autologin-user=${MEDIA_USER}
autologin-user-timeout=0
greeter-session=lightdm-gtk-greeter
user-session=default
EOF
      systemctl enable lightdm.service --now
      echo "[✓] Autologin enabled for ${MEDIA_USER}"
      ;;
    off)
      rm -f "$f"
      echo "[i] Autologin config removed."
      ;;
    *) echo "autologin on|off"; exit 1;;
  esac
}

status_cmd() {
  echo "Repo:   $REPO_DIR"
  echo "User:   $MEDIA_USER ($MEDIA_HOME)"
  echo "Bins:   $BIN_DIR"
  echo "Apps:   $APPS_DIR"
  echo "BPM:    $(sudo -u "$MEDIA_USER" systemctl --user is-enabled steam-bpm.service 2>/dev/null || echo disabled)"
}

case "$CMD" in
  install) install_foundation ;;
  deploy) deploy_tools ;;
  update) update_repo ;;
  bpm) bpm_ctrl "${1:-}" ;;
  autologin) autologin_ctrl "${1:-}" ;;
  status) status_cmd ;;
  ""|-h|--help|help) usage ;;
  *) echo "Unknown cmd: $CMD"; usage; exit 1;;
esac
