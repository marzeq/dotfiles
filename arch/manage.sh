#!/usr/bin/env bash

SOURCE_BUILD_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/marzeq-dotfiles/source-builds"
LOCAL_BIN="$HOME/.local/bin"

SHELLS_DEPS=("stow" "zsh" "bash" "git")
NEOVIM_DEPS=("stow" "neovim" "fzf" "ripgrep" "curl" "tree-sitter-cli" "nodejs")
TERMINAL_DEPS=("stow" "ghostty")
DESKTOP_DEPS=(
  "stow" "hyprland"
  ".AUR:python-ignis"
  "python-pillow" "python-rapidfuzz"
  "gnome-bluetooth-3.0" "dart-sass" "brightnessctl" "playerctl"
  "python-pam" "python-aiohttp"
  "power-profiles-daemon" "bc" "cantarell-fonts"
  "gdm"
  "xdg-desktop-portal-hyprland" "xdg-desktop-portal-gtk" "polkit-gnome"
  "qt5-wayland" "qt6-wayland"
  "pipewire" "pipewire-pulse" "pipewire-alsa"
  "gst-plugin-pipewire" "alsa-utils"
  "swww" "hyprpicker" "hypridle" "hyprlock"
  "grim" "slurp"
  "imagemagick" "tesseract" "tesseract-data-eng"
  "go" "sdl3" "sdl3_image" "pkgconf"
  ".PARU"
  "wl-clipboard" "wl-clip-persist"
  "pamixer" "pavucontrol"
  "nwg-displays"
  "adw-gtk-theme"
  "pacman-contrib"
  "fontconfig"
  "nautilus" "gvfs" "gvfs-smb"
  ".AUR:helium-browser-bin"
  "gnome-keyring" "gcr-4"
)

install_paru() {
  run_or_echo git clone https://aur.archlinux.org/paru.git /tmp/paru
  run_or_echo sudo pacman -S --noconfirm --needed base-devel
  run_or_echo bash -c "cd /tmp/paru && makepkg -si"
  run_or_echo rm -rf /tmp/paru
}

