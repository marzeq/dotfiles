#!/bin/bash
set -e

if [[ "$(uname -s)" != Darwin || $EUID -eq 0 ]]; then
  echo "Apply these preferences as a regular macOS user." >&2
  exit 1
fi

defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock autohide-delay -float 0.25
defaults write com.apple.dock autohide-time-modifier -float 0
defaults write -g _HIHideMenuBar -bool true
defaults write -g AppleMenuBarVisibleInFullscreen -bool false
defaults write -g SLSMenuBarUseBlurredAppearance -bool true
