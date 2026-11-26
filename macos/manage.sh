#!/bin/bash

# Use the physical checkout path so Stow recognizes links made from ~/dots.
REPO_PATH="$(cd "$REPO_PATH" && pwd -P)"
MACOS_DIR="$REPO_PATH/macos"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

prepare_install() {
  info "Installing selected macOS components."
}

brew_packages() {
  local kind="$1"
  shift
  $SKIP_PACKAGES && return 0
  local package
  local missing=()
  if $DRY_RUN; then
    info "Would install missing Homebrew $kind packages: $*"
    return
  fi
  command -v brew >/dev/null || error "Install Homebrew first (https://brew.sh)."
  for package in "$@"; do
    if ! brew list "--$kind" --versions "${package##*/}" >/dev/null 2>&1; then
      missing+=("$package")
    fi
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    run_or_echo brew install "--$kind" "${missing[@]}"
  fi
}

stow_package() {
  local dir="$1" package="$2"
  shift 2
  if ! $DRY_RUN; then
    command -v stow >/dev/null || error "GNU Stow is required."
    (
      set -o pipefail
      stow -d "$dir" -t "$HOME" -n -R "$@" "$package" 2>&1 |
        awk '$0 != "WARNING: in simulation mode so not modifying filesystem."' >&2
    ) || return
  fi
  run_or_echo stow -d "$dir" -t "$HOME" -R "$@" "$package"
}

install_shells() {
  brew_packages formula stow
  stow_package "$REPO_PATH" shells
}

install_neovim() {
  brew_packages formula stow neovim fzf ripgrep curl tree-sitter-cli node
  stow_package "$REPO_PATH" nvim
}

terminal_installed=false
install_terminal() {
  $terminal_installed && return 0
  brew_packages formula stow
  brew_packages cask ghostty
  run_or_echo mkdir -p "$HOME/.config"
  stow_package "$REPO_PATH" terminal
  stow_package "$MACOS_DIR" terminal --no-folding
  if ! $SKIP_PACKAGES; then
    local font
    run_or_echo mkdir -p "$HOME/Library/Fonts"
    for font in "$REPO_PATH"/font/*.otf; do
      if ! cmp -s "$font" "$HOME/Library/Fonts/${font##*/}"; then
        if [[ -e "$HOME/Library/Fonts/${font##*/}" || -L "$HOME/Library/Fonts/${font##*/}" ]]; then
          info "Keeping existing font: ${font##*/}"
        else
          run_or_echo cp "$font" "$HOME/Library/Fonts/"
        fi
      fi
    done
  fi
  terminal_installed=true
}

install_wifi_helper() (
  local app="$HOME/Applications/wifi-unredactor.app"
  local revision=c4acc3e1f8093c6a365195f1240546b342aa0f56
  [[ -x "$app/Contents/MacOS/wifi-unredactor" ]] && return 0
  [[ ! -e "$app" && ! -L "$app" ]] || error "Existing Wi-Fi helper bundle needs attention: $app"
  if $DRY_RUN; then
    info "Would build wifi-unredactor at $revision and install it in ~/Applications."
    return
  fi

  mkdir -p "$HOME/Applications"
  local build
  build="$(mktemp -d "$HOME/Applications/.wifi-unredactor.XXXXXX")"
  trap 'rm -rf -- "$build"' EXIT
  git init -q "$build"
  git -C "$build" fetch --depth 1 https://github.com/noperator/wifi-unredactor.git "$revision"
  git -C "$build" checkout -q --detach FETCH_HEAD
  local executable="$build/wifi-unredactor.app/Contents/MacOS/wifi-unredactor"
  xcrun swiftc -o "$executable" "$executable.swift" -framework Cocoa -framework CoreLocation -framework CoreWLAN
  [[ ! -e "$app" && ! -L "$app" ]] || error "A Wi-Fi helper bundle already exists: $app"
  mv "$build/wifi-unredactor.app" "$app"
  info "Open ~/Applications/wifi-unredactor.app and grant it Location Services access."
)