install_packages() {
  local aur_packages=()
  local pacman_packages=()
  local need_paru=false
  for package in "$@"; do
    if [[ $package == .AUR:* ]]; then
      aur_packages+=("${package:5}")
      need_paru=true
    elif [[ $package == .PARU ]]; then
      need_paru=true
    else
      pacman_packages+=("$package")
    fi
  done

  if [[ $need_paru == true ]]; then
    install_paru
  fi

  if [[ ${#aur_packages[@]} -gt 0 ]]; then
    run_or_echo paru -S --noconfirm "${aur_packages[@]}"
  fi

  if [[ ${#pacman_packages[@]} -gt 0 ]]; then
    run_or_echo sudo pacman -S --noconfirm "${pacman_packages[@]}"
  fi
}

install_fonts() {
  local os
  os="$(uname -s)"
  local font_dir=""
  case "$os" in
    Linux*) font_dir="$HOME/.local/share/fonts" ;;
    Darwin*) font_dir="$HOME/Library/Fonts" ;;
    *) return 0 ;;
  esac
  run_or_echo mkdir -p "$font_dir"
  for font in "$@"; do
    [[ -f "$font" ]] && run_or_echo cp -f "$font" "$font_dir/"
  done
  [[ "$os" == "Linux" ]] && run_or_echo fc-cache -f "$font_dir"
}

shells_installed=false
install_shells() {
  ensure_package shells
  $shells_installed && return
  shells_installed=true
  if ! $SKIP_PACKAGES; then
    info "Installing shells..."
    install_packages "${SHELLS_DEPS[@]}"
  fi
  [[ -f "$HOME/.bashrc" && ! -L "$HOME/.bashrc" ]] && run_or_echo mv "$HOME/.bashrc" "$HOME/.bashrc.bak"
  [[ -f "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]] && run_or_echo mv "$HOME/.zshrc" "$HOME/.zshrc.bak"
  run_or_echo stow -d "$REPO_PATH" -t "$HOME" shells

  if ! $DRY_RUN; then
    read -p "Set zsh as default shell? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
      run_or_echo chsh -s "$(which zsh)"
      info "Default shell set to zsh. You may need to log out and back in for this to take effect."
    else
      info "Default shell left unchanged."
    fi
  fi
}

neovim_installed=false
install_neovim() {
  ensure_package nvim
  $neovim_installed && return
  neovim_installed=true
  if ! $SKIP_PACKAGES; then
    info "Installing neovim..."
    install_packages "${NEOVIM_DEPS[@]}"
  fi
  run_or_echo stow -d "$REPO_PATH" -t "$HOME" nvim
}

terminal_installed=false
install_terminal() {
  ensure_package terminal
  ensure_package font
  $terminal_installed && return
  terminal_installed=true
  if ! $SKIP_PACKAGES; then
    info "Installing terminal..."
    install_packages "${TERMINAL_DEPS[@]}"
    install_fonts "$REPO_PATH/font"/*.otf
  fi
  run_or_echo stow -d "$REPO_PATH" -t "$HOME" terminal
}


install_goignis() {
  run_or_echo git clone https://aur.archlinux.org/goignis.git /tmp/goignis
  run_or_echo sudo pacman -S --noconfirm --needed base-devel
  run_or_echo bash -c "cd /tmp/goignis && makepkg --nocheck -si"
  run_or_echo rm -rf /tmp/goignis
}

build_desktop_tool() (
  local name="$1"
  local repo="$2"
  local cache_file="$SOURCE_BUILD_CACHE/$name.commit"
  local installed_binary="$LOCAL_BIN/$name"

  if $DRY_RUN; then
    info "Would check and, if needed, build $name from $repo (dev)."
    return
  fi

  info "Checking $name source..."
  local remote_ref
  remote_ref="$(git ls-remote "$repo" refs/heads/dev)" \
    || error "Failed to check the latest $name commit."
  local latest_commit="${remote_ref%%[[:space:]]*}"
  [[ "$latest_commit" =~ ^[0-9a-fA-F]{40,64}$ ]] \
    || error "The $name dev branch did not return a valid commit hash."

  local built_commit=""
  [[ -f "$cache_file" ]] && read -r built_commit < "$cache_file"
  if [[ "$built_commit" == "$latest_commit" && -x "$installed_binary" ]]; then
    info "$name is already built from the latest dev commit."
    return
  fi

  local build_root
  build_root="$(mktemp -d "${TMPDIR:-/tmp}/marzeq-dotfiles-$name.XXXXXX")"
  local binary_tmp="$installed_binary.tmp.$$"
  local cache_tmp="$cache_file.tmp.$$"
  trap 'rm -rf "$build_root"; rm -f "$binary_tmp" "$cache_tmp"' EXIT

  git clone --depth 1 --branch dev --single-branch "$repo" "$build_root/source" \
    || error "Failed to clone $name."

  local artifact
  case "$name" in
    mexe)
      (
        cd "$build_root/source"
        go build -trimpath -o "$build_root/mexe" ./cmd/mexe
      ) || error "Failed to build mexe."
      artifact="$build_root/mexe"
      ;;
    accent-extract)
      make -C "$build_root/source" -j"$(nproc)" \
        || error "Failed to build accent-extract."
      artifact="$build_root/source/accent-extract"
      ;;
    *)
      error "Unknown source-built desktop tool: $name"
      ;;
  esac

  install -Dm755 "$artifact" "$binary_tmp"
  mv "$binary_tmp" "$installed_binary"
  mkdir -p "$SOURCE_BUILD_CACHE"
  git -C "$build_root/source" rev-parse HEAD > "$cache_tmp"
  mv "$cache_tmp" "$cache_file"
  info "Installed $name to $installed_binary."
)

install_desktop_tools() {
  build_desktop_tool "mexe" "https://github.com/marzeq/mexe.git"
  build_desktop_tool \
    "accent-extract" \
    "https://git.marzeq.foo/clone/marzeq/accent-extract.git"
}

desktop_installed=false
install_desktop() {
  ensure_package desktop
  install_terminal
  $desktop_installed && return
  desktop_installed=true
  if ! $SKIP_PACKAGES; then
    info "Installing desktop..."
    install_packages "${DESKTOP_DEPS[@]}"
    install_goignis
  fi
  install_desktop_tools
  run_or_echo stow -d "$REPO_PATH" -t "$HOME" desktop
  run_or_echo sudo systemctl enable gdm
  run_or_echo systemctl --user enable gcr-ssh-agent.socket
  run_or_echo mkdir -p "$HOME/.local/share/ignis"
  local optsf="$HOME/.local/share/ignis/opts.lua"
  if [[ ! -f "$optsf" ]] && ! $DRY_RUN; then
    printf '%s\n' 'return {}' > "$optsf"
  fi
  run_or_echo touch \
    "$HOME/.local/share/ignis/hyprland.lua" \
    "$HOME/.local/share/ignis/hyprlock.conf" \
    "$HOME/.local/share/ignis/monitors.lua" \
    "$HOME/.config/hypr/hyprland-custom.lua"

  if ! $DRY_RUN; then
    info "Use Ignis Settings to configure your displays and shortcuts."
    echo -e "${GREEN_BOLD}You can reboot now.${RESET}"
    read -p "Reboot now? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
      run_or_echo systemctl reboot
    fi
  fi
}

prepare_install() {
  [[ -f "/etc/arch-release" ]] || error "Arch Linux only."
  [[ ! -f "/run/archiso/cowspace" ]] || error "Do not run in live environment. Install Arch and run this script from there."
  [[ "$(uname -m)" == "x86_64" ]] || error "x86_64 only."

  if ! $DRY_RUN; then
    info "ATTENTION! This will install packages and modify your system."
    read -p "Proceed? (y/n) " -n 1 -r
    echo
    [[ $REPLY =~ ^[Yy]$ ]] || error "Aborted."
  else
    info "Dry run mode: no changes will be made."
  fi

  run_or_echo sudo pacman -Syy

}

remove_component() {
  local comp="$1"
  if [[ ! -d "$REPO_PATH/$comp" ]]; then
    info "Component $comp not present in repo; skipping unstow."
  else
    run_or_echo stow -d "$REPO_PATH" -t "$HOME" -D "$comp"
  fi
  if [[ "$comp" == "desktop" ]]; then
    run_or_echo rm -f "$LOCAL_BIN/mexe" "$LOCAL_BIN/accent-extract"
    run_or_echo rm -f \
      "$SOURCE_BUILD_CACHE/mexe.commit" \
      "$SOURCE_BUILD_CACHE/accent-extract.commit"
  fi
}
