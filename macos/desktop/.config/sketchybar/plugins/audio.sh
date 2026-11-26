#!/bin/bash

VOLUME=$(osascript -e \
    'output volume of (get volume settings)' \
    2>/dev/null)

MUTED=$(osascript -e \
    'output muted of (get volume settings)' \
    2>/dev/null)

if [[ "$MUTED" == "true" ]]; then
    LABEL="MUTE"
    COLOR=0xff777777
elif [[ "$VOLUME" =~ ^[0-9]+$ ]]; then
    LABEL="${VOLUME}%"
    COLOR=0xffe5e5e5
else
    LABEL="--"
    COLOR=0xff777777
fi

sketchybar --set "$NAME" \
    label="$LABEL" \
    label.color="$COLOR"
