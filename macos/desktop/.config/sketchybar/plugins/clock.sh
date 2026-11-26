#!/bin/bash

sketchybar --set "$NAME" \
    label="$(LC_ALL=C date '+%a %d %b %H:%M:%S')"
