#!/usr/bin/env bash
# HALLS OF POWER — auto-updating launcher for Linux & Steam Deck.
# Single file: downloads the latest Linux build from GitHub Releases, updates in place,
# then launches the game. Keeps saves: Godot user:// data lives outside this folder.
#
# Usage:
#   ./HOP_Launcher.sh                  # update if needed, then play
#   ./HOP_Launcher.sh --install-shortcut   # install Desktop + app-menu shortcuts, then play
#   ./HOP_Launcher.sh --no-update     # skip the GitHub check and play the installed copy
#   ./HOP_Launcher.sh --update-only   # update and exit
set -u

REPO="hyperjank/halls-of-power"
ASSET="HALLS_OF_POWER_linux.zip"
BIN="HALLS_OF_POWER.x86_64"
HOP_DIR="${HOP_DIR:-$HOME/.local/share/halls-of-power}"
STATE_FILE="$HOP_DIR/.installed-version"
LOG_FILE="$HOP_DIR/launcher.log"
DESKTOP_FILE="$HOME/Desktop/HALLS OF POWER.desktop"
MENU_FILE="$HOME/.local/share/applications/halls-of-power.desktop"
LAUNCHER_PATH="$HOME/.local/bin/hop-launcher.sh"

LAUNCHER_VERSION="2.4.1"
NO_UPDATE=0
UPDATE_ONLY=0
INSTALL_SHORTCUT=0
WINDOWED=0
PLAY_ARGS=()
for arg in "$@"; do
  case "$arg" in
    --no-update) NO_UPDATE=1 ;;
    --update-only) UPDATE_ONLY=1 ;;
    --install-shortcut) INSTALL_SHORTCUT=1 ;;
    --windowed) WINDOWED=1; PLAY_ARGS+=("--windowed") ;;
    --help|-h)
      sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) PLAY_ARGS+=("$arg") ;;
  esac
done

say() { echo "[HOP] $*"; }
say "Launcher $LAUNCHER_VERSION"
popup() {
  # Best-effort non-blocking desktop notification; never fails the launcher.
  local kind="$1"; local text="$2"
  if command -v zenity >/dev/null 2>&1; then
    (timeout 4 zenity --notification --text="$text" >/dev/null 2>&1 || true) &
  elif command -v kdialog >/dev/null 2>&1; then
    (timeout 4 kdialog --passivepopup "$text" 4 >/dev/null 2>&1 || true) &
  fi
}
fail() {
  say "ERROR: $*"
  popup error "HALLS OF POWER: $*"
  exit 1
}

mkdir -p "$HOP_DIR" || fail "cannot create $HOP_DIR"
: > "$LOG_FILE" 2>/dev/null || true
log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE" 2>/dev/null || true; }
log "launcher start args=$* dir=$HOP_DIR"

install_shortcut() {
  mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications" "$HOME/Desktop" || return 1
  if [ "$(readlink -f "$0" 2>/dev/null || echo "$0")" != "$(readlink -f "$LAUNCHER_PATH" 2>/dev/null || echo "")" ]; then
    cp "$0" "$LAUNCHER_PATH" || return 1
  fi
  chmod +x "$LAUNCHER_PATH" 2>/dev/null || true
  local content
  content="[Desktop Entry]
Type=Application
Name=HALLS OF POWER
Comment=Auto-updating launcher for HALLS OF POWER
Exec=bash \"$LAUNCHER_PATH\"
Icon=applications-games
Terminal=false
Categories=Game;
StartupNotify=false
"
  printf '%s' "$content" > "$DESKTOP_FILE" || return 1
  printf '%s' "$content" > "$MENU_FILE" || return 1
  chmod +x "$DESKTOP_FILE" "$MENU_FILE" 2>/dev/null || true
  say "Desktop shortcut created: $DESKTOP_FILE"
  say "Use Steam -> Add a Non-Steam Game -> browse to that .desktop shortcut to launch from Gaming Mode."
}

if [ "$INSTALL_SHORTCUT" = "1" ]; then
  install_shortcut || fail "could not create shortcuts (is ~/Desktop present?)"
fi

latest_tag=""
download_url=""
if [ "$NO_UPDATE" = "0" ]; then
  tmp_json="$(mktemp)"
  if curl -fsSL --retry 2 --connect-timeout 10 --max-time 25 \
      -H "User-Agent: HOP-Launcher" \
      "https://api.github.com/repos/$REPO/releases/latest" -o "$tmp_json"; then
    if command -v python3 >/dev/null 2>&1; then
      # Read tag + asset URL robustly from JSON.
      parsed="$(python3 - "$tmp_json" "$ASSET" <<'PY' 2>/dev/null || true
import json, sys
try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    tag = str(d.get("tag_name", ""))
    url = ""
    for a in d.get("assets", []):
        if a.get("name") == sys.argv[2]:
            url = str(a.get("browser_download_url", ""))
            break
    print(tag)
    print(url)
except Exception:
    pass
