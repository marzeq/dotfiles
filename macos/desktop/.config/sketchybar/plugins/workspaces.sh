#!/bin/bash

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

FG=0xffe5e5e5
DIM=0xff777777
ACCENT=0xffe5e5e5
BG=0xff181818

STATE=$(kiwidesk get_state 2>/dev/null) || exit 0

echo "$STATE" | jq -e '.spaces' >/dev/null || exit 0

# Remove indicators for workspaces that no longer exist.
while IFS= read -r item; do
    id="${item#kiwi.space.}"

    if ! echo "$STATE" | jq -e --arg id "$id" \
        '.spaces[] | select((.id | tostring) == $id)' \
        >/dev/null; then
        sketchybar --remove "$item"
    fi
done < <(
    sketchybar --query bar |
        jq -r '.items[]? | select(startswith("kiwi.space."))'
)

# Create or update each numeric workspace.
while IFS=$'\t' read -r id shown count; do
    [[ "$id" =~ ^[0-9]+$ ]] || continue

    item="kiwi.space.$id"

    if ! sketchybar --query "$item" >/dev/null 2>&1; then
        sketchybar --add item "$item" left \
            --set "$item" \
            icon.drawing=off \
            label="$id" \
            label.width=18 \
            label.align=center \
            label.padding_left=-1 \
            label.padding_right=1 \
            label.y_offset=1 \
            padding_left=5 \
            padding_right=5 \
            background.height=18 \
            background.corner_radius=9 \
            background.padding_left=0 \
            background.padding_right=0 \
            click_script="kiwidesk focus_space $id"
    fi

    if [[ "$shown" == "true" ]]; then
        sketchybar --set "$item" \
            background.drawing=on \
            background.color=$ACCENT \
            label.color=$BG
    elif [[ "$count" -gt 0 ]]; then
        sketchybar --set "$item" \
            background.drawing=off \
            label.color=$FG
    else
        sketchybar --set "$item" \
            background.drawing=off \
            label.color=$DIM
    fi

done < <(
    echo "$STATE" | jq -r '
        .spaces
        | sort_by(.id | tonumber? // 999)
        | .[]
        | [
            (.id | tostring),
            (.shown // false),
            ((.windows // []) | length)
          ]
        | @tsv
    '
)
