#!/bin/bash

FG=0xffe5e5e5
DIM=0xff777777

IFACE=$(route -n get default 2>/dev/null |
    awk '/interface:/ {print $2}')

WIFI=$(networksetup -listallhardwareports |
    awk '/Hardware Port: Wi-Fi/ {getline; print $2}')

COLOR=$FG

if [[ -z "$IFACE" ]]; then
    LABEL="DOWN"
    COLOR=$DIM

elif [[ "$IFACE" == "$WIFI" ]]; then
    SSID=$("$HOME/Applications/wifi-unredactor.app/Contents/MacOS/wifi-unredactor" 2>/dev/null |
        jq -r '.ssid // empty')

    LABEL="${SSID:-WIFI}"

elif [[ "$IFACE" == en* ]]; then
    LABEL="ETH"

elif [[ "$IFACE" == utun* ]]; then
    LABEL="VPN"

else
    LABEL="UP"
fi

sketchybar --set "$NAME" \
    icon="NET" \
    icon.color=$FG \
    label="$LABEL" \
    label.color=$COLOR
