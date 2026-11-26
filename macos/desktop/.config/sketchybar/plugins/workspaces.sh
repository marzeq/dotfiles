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
        # Optically center these Menlo digits without changing the label width.
        label_offset=0
        case "$id" in
            1|2) label_offset=1 ;;
        esac

        sketchybar --add item "$item" left \
            --set "$item" \
            icon.drawing=off \
            label="$id" \
            label.width=18 \
            label.align=center \
            label.padding_left="$((-label_offset))" \
            label.padding_right="$label_offset" \
            label.y_offset=1 \
            label.background.height=18 \
            label.background.corner_radius=9 \
            label.background.color=$ACCENT \
            padding_left=5 \
            padding_right=5 \
            click_script="kiwidesk focus_space $id"
    fi

    if [[ "$shown" == "true" ]]; then
        sketchybar --set "$item" \
            label.background.drawing=on \
            label.color=$BG
    elif [[ "$count" -gt 0 ]]; then
        sketchybar --set "$item" \
            label.background.drawing=off \
            label.color=$FG
    else
        sketchybar --set "$item" \
            label.background.drawing=off \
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