PY
)"
      latest_tag="$(printf '%s' "$parsed" | sed -n '1p')"
      download_url="$(printf '%s' "$parsed" | sed -n '2p')"
    fi
    if [ -z "$latest_tag" ] || [ -z "$download_url" ]; then
      # Fallback without Python: GitHub's JSON is a single line; grab fields via grep.
      latest_tag="$(grep -o '"tag_name":[[:space:]]*"[^"]*"' "$tmp_json" | head -1 | sed 's/.*"\([^"]*\)"$/\1/')"
      download_url="$(grep -o '"browser_download_url":[[:space:]]*"[^"]*'"$ASSET"'"' "$tmp_json" | head -1 | sed 's/.*"\(https[^"]*\)"$/\1/')"
    fi
  else
    say "Could not reach GitHub — using the installed copy."
    log "github fetch failed"
  fi
  rm -f "$tmp_json"
  # API fallback (rate limit / JSON issues): follow releases/latest redirect to find the tag,
  # then download the stable latest asset URL directly.
  if [ -z "$latest_tag" ] || [ -z "$download_url" ]; then
    latest_url="$(curl -fsSLI --connect-timeout 10 --max-time 25 -H "User-Agent: HOP-Launcher" \
      "https://github.com/$REPO/releases/latest" 2>/dev/null | tr -d '\r' | awk 'tolower($1)=="location:"{print $2}' | tail -1)"
    if [ -n "$latest_url" ]; then
      latest_tag="$(printf '%s' "$latest_url" | sed 's#.*/tag/##')"
      download_url="https://github.com/$REPO/releases/latest/download/$ASSET"
      say "Using direct release link for $latest_tag"
    fi
  fi
fi

installed_version=""
if [ -f "$STATE_FILE" ]; then installed_version="$(cat "$STATE_FILE" 2>/dev/null || true)"; fi
binary_present=0
if [ -f "$HOP_DIR/$BIN" ]; then binary_present=1; fi

if [ -n "$latest_tag" ] && [ -n "$download_url" ]; then
  if [ "$latest_tag" != "$installed_version" ] || [ "$binary_present" = "0" ]; then
    say "Updating HALLS OF POWER → $latest_tag"
    log "update $installed_version -> $latest_tag url=$download_url"
    popup info "HALLS OF POWER is updating to $latest_tag…"
    work="$(mktemp -d)"
    if curl -fL --retry 3 --connect-timeout 15 --max-time 600 -H "User-Agent: HOP-Launcher" \
        "$download_url" -o "$work/$ASSET"; then
      size="$(wc -c < "$work/$ASSET" | tr -d ' ')"
      if [ "$size" -lt 5000000 ]; then
        say "Downloaded file looks too small ($size bytes); keeping current version."
        log "download too small: $size"
      else
        rm -rf "$HOP_DIR.new"
        mkdir -p "$HOP_DIR.new"
        extracted=0
        if command -v unzip >/dev/null 2>&1; then
          unzip -q -o "$work/$ASSET" -d "$HOP_DIR.new" && extracted=1
        fi
        if [ "$extracted" = "0" ] && command -v python3 >/dev/null 2>&1; then
          python3 -m zipfile -e "$work/$ASSET" "$HOP_DIR.new" && extracted=1
        fi
        if [ "$extracted" = "0" ]; then
          say "Could not unzip update (need unzip or python3); keeping current version."
          log "extract failed"
        else
          # locate the game binary (release zips keep it at the root)
          found_bin="$(find "$HOP_DIR.new" -maxdepth 2 -type f -name "$BIN" | head -1)"
          if [ -z "$found_bin" ]; then
            say "Update archive missing $BIN; keeping current version."
            log "missing binary in archive"
          else
            chmod +x "$found_bin" || true
            printf '%s\n' "$latest_tag" > "$HOP_DIR.new/.installed-version"
            # keep launcher log path stable; swap directories atomically
            old_dir="$HOP_DIR.old.$$"
            if [ -d "$HOP_DIR" ]; then mv "$HOP_DIR" "$old_dir" || true; fi
            if mv "$HOP_DIR.new" "$HOP_DIR"; then
              rm -rf "$old_dir" 2>/dev/null || true
              installed_version="$latest_tag"
              binary_present=1
              say "Updated to $latest_tag."
            else
              say "Could not install update; restoring previous version."
              if [ -d "$old_dir" ] && [ ! -d "$HOP_DIR" ]; then mv "$old_dir" "$HOP_DIR" || true; fi
              binary_present=0
              [ -f "$HOP_DIR/$BIN" ] && binary_present=1
            fi
          fi
        fi
      fi
    else
      say "Download failed — keeping the installed version."
      log "download failed"
    fi
    rm -rf "$work"
  else
    say "HALLS OF POWER is up to date ($installed_version)."
  fi
fi

if [ "$UPDATE_ONLY" = "1" ]; then
  say "Update check complete."
  exit 0
fi

if [ ! -f "$HOP_DIR/$BIN" ]; then
  fail "No game installed and the update could not be downloaded. Connect to the internet and try again."
fi
chmod +x "$HOP_DIR/$BIN" 2>/dev/null || true
# The launcher always requests fullscreen on Linux/Steam Deck unless --windowed was given.
if [ "$WINDOWED" = "0" ]; then
  case " ${PLAY_ARGS[*]-} " in
    *" --fullscreen "*|*" --windowed "*) ;;
    *) PLAY_ARGS+=("--fullscreen") ;;
  esac
fi
say "Launching HALLS OF POWER ${installed_version:-unknown}…"
log "exec $HOP_DIR/$BIN ${PLAY_ARGS[*]:-}"
cd "$HOP_DIR" || fail "cannot cd to $HOP_DIR"
exec "./$BIN" "${PLAY_ARGS[@]}"
