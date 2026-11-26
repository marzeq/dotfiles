#!/bin/bash
set -e

[[ "$(uname -s)" == Darwin && $EUID -ne 0 ]] || {
  echo "Run this bootstrap as a regular macOS user." >&2
  exit 1
}

repo="$HOME/.local/share/marzeq/dotfiles"
cli="$HOME/.local/bin/marzeq-dotfiles"
source_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
if [[ ! -f "$source_dir/macos/manage.sh" ]] || ! git -C "$source_dir" rev-parse --show-toplevel >/dev/null 2>&1; then
  source_dir=""
fi

if [[ -e "$repo" || -L "$repo" ]]; then
  if [[ ! -e "$repo/.git" ]] || [[ -n "$source_dir" && ! "$source_dir" -ef "$repo" ]]; then
    echo "The managed checkout path is already in use: $repo" >&2
    exit 1
  fi
fi
if [[ -e "$cli" || -L "$cli" ]]; then
  if [[ ! -L "$cli" ]] || { [[ ! "$cli" -ef "$repo/marzeq-dotfiles" ]] && [[ -z "$source_dir" || ! "$cli" -ef "$source_dir/marzeq-dotfiles" ]]; }; then
    echo "The CLI path is already in use: $cli" >&2
    exit 1
  fi
fi

mkdir -p "$(dirname "$repo")" "$(dirname "$cli")"
if [[ ! -e "$repo/.git" ]]; then
  if [[ -n "$source_dir" ]]; then
    ln -s "$source_dir" "$repo"
  else
    git clone --branch dev https://github.com/marzeq/dotfiles.git "$repo"
  fi
fi
[[ -x "$repo/marzeq-dotfiles" ]]
if [[ ! -L "$cli" ]]; then
  ln -s "$repo/marzeq-dotfiles" "$cli"
fi
printf 'Managed checkout: %s\nRun %s install all (or select components).\n' "$repo" "$cli"
