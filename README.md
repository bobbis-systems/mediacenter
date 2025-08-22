# Mediacenter (Debian 12) — Console‑Class NUC

Build a **controller‑first**, living‑room mediacenter on Debian 12 (e.g., Intel NUC6i5SYK).  
Steam Big Picture (Deck UI) is the **shell**; everything else is launched as tiles with an Xbox controller.  
Focus: **failsafes**, **portability**, and **zero‑keyboard** operation.

---

## ✨ What you get

- **Foundation installer**: Steam, Kodi, RetroArch, Chromium, Flatpaks (Jellyfin MP, ES‑DE, Moonlight), NetworkManager, Vulkan/i386 deps.
- **One manager command**: `mcctl` → install, deploy, update, enable/disable Big Picture, optional autologin.
- **Stable runtime paths**: controller‑launchable tools live under `/home/media/bin/...` and appear as tiles in Big Picture.
- **Future‑ready**: clean repo structure, optional plugin system later.

> Designed so you can plug the box into any TV, connect Wi‑Fi with the controller, change display modes safely (confirm timers, toggles, panic reset), and enjoy streaming + retro + local/remote games.

---

## 📁 Repository layout

```
mediacenter/
├── install/
│   ├── mcctl.sh               # one CLI to manage lifecycle
│   └── setup-foundation.sh    # base OS/apps install (idempotent)
├── scripts/
│   ├── display/               # resolution menu/toggle/force/reset (added later)
│   ├── network/               # wifi-menu, hotspot, vpn-toggle (added later)
│   └── system/                # reboot/shutdown helpers (added later)
├── assets/
│   ├── desktop-entries/       # optional .desktop files shipped with repo
│   └── icons/                 # optional artwork for tiles
├── docs/
│   └── design.md              # full blueprint/spec
├── plugins/                   # (future) plugins-available / plugins-enabled
├── etc/                       # (optional) default config templates
├── tests/                     # (optional) shellcheck/bats later
├── packaging/deb/             # (future) deb packaging
├── VERSION
├── LICENSE
├── .gitignore
└── README.md
```

---

## 🚀 Quick start (first install on the box)

> Assumes your repo is cloned to **`/opt/mediacenter`** and you have a couch user named **`media`**.

```bash
sudo mkdir -p /opt && cd /opt
sudo git clone https://github.com/bobbis-systems/mediacenter.git mediacenter

# 1) Install the base system (Steam, Kodi, RetroArch, Chromium, Flatpaks, NM, deps)
sudo /opt/mediacenter/install/setup-foundation.sh --user media --enable-nonfree

# 2) Deploy tools (copies scripts to /home/media/bin and installs .desktop shortcuts)
sudo /opt/mediacenter/install/mcctl.sh deploy

# 3) (Optional) Boot straight into Steam Big Picture
sudo /opt/mediacenter/install/mcctl.sh bpm enable

# 4) Log in as 'media' → open Steam → Settings → Enable Proton for all titles
```

**Autologin (optional):**
```bash
sudo /opt/mediacenter/install/mcctl.sh autologin on   # or 'off'
```

**Update later:**
```bash
sudo git -C /opt/mediacenter pull --ff-only
sudo /opt/mediacenter/install/mcctl.sh deploy
```

---

## 🕹️ Steam Big Picture (Deck UI) as the shell

1. In Big Picture, **Add Non‑Steam Game** for each tool you want (they’ll live in `/home/media/bin/...` once you add scripts):
   - System: **WiFi Menu**, **Display Settings**, **Toggle Resolution**, **Reset Display**, **VPN Toggle**, **Reboot**, **Shutdown**
   - Streaming: **Jellyfin Media Player** (Flatpak), **Netflix/Prime/Max/DAZN** via Chromium Kiosk
   - Retro/Gaming: **RetroArch**, **EmulationStation Desktop Edition**, **Moonlight**
2. Create **Collections** for a console‑like dashboard:
   - *Streaming*, *Retro*, *PC Gaming*, *System*
3. (Optional) Use **SteamGridDB** artwork to make tiles look native.

