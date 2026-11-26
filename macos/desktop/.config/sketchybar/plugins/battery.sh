#!/bin/bash

FG=0xffe5e5e5
GREEN=0xffa6e3a1

INFO=$(pmset -g batt)
PERCENT=$(echo "$INFO" | grep -oE '[0-9]+%' | head -1)

if echo "$INFO" | grep -q '; charging;'; then
    LABEL="+$PERCENT"
    COLOR=$GREEN
else
    LABEL="$PERCENT"
    COLOR=$FG
fi

sketchybar --set "$NAME" \
    icon="BAT" \
    icon.color=$FG \
    label="$LABEL" \
    label.color=$COLOR
