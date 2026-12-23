#!/usr/bin/env bash
set -euo pipefail

# ──────────────────────────────────────────────
# Jarvis-Linux — one-shot installer
# Arch Linux + Hyprland (Lua config), fully local
# AMD RX 9060 XT (Vulkan), Hungarian/English
# ──────────────────────────────────────────────

JARVIS_DIR="$HOME/Jarvis-Linux"
OLLAMA_MODEL="qwen3:14b"
WHISPER_MODEL="medium"
PIPER_VOICE="hu_HU-imre-medium"
KEYBINDS_FILE="$HOME/.config/hypr/config/keybinds.lua"

echo "═══ 0/8: Update package database ═══"
sudo pacman -Syu --noconfirm

echo "═══ 1/7: System packages ═══"
sudo pacman -S --needed --noconfirm \
  python python-virtualenv pipewire pipewire-pulse wireplumber \
  wtype wl-clipboard ffmpeg mpv tk

echo "═══ 2/7: Ollama (Vulkan for AMD RDNA4) ═══"
if ! command -v ollama &>/dev/null; then
  sudo pacman -S --noconfirm ollama-vulkan
fi
sudo systemctl enable --now ollama

if ! ollama list 2>/dev/null | grep -q "$OLLAMA_MODEL"; then
  echo "Pulling $OLLAMA_MODEL (~9.3 GB)…"
  ollama pull "$OLLAMA_MODEL"
fi

echo "═══ 3/7: Clone & install Python deps ═══"
if [ ! -d "$JARVIS_DIR" ]; then
  git clone https://github.com/vigneshwaran484/Jarvis-Linux.git "$JARVIS_DIR"
fi
cd "$JARVIS_DIR"

if [ ! -d .venv ]; then
  python3 -m venv .venv
fi
source .venv/bin/activate

./install.sh

echo "═══ 4/7: Hungarian Piper voice ═══"
VOICE_DIR="$JARVIS_DIR/voices"
mkdir -p "$VOICE_DIR"

if [ ! -f "$VOICE_DIR/$PIPER_VOICE.onnx" ]; then
  echo "Downloading $PIPER_VOICE (~64 MB)…"
  python3 -m piper.download_voices "$PIPER_VOICE" --data-dir "$VOICE_DIR"
fi
echo "  → Voice ready: $VOICE_DIR/$PIPER_VOICE.onnx"

echo "═══ 5/7: Configuration (.env) ═══"
cat >"$JARVIS_DIR/.env" <<EOF
# ── LLM ──
LLM_MODEL=$OLLAMA_MODEL
LLM_ENDPOINT=http://localhost:11434/api/chat
LLM_MAX_STEPS=6
LLM_CIRCUIT_FAILURE_THRESHOLD=2
LLM_CIRCUIT_RECOVERY_SECONDS=30
JARVIS_PERSONA="You are Jarvis, a voice assistant. Always respond in the same language the user speaks. Keep responses short (1-2 sentences) since they will be spoken aloud."

# ── STT (Whisper, multilingual) ──
WHISPER_MODEL=$WHISPER_MODEL
WHISPER_LANGUAGE=
STT_LANGUAGE=
STT_ENGINE=whisper

# ── TTS (Piper, Hungarian) ──
TTS_ENGINE=piper
PIPER_VOICE=$VOICE_DIR/$PIPER_VOICE.onnx
EOF

echo "  → Created $JARVIS_DIR/.env"

echo "═══ 6/7: Hyprland keybind (Lua) ═══"
JARVIS_CMD="$JARVIS_DIR/.venv/bin/python $JARVIS_DIR/agent_v2.py"

if [ ! -f "$KEYBINDS_FILE" ]; then
  echo "  → ERROR: $KEYBINDS_FILE not found."
  exit 1
fi

if ! grep -qF "Jarvis-Linux" "$KEYBINDS_FILE" 2>/dev/null; then
  {
    echo ""
    echo "-- Jarvis-Linux voice assistant"
    echo "hl.bind(\"SUPER + SHIFT + J\", hl.dsp.exec_cmd(\"$JARVIS_CMD\"))"
  } >>"$KEYBINDS_FILE"
  echo "  → Added keybind (SUPER+SHIFT+J) to $KEYBINDS_FILE"
else
  echo "  → Keybind already present, skipping."
fi

echo "═══ 7/7: systemd user service ═══"
mkdir -p "$HOME/.config/systemd/user"
cat >"$HOME/.config/systemd/user/jarvis.service" <<EOF
[Unit]
Description=Jarvis-Linux Voice Assistant
After=pipewire.service network-online.target

[Service]
WorkingDirectory=$JARVIS_DIR
ExecStart=$JARVIS_DIR/.venv/bin/python agent_v2.py
Environment=WAYLAND_DISPLAY=wayland-0
Environment=XDG_RUNTIME_DIR=/run/user/$(id -u)
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
EOF

systemctl --user import-environment WAYLAND_DISPLAY XDG_RUNTIME_DIR XDG_CURRENT_DESKTOP 2>/dev/null || true
systemctl --user daemon-reload
systemctl --user enable jarvis.service
echo "  → Enabled jarvis.service (starts at login)"

echo ""
echo "═══════════════════════════════════════════"
echo "  Done!"
echo ""
echo "  Launch:  SUPER + SHIFT + J"
echo "  Say:     \"Hey Jarvis\""
echo ""
echo "  Test commands:"
echo "    EN: \"Open Brave\""
echo "    HU: \"Nyisd meg a böngészőt\""
echo ""
echo "  Voice: Imre (male, Hungarian)"
echo "  Model: $OLLAMA_MODEL on GPU (Vulkan)"
echo "═══════════════════════════════════════════"