---

## 🔧 What the foundation installer does

- Creates folders for the `media` user:
  - `/home/media/bin/{display,network,system}`
  - `/home/media/.local/share/applications`
  - `/home/media/.config/systemd/user`
- Installs APT packages: `steam`, `kodi`, `retroarch`, `chromium`, `flatpak`, `x11-xserver-utils` (xrandr), `libnotify-bin`, `dialog`, `network-manager`, `wireguard-tools`, `mesa-vulkan-drivers` (and i386), `gamemode`
- Adds **Flathub** and installs per‑user Flatpaks: **Jellyfin Media Player**, **EmulationStation DE**, **Moonlight**
- Drops a **disabled** Steam Big Picture user service (`steam-bpm.service`) you can enable later
- Adds basic `.desktop` shortcuts (WiFi Menu, Reboot, Shutdown)

> It **does not** force autologin unless you ask for it. Use `mcctl autologin on` if you want LightDM to auto‑login `media`.

---

## 🗺️ Controller‑only system tools (coming next)

- **Display Settings menu** (480p → 4K + refresh rates) with a **confirm timer** that auto‑reverts if you don’t confirm.
- **Resolution Toggle** (EDID‑aware) with on‑screen popup.
- **Forced Toggle** (ignores EDID; cycles 720/1080/1440/4K).
- **Panic Reset** (force 720p60).
- **WiFi Menu** (nmtui wrapper), **Quick Hotspot**, **VPN Toggle** (WireGuard).

Once added under `scripts/…`, run `mcctl deploy` and then add them as tiles in Steam.

**Suggested controller chords (Steam Input):**
- **LB + RB + Y** → Toggle resolution (EDID‑aware)
- **LB + RB + X** → Forced toggle
- **LB + RB + Back + Start** → Panic reset (720p60)

---

## 📦 Paths & philosophy

- **Repo (source of truth)**: `/opt/mediacenter` (root‑owned, read‑only)
- **Runtime (controller‑launchable)**: `/home/media/bin/...`
- **Shortcuts**: `/home/media/.local/share/applications/*.desktop`
- **User services**: `/home/media/.config/systemd/user/`

Steam shortcuts always point to the **stable runtime paths** under `/home/media/bin/…`.

---

## 🔐 Security notes

- `media` is a non‑admin user; only add minimal groups (video, render, audio, input, plugdev, netdev).
- NetworkManager/`nmtui` works without sudo for the local seat.
- For VPN toggles, consider a tight sudoers rule (optional):
  ```
  # /etc/sudoers.d/mediacenter
  media ALL=(root) NOPASSWD: /usr/bin/wg-quick up wg0, /usr/bin/wg-quick down wg0
  ```
- Power actions allowed by logind for active user (or add a polkit rule if needed).

---

## 🧭 Roadmap (future‑ready)

- **Plugins**: self‑contained features in `plugins/plugins-available/*` with `install.sh` / `deploy.sh` / `remove.sh`.
- **Profiles**: `home` vs `portable` modes (res/Hz, network, VPN, bitrate presets).
- **Packaging**: simple `.deb` under `packaging/deb/` once the core stabilizes.
- **Tests**: shellcheck + bats smoke tests in `tests/`.

---

## 🤝 Contributing

- Keep scripts POSIX/Bash and small; prefer no extra dependencies.
- Run `shellcheck` on scripts.
- One feature per PR; update `VERSION` and `CHANGELOG.md` when relevant.

---

## 📝 License

MIT — see `LICENSE`.

---

## ℹ️ Notes for NUC6i5SYK

- HDMI 1.4b → **4K up to 30 Hz**, **1080p up to 120 Hz** (panel‑dependent).  
- Prefer **60 Hz** as the universal default; surface 120 Hz only when EDID says it’s supported.  
- For retro/games: 720p or 1080p is ideal. For movies/streaming: 1080p or 4K (30 Hz).

---

## 🙌 Credits

Built with ❤️ for couch computing. Steam, Kodi, RetroArch, EmulationStation, Jellyfin, and Moonlight belong to their respective projects.
