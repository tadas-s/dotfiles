#!/usr/bin/env bash
#
# Clones these dotfiles into the current user's home folder and links the
# default packages into it with GNU Stow:
#
#   curl -fsSL https://raw.githubusercontent.com/tadas-s/dotfiles/master/install.sh | bash
#
# Uses HTTPS rather than SSH, so it works on throwaway VMs with no SSH keys.
# Existing files in the way (e.g. the distro's ~/.bashrc) are moved to
# ~/.dotfiles-backup/<timestamp>/. Safe to re-run.
#
# Optional environment overrides:
#   DOTFILES_DIR   where to clone       (default: ~/dotfiles)
#   DOTFILES_REPO  repository URL       (default: https://github.com/tadas-s/dotfiles.git)
#   DOTFILES_REF   branch or tag        (default: master)
#   DOTFILES_STOW  packages to stow     (default: "bash git vim"; "" to skip)

# Everything lives in functions and only runs from the last line, so a
# download cut short by the network can't execute half a script.

dotfiles_fail() {
  echo "dotfiles: $*" >&2
  exit 1
}

# Installs a command if missing; the package is named the same as the command
# on all the package managers below (true for git and stow).
dotfiles_ensure_cmd() {
  command -v "$1" >/dev/null 2>&1 && return

  echo "dotfiles: $1 not found, installing it..."
  local sudo=""
  if [ "$(id -u)" -ne 0 ]; then
    command -v sudo >/dev/null 2>&1 || dotfiles_fail "need sudo to install $1"
    sudo="sudo"
  fi

  if command -v dnf >/dev/null 2>&1; then
    $sudo dnf install -y "$1"
  elif command -v apt-get >/dev/null 2>&1; then
    $sudo apt-get update && $sudo apt-get install -y "$1"
  elif command -v pacman >/dev/null 2>&1; then
    $sudo pacman -S --noconfirm "$1"
  else
    dotfiles_fail "don't know how to install $1 here; install it and re-run"
  fi
}

dotfiles_backup() {
  mkdir -p "$(dirname "$2")"
  mv "$1" "$2"
  echo "dotfiles: moved existing $1 to $2"
}

# Links packages from checkout $1 into $HOME: dotfiles_stow <dir> <package>...
dotfiles_stow() {
  local dir="$1"
  shift
  local backup pkg rel target
  backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

  for pkg in "$@"; do
    [ -d "$dir/$pkg" ] || dotfiles_fail "no package '$pkg' in $dir"

    # Create the package's folders as real folders first. Otherwise stow
    # "folds" a missing folder into one symlink, which could turn all of
    # ~/.local into a link into this repo. Submodules (e.g. Vundle.vim) are
    # left to be linked whole.
    while IFS= read -r -d '' rel; do
      target="$HOME/${rel#./}"
      if { [ -e "$target" ] || [ -L "$target" ]; } && [ ! -d "$target" ]; then
        dotfiles_backup "$target" "$backup/${rel#./}"
      fi
      mkdir -p "$target"
    done < <(cd "$dir/$pkg" && find . -mindepth 1 -type d \
               \( -exec test -e '{}/.git' \; -prune -o -print0 \))

    # Stow won't overwrite anything, so move aside whatever is in the way of
    # the files and submodules it will link, unless it is already our link.
    while IFS= read -r -d '' rel; do
      rel="${rel#./}"
      target="$HOME/$rel"
      if { [ -e "$target" ] || [ -L "$target" ]; } && ! [ "$target" -ef "$dir/$pkg/$rel" ]; then
        dotfiles_backup "$target" "$backup/$rel"
      fi
    done < <(cd "$dir/$pkg" && find . -mindepth 1 \
               \( -type d -exec test -e '{}/.git' \; -prune -print0 \) -o \
               \( ! -type d ! -name .stow-local-ignore -print0 \))
  done

  stow --dir="$dir" --target="$HOME" "$@"
  echo "dotfiles: stowed $*"
}

dotfiles_install() {
  set -euo pipefail

  local repo="${DOTFILES_REPO:-https://github.com/tadas-s/dotfiles.git}"
  local dir="${DOTFILES_DIR:-$HOME/dotfiles}"
  local ref="${DOTFILES_REF:-master}"
  local packages
  read -r -a packages <<< "${DOTFILES_STOW-bash git vim}"

  if [ -d "$dir/.git" ]; then
    echo "dotfiles: already cloned in $dir, leaving the checkout as is."
  elif [ -e "$dir" ]; then
    dotfiles_fail "$dir exists but is not a git checkout; move it away or set DOTFILES_DIR"
  else
    dotfiles_ensure_cmd git
    echo "dotfiles: cloning $repo ($ref) into $dir"
    # No credential prompts: a wrong URL or private repo should fail, not hang.
    GIT_TERMINAL_PROMPT=0 git clone --recurse-submodules --branch "$ref" "$repo" "$dir"
  fi

  if [ "${#packages[@]}" -gt 0 ]; then
    dotfiles_ensure_cmd stow
    dotfiles_stow "$dir" "${packages[@]}"
    echo "dotfiles: done. Open a new shell to pick up the changes."
  else
    echo "dotfiles: done (nothing to stow)."
  fi
}

dotfiles_install
