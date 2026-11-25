#!/usr/bin/env bash

# "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█", "▁▁▁▁"
# "" is equivalent to $(printf '\uEC85') and BraveIcon.otf font has to be \
# installed and added into the terminal font configuration

animation_frames=("▄▄▂▃" "▃▂▃▄" "▂▃▄▅" "▂▃▂▄" "▃▅▃▄" "▄▂▃▄")
frame_idx=0
declare -A icons=(
  [spotify]=""
  [mpv]=""
  [vlc]="󰕼"
  [brave]=""
  [cliamp]="󰲸"
)

while :; do
  if [[ -z $(playerctl metadata -l -s 2>/dev/null) ]]; then
    echo ""
    sleep 1
    continue
  fi

  if ((frame_idx % 2 == 0)); then
    player=$(playerctl metadata -f '{{playerName}}' 2>/dev/null)
    status=$(playerctl metadata -f '{{status}}' 2>/dev/null)
    icon="${icons[$player]:-""}"
  fi

  if [ "$status" == "Playing" ]; then
    echo "$icon ${animation_frames[$((frame_idx % 6))]} "
  elif [ "$status" == "Paused" ]; then
    echo "$icon ▁▁▁▁ "
  else
    echo ""
  fi
  ((frame_idx++))
  sleep 0.1
done