# Move only complete, matching live trees. Other conflicts stay for Stow to report.
stow_desktop() (
  local config root="$HOME/.config" backup=""
  local moved=()
  if $DRY_RUN; then
    info "Would back up matching local KiwiDesk and SketchyBar trees before Stowing desktop."
    stow_package "$MACOS_DIR" desktop
    return
  fi
  mkdir -p "$root"
  restore_on_failure() {
    local result=$? name
    if [[ $result -ne 0 ]]; then
      for name in "${moved[@]}"; do
        if [[ -L "$root/$name" && "$root/$name" -ef "$MACOS_DIR/desktop/.config/$name" ]]; then
          unlink "$root/$name"
        fi
        if [[ ! -e "$root/$name" && ! -L "$root/$name" ]]; then
          mv "$backup/$name" "$root/$name"
        fi
      done
    fi
  }
  trap restore_on_failure EXIT
  for config in KiwiDesk sketchybar; do
    if [[ -d "$root/$config" && ! -L "$root/$config" ]] &&
      diff -qr "$root/$config" "$MACOS_DIR/desktop/.config/$config" >/dev/null; then
      if [[ -z "$backup" ]]; then
        mkdir -p "$STATE_DIR/backups"
        backup="$(mktemp -d "$STATE_DIR/backups/macos-desktop.XXXXXX")"
        info "Backing up existing desktop configuration to $backup"
      fi
      mv "$root/$config" "$backup/$config"
      moved+=("$config")
    fi
  done
  stow_package "$MACOS_DIR" desktop
)

start_desktop() {
  if $DRY_RUN; then
    info "Would start SketchyBar and KiwiDesk if needed and check initial workspace modes."
    return
  fi

  if ! brew services list --json | jq -e '.[] | select(.name == "sketchybar" and .status == "started")' >/dev/null; then
    run_or_echo brew services start sketchybar
  fi

  local state attempt workspace
  if ! state="$(kiwidesk get_state 2>/dev/null)"; then
    run_or_echo open -a KiwiDesk
    for attempt in 1 2 3 4 5; do
      sleep 1
      state="$(kiwidesk get_state 2>/dev/null)" && break
    done
  fi
  if [[ -z "$state" ]]; then
    info "Finish KiwiDesk onboarding and grant Accessibility access, then rerun install desktop."
    return
  fi

  local marker="$STATE_DIR/kiwidesk-workspaces-initialized"
  if [[ ! -f "$marker" ]]; then
    for workspace in 1 2 3 4; do
      if ! jq -e --arg id "$workspace" '.spaces[] | select((.id | tostring) == $id and .mode == "stack")' <<<"$state" >/dev/null; then
        run_or_echo kiwidesk set_mode "$workspace" stack
      fi
    done
    mkdir -p "$STATE_DIR"
    touch "$marker"
  fi
}

install_desktop() {
  install_terminal
  record_component terminal
  brew_packages formula jq felixkratz/formulae/sketchybar
  brew_packages cask kiwidesk helium-browser
  if ! $SKIP_PACKAGES; then
    install_wifi_helper
  fi
  stow_desktop
  run_or_echo "$MACOS_DIR/preferences.sh"
  start_desktop
}

remove_component() {
  local package="$1"
  case "$package" in
    desktop) run_or_echo stow -d "$MACOS_DIR" -t "$HOME" -D desktop ;;
    terminal)
      run_or_echo stow -d "$MACOS_DIR" -t "$HOME" --no-folding -D terminal
      run_or_echo stow -d "$REPO_PATH" -t "$HOME" -D terminal
      ;;
    neovim|nvim) run_or_echo stow -d "$REPO_PATH" -t "$HOME" -D nvim ;;
    shells) run_or_echo stow -d "$REPO_PATH" -t "$HOME" -D shells ;;
    *) error "Unknown component: $package" ;;
  esac
}
