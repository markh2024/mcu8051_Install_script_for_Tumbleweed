#!/usr/bin/env bash
# MCU 8051 IDE setup/dependency helper and DEB/RPM conversion utility.
# Supports Debian/Ubuntu and openSUSE (Leap/Tumbleweed).
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="8051Install"
APP_VERSION="3.0.9"
OUTPUT_DIR="${OUTPUT_DIR:-8051_IDE}"
IDE_URL="https://downloads.sourceforge.net/project/mcu8051ide/mcu8051ide/1.4.9/mcu8051ide-1.4.9.tar.gz"
IDE_SHA256="6b949e28543a441aef0b47eff106b19e49d330b7fcb7b035abe59533c5b4fd02"
IDE_VERSION="1.4.9"
SIGNAL_REPO="https://github.com/wjoye/tclsignal.git"
IDE_ROOT="${IDE_ROOT:-$HOME/mcu8051ide-$IDE_VERSION}"
SIGNAL_PATCH="${SIGNAL_PATCH:-}"
USER_BIN="${HOME}/.local/bin"
APP_DATA_DIR="${HOME}/.local/share/8051-install-helper"
TCL_LIBS=("BWidget 1.8" "Itcl 3.4-" "md5 2.0" "Tk 8.5" "img::png 1.3-" "tdom 0.8" "Signal 1.4" "Tcl 8.2")

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_RED=$'\e[91m'; C_GREEN=$'\e[92m'
  C_YELLOW=$'\e[93m'; C_BLUE=$'\e[94m'; C_MAGENTA=$'\e[95m'; C_CYAN=$'\e[96m'; C_GREY=$'\e[90m'
  TYPE_DELAY="${TYPE_DELAY:-0.004}"
else
  C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_MAGENTA=''; C_CYAN=''; C_GREY=''; TYPE_DELAY=0
fi

tw() { local colour="$1" msg="$2" i; printf '%s' "$colour"; if [[ "$TYPE_DELAY" == 0 ]]; then printf '%s' "$msg"; else for ((i=0;i<${#msg};i++)); do printf '%s' "${msg:i:1}"; sleep "$TYPE_DELAY"; done; fi; printf '%s\n' "$C_RESET"; }
info(){ tw "$C_CYAN" "$*"; }; ok(){ tw "$C_GREEN" "$*"; }; warn(){ tw "$C_YELLOW" "$*"; }; err(){ tw "$C_RED" "$*"; }; head1(){ tw "$C_BOLD$C_MAGENTA" "$*"; }
ask(){ local prompt="$1" default="${2:-}"; printf '%s%s%s' "$C_BOLD$C_CYAN" "$prompt" "$C_RESET"; IFS= read -r ANSWER || exit 0; ANSWER="${ANSWER:-$default}"; }

DISTRO="unknown"; PKG_MANAGER=""
detect_distro(){
  if [[ -r /etc/os-release ]]; then . /etc/os-release; fi
  case "${ID:-} ${ID_LIKE:-}" in
    *opensuse*|*suse*) DISTRO="opensuse"; PKG_MANAGER="zypper" ;;
    debian*|ubuntu*|*debian*|*ubuntu*) DISTRO="debian"; PKG_MANAGER="apt-get" ;;
    *) if command -v zypper >/dev/null 2>&1; then DISTRO=opensuse; PKG_MANAGER=zypper; elif command -v apt-get >/dev/null 2>&1; then DISTRO=debian; PKG_MANAGER=apt-get; fi ;;
  esac
}
install_packages(){
  (($#)) || return 0
  detect_distro

  # Do not invoke the package manager when every requested package is already
  # installed. This avoids unnecessary repository refreshes (and unrelated
  # third-party repository signature prompts) during the Signal build.
  local pkg; local -a missing=()
  case "$PKG_MANAGER" in
    zypper)
      for pkg in "$@"; do
        if ! rpm -q "$pkg" >/dev/null 2>&1; then missing+=("$pkg"); fi
      done
      if ((${#missing[@]} == 0)); then
        info "All requested packages are already installed; skipping zypper."
        return 0
      fi
      info "Installing missing packages with zypper: ${missing[*]}"
      sudo zypper --non-interactive install "${missing[@]}"
      ;;
    apt-get)
      for pkg in "$@"; do
        if ! dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q '^install ok installed$'; then
          missing+=("$pkg")
        fi
      done
      if ((${#missing[@]} == 0)); then
        info "All requested packages are already installed; skipping apt."
        return 0
      fi
      info "Installing missing packages with apt: ${missing[*]}"
      sudo apt-get update
      sudo apt-get install -y "${missing[@]}"
      ;;
    *) err "Unsupported distribution: install manually: $*"; return 1 ;;
  esac
}

menu(){
  local title="$1"; shift; local -a items=("$@") palette=("$C_GREEN" "$C_YELLOW" "$C_BLUE" "$C_MAGENTA"); local i input n=${#items[@]}
  printf '\n'; head1 "$title"
  for ((i=0;i<n;i++)); do printf '  %s%2d)%s %s%s%s\n' "$C_BOLD$C_CYAN" "$((i+1))" "$C_RESET" "${palette[i%4]}" "${items[i]}" "$C_RESET"; done
  while :; do printf '%sEnter choice (1-%d): %s' "$C_BOLD$C_CYAN" "$n" "$C_RESET"; IFS= read -r input || exit 0; if [[ "$input" =~ ^[0-9]+$ ]] && ((10#$input>=1 && 10#$input<=n)); then MENU_CHOICE=$((10#$input)); return; fi; err "Choose a number from 1 to $n."; done
}

# Display menu entries with explicit option numbers. This is used by the
# maintenance menu so its published option numbers stay stable (2 through 10).
numbered_menu(){
  local title="$1"; shift
  local -a numbers=() labels=() palette=("$C_GREEN" "$C_YELLOW" "$C_BLUE" "$C_MAGENTA")
  local input i found
  while (($# >= 2)); do
    numbers+=("$1"); labels+=("$2"); shift 2
  done
  printf '\n'; head1 "$title"
  for ((i=0;i<${#numbers[@]};i++)); do
    printf '  %s%2s)%s %s%s%s\n' "$C_BOLD$C_CYAN" "${numbers[i]}" "$C_RESET" "${palette[i%4]}" "${labels[i]}" "$C_RESET"
  done
  while :; do
    printf '%sEnter choice: %s' "$C_BOLD$C_CYAN" "$C_RESET"
    IFS= read -r input || exit 0
    found=0
    for i in "${!numbers[@]}"; do
      if [[ "$input" == "${numbers[i]}" ]]; then MENU_CHOICE="${numbers[i]}"; found=1; break; fi
    done
    ((found)) && return 0
    err 'Choose one of the displayed option numbers.'
  done
}

banner(){ [[ -t 1 ]] && clear || true; head1 "------------------------------------------------"; head1 " MCU 8051 IDE Setup & Package Conversion Helper "; head1 " Version $APP_VERSION | Debian and openSUSE "; head1 "------------------------------------------------"; detect_distro; info "Detected package platform: $DISTRO (${PKG_MANAGER:-no package manager found})"; }

# Tcl/Tk dependency helpers
ensure_tclsh(){
  if ! command -v tclsh >/dev/null 2>&1; then
    case "$DISTRO" in debian) install_packages tcl tk;; opensuse) install_packages tcl tk;; *) err "Cannot determine how to install Tcl/Tk."; return 1;; esac
  fi
  command -v tclsh >/dev/null 2>&1 || { err "tclsh remains unavailable."; return 1; }
}
detect_tcl_libdir(){ tclsh <<'TCL'
foreach want {/usr/lib64 /usr/lib /usr/local/lib} { if {[lsearch -exact $auto_path $want] >= 0} {puts $want; exit} }
puts /usr/lib
TCL
}
package_for_tcl(){
  local n="$1"
  case "$DISTRO:$n" in
    debian:Tcl|opensuse:Tcl) echo tcl;; debian:Tk|opensuse:Tk) echo tk;;
    debian:BWidget) echo bwidget;; opensuse:BWidget) echo bwidget;;
    debian:Itcl) echo tcl-itcl4;; opensuse:Itcl) echo itcl;;
    debian:md5) echo tcllib;; opensuse:md5) echo tcllib;;
    debian:img::png) echo libtk-img;; opensuse:img::png) echo tkimg;;
    debian:tdom) echo tdom;; opensuse:tdom) echo tdom;;
    *) echo "";;
  esac
}
check_tcl_packages(){
  ensure_tclsh || return 1
  MISSING_PKGS=(); local entry name ver result
  printf '\n'; head1 'Checking required Tcl/Tk packages'
  for entry in "${TCL_LIBS[@]}"; do
    name="${entry%% *}"; ver="${entry#* }"
    result="$(TCL_NAME="$name" TCL_VER="$ver" tclsh <<'TCL'
set n $env(TCL_NAME); set v $env(TCL_VER)
if {![catch {package require $n $v} r]} {puts "OK ($r)"; exit}
if {$n eq "Itcl" && [package vcompare $::tcl_version 8.6] >= 0 && ![catch {package require Itcl} r2]} {puts "OK ($r2; Tcl 8.6+ compatibility)"; exit}
if {[string match -nocase *display* $r] && [llength [package versions $n]]} {puts "OK ([lindex [package versions $n] 0]; installed, needs DISPLAY to load)"; exit}
if {[llength [package versions $n]]} {puts "FOUND ([package versions $n]); load check failed: $r"} else {puts "MISSING ($r)"}
TCL
)"
    if [[ "$result" == OK* ]]; then printf '  %s%-10s%s %s\n' "$C_GREEN" "$name" "$C_RESET" "$result"; else printf '  %s%-10s%s %s\n' "$C_RED" "$name" "$C_RESET" "$result"; MISSING_PKGS+=("$name"); fi
  done
  if ((${#MISSING_PKGS[@]})); then warn "Missing/unavailable: ${MISSING_PKGS[*]}"; else ok "All Tcl/Tk package checks passed."; fi
}
install_missing_tcl(){
  check_tcl_packages || return 1
  local n p
  local -a pkgs=() unresolved=()
  for n in "${MISSING_PKGS[@]}"; do
    p="$(package_for_tcl "$n")"
    [[ -n "$p" ]] && pkgs+=("$p")
  done
  if ((${#pkgs[@]})); then
    install_packages "${pkgs[@]}" || { err 'One or more Tcl/Tk packages could not be installed.'; return 1; }
  else
    info 'No mapped repository packages to install. Signal is handled separately.'
  fi

  check_tcl_packages || return 1
  for n in "${MISSING_PKGS[@]}"; do
    [[ "$n" == 'Signal' ]] || unresolved+=("$n")
  done
  if ((${#unresolved[@]})); then
    err "These standard Tcl/Tk packages remain unavailable: ${unresolved[*]}"
    return 1
  fi
  if ((${#MISSING_PKGS[@]})); then
    info 'Signal remains to be built by the separate TclSignal installation step.'
  fi
  return 0
}

find_tcl_config_dir(){
  # Find the tclConfig.sh matching the active tclsh, including Debian multiarch paths.
  local active_version config config_version fallback=""
  active_version="$(tclsh <<< 'puts $tcl_version' 2>/dev/null | tail -n1)"
  while IFS= read -r config; do
    [[ -r "$config" ]] || continue
    fallback="$config"
    config_version="$(grep -m1 '^TCL_VERSION=' "$config" | cut -d= -f2)"
    config_version="${config_version//\"/}"
    config_version="${config_version//\'/}"
    if [[ "$config_version" == "$active_version" ]]; then
      dirname -- "$config"
      return 0
    fi
  done < <(find /usr/lib /usr/lib64 /usr/local/lib -type f -name tclConfig.sh -print 2>/dev/null | sort -V)
  [[ -n "$fallback" ]] || return 1
  dirname -- "$fallback"
}

install_signal(){
  ensure_tclsh || return 1
  detect_distro

  local tmp libdir tcl_config_dir configure_help log
  local -a build_pkgs configure_args
  tmp="$(mktemp -d)"
  mkdir -p "$APP_DATA_DIR/logs"
  log="$APP_DATA_DIR/logs/signal-build-$(date +%Y%m%d-%H%M%S).log"

  # Tcl's auto_path is the right place to register the package index.
  libdir="$(detect_tcl_libdir | tail -n1)"
  tcl_config_dir="$(find_tcl_config_dir)" || {
    err 'Could not locate tclConfig.sh. Install the Tcl development package first.'
    rm -rf "$tmp"
    return 1
  }
  info "Active Tcl version: $(tclsh <<< 'puts $tcl_version')"
  info "Tcl configuration: $tcl_config_dir/tclConfig.sh"
  info "Tcl package directory: $libdir"

  case "$DISTRO" in
    debian) build_pkgs=(git gcc make tcl-dev) ;;
    opensuse) build_pkgs=(git gcc make tcl-devel) ;;
    *) err "Unsupported distribution for Signal build: $DISTRO"; rm -rf "$tmp"; return 1 ;;
  esac
  if ! install_packages "${build_pkgs[@]}"; then
    err 'Could not install Signal build dependencies.'
    rm -rf "$tmp"
    return 1
  fi

  info "Cloning Tcl Signal extension from $SIGNAL_REPO"
  if ! git clone --depth 1 "$SIGNAL_REPO" "$tmp/tclsignal"; then
    err 'Git clone failed; check the network connection and repository access.'
    rm -rf "$tmp"
    return 1
  fi
  [[ -x "$tmp/tclsignal/configure" ]] || {
    err 'The cloned repository does not contain an executable configure script.'
    rm -rf "$tmp"
    return 1
  }

  # Do not blindly pass configure flags. Check which options this exact
  # upstream configure script advertises before adding them.
  configure_help="$(cd "$tmp/tclsignal" && ./configure --help 2>&1 || true)"
  configure_args=()
  if grep -q -- '--prefix' <<< "$configure_help"; then
    configure_args+=("--prefix=/usr")
  fi
  if grep -q -- '--libdir' <<< "$configure_help"; then
    configure_args+=("--libdir=$libdir")
  fi
  if grep -q -- '--with-tcl' <<< "$configure_help"; then
    configure_args+=("--with-tcl=$tcl_config_dir")
  fi

  info "Running configure with supported options: ${configure_args[*]:-(automatic defaults)}"
  if ! (cd "$tmp/tclsignal" && ./configure "${configure_args[@]}" && make) 2>&1 | tee "$log"; then
    err 'Signal configure/build failed. The complete log is saved here:'
    warn "$log"
    warn 'No Signal files have been installed.'
    rm -rf "$tmp"
    return 1
  fi

  if ! sudo make -C "$tmp/tclsignal" install 2>&1 | tee -a "$log"; then
    err "Signal installation failed. See $log"
    rm -rf "$tmp"
    return 1
  fi

  # The upstream extension registers as tclsignal. MCU 8051 IDE asks for
  # package Signal 1.4, so provide a compatibility package index.
  if ! sudo mkdir -p "$libdir/Signal1.4"; then
    err "Could not create the Signal package directory: $libdir/Signal1.4"
    rm -rf "$tmp"
    return 1
  fi
  if ! printf '%s\n' \
    '# Compatibility alias for MCU 8051 IDE' \
    'package ifneeded Signal 1.4 {package require tclsignal; package provide Signal 1.4}' \
    | sudo tee "$libdir/Signal1.4/pkgIndex.tcl" >/dev/null; then
    err 'Could not write the Signal 1.4 Tcl package index.'
    rm -rf "$tmp"
    return 1
  fi

  if TCLLIBPATH="$libdir" tclsh <<< 'puts "Signal package: [package require Signal 1.4]"'; then
    ok 'Signal Tcl extension installed and verified.'
    info "Build log: $log"
    rm -rf "$tmp"
    return 0
  fi
  err 'Signal was installed, but Tcl could not load package Signal 1.4.'
  warn "Check the build log: $log"
  rm -rf "$tmp"
  return 1
}

# Create the expected executable in the installation root, then link to it
# from ~/.local/bin. Never symlink lib/main.tcl directly: the IDE's relative
# file lookups require the installation root to be its working directory.
install_ide_launcher(){
  local ide_entry="$IDE_ROOT/mcu8051ide"
  local launcher="$USER_BIN/mcu8051ide"
  local stamp backup

  [[ -f "$IDE_ROOT/lib/main.tcl" && -f "$IDE_ROOT/lib/cli.tcl" ]] || {
    err "IDE source files are incomplete under $IDE_ROOT (need lib/main.tcl and lib/cli.tcl)."
    return 1
  }

  mkdir -p "$IDE_ROOT" "$USER_BIN"

  # The IDE expects its process working directory to be the installation root.
  # Put the real executable in that root, then link ~/.local/bin to it.
  if [[ -f "$ide_entry" ]] && grep -Fq '# MCU 8051 IDE launcher.' "$ide_entry" &&
     grep -Fq 'exec tclsh lib/main.tcl' "$ide_entry"; then
    chmod 0755 "$ide_entry"
  else
    if [[ -e "$ide_entry" || -L "$ide_entry" ]]; then
      stamp="$(date +%Y%m%d-%H%M%S)"
      backup="$ide_entry.backup.$stamp"
      if ! mv -- "$ide_entry" "$backup"; then
        err "Could not preserve the existing launcher: $ide_entry"
        return 1
      fi
      warn "Previous installation-root launcher preserved as: $backup"
    fi

    cat > "$ide_entry" <<'IDE_LAUNCHER'
#!/bin/sh
# MCU 8051 IDE launcher. Resolve this file's real location so it also works
# when started through the ~/.local/bin symbolic link.
IDE_SCRIPT="$(readlink -f -- "$0" 2>/dev/null || true)"
if [ -z "$IDE_SCRIPT" ]; then
    IDE_SCRIPT="$0"
fi
IDE_ROOT="$(CDPATH= cd -- "$(dirname -- "$IDE_SCRIPT")" 2>/dev/null && pwd)" || {
    printf 'Unable to locate the MCU 8051 IDE installation directory.\n' >&2
    exit 1
}
cd "$IDE_ROOT" || exit 1

if [ ! -f "$IDE_ROOT/lib/main.tcl" ]; then
    printf 'MCU 8051 IDE main.tcl was not found in %s/lib.\n' "$IDE_ROOT" >&2
    exit 1
fi
if ! command -v tclsh >/dev/null 2>&1; then
    printf 'Unable to execute: Tcl interpreter (tclsh) is not reachable.\n' >&2
    exit 127
fi

exec tclsh lib/main.tcl "$@"
IDE_LAUNCHER
    chmod 0755 "$ide_entry"
  fi

  # Replace an old wrapper or an incorrect link, preserving regular files.
  if [[ -L "$launcher" ]] && [[ "$(readlink -f -- "$launcher" 2>/dev/null || true)" == "$(readlink -f -- "$ide_entry")" ]]; then
    ok "IDE symbolic link is already correct: $launcher"
  else
    if [[ -e "$launcher" || -L "$launcher" ]]; then
      stamp="$(date +%Y%m%d-%H%M%S)"
      backup="$launcher.backup.$stamp"
      if ! mv -- "$launcher" "$backup"; then
        err "Could not preserve the existing launcher/link: $launcher"
        return 1
      fi
      warn "Previous ~/.local/bin launcher preserved as: $backup"
    fi
    ln -s -- "$ide_entry" "$launcher" || {
      err "Could not create IDE symbolic link: $launcher"
      return 1
    }
  fi

  ok "IDE executable created: $ide_entry"
  ok "IDE symbolic link: $launcher -> $ide_entry"
}


# Download the upstream source-code tarball, validate it, and extract the
# source tree into IDE_ROOT. The downloaded archive and temporary extraction
# directory are removed after a successful installation.
download_ide(){
  local work archive extract_dir main_found payload_root new_root backup_root="" stamp
  mkdir -p "$(dirname "$IDE_ROOT")" "$USER_BIN"
  if [[ -f "$IDE_ROOT/lib/main.tcl" && -f "$IDE_ROOT/lib/cli.tcl" ]]; then
    ok "MCU 8051 IDE already extracted at $IDE_ROOT"
    install_ide_launcher || return 1
    return 0
  fi

  for tool in tar sha256sum; do
    command -v "$tool" >/dev/null 2>&1 || {
      err "Required extraction/verification tool is missing: $tool"
      return 1
    }
  done
  if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    err 'Install curl or wget to download the MCU 8051 IDE source archive.'
    return 1
  fi

  work="$(mktemp -d)"
  archive="$work/mcu8051ide-$IDE_VERSION.tar.gz"
  extract_dir="$work/extracted"
  new_root="$work/install-root"
  mkdir -p "$extract_dir" "$new_root"

  info "Downloading MCU 8051 IDE $IDE_VERSION source archive from SourceForge..."
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 "$IDE_URL" -o "$archive" || {
      rm -rf "$work"; err 'SourceForge download failed.'; return 1;
    }
  else
    wget -O "$archive" "$IDE_URL" || {
      rm -rf "$work"; err 'SourceForge download failed.'; return 1;
    }
  fi

  info 'Verifying the downloaded archive checksum...'
  if ! printf '%s  %s\n' "$IDE_SHA256" "$archive" | sha256sum -c -; then
    rm -rf "$work"
    err 'The downloaded archive checksum does not match the SourceForge SHA-256 value.'
    err 'The archive has not been extracted.'
    return 1
  fi

  if ! tar -tzf "$archive" >/dev/null 2>&1; then
    rm -rf "$work"
    err 'The SourceForge download is not a valid gzip-compressed tar archive.'
    return 1
  fi

  info "Extracting source archive into a temporary directory..."
  if ! tar --no-same-owner -xzf "$archive" -C "$extract_dir"; then
    rm -rf "$work"
    err 'Could not extract the MCU 8051 IDE source archive.'
    return 1
  fi

  main_found="$(find "$extract_dir" -type f -path '*/lib/main.tcl' -print -quit)"
  if [[ -z "$main_found" ]]; then
    rm -rf "$work"
    err 'Could not find lib/main.tcl in the extracted source archive.'
    return 1
  fi
  payload_root="$(dirname "$(dirname "$main_found")")"
  if [[ ! -f "$payload_root/lib/cli.tcl" ]]; then
    rm -rf "$work"
    err 'The extracted source tree does not contain the expected lib/cli.tcl file.'
    return 1
  fi

  info "Preparing installation tree: $IDE_ROOT"
  if ! cp -a "$payload_root"/. "$new_root"/; then
    rm -rf "$work"
    err 'Could not copy the extracted source tree into the installation staging directory.'
    return 1
  fi
  if [[ ! -f "$new_root/lib/main.tcl" || ! -f "$new_root/lib/cli.tcl" ]]; then
    rm -rf "$work"
    err 'Staged source tree failed validation; existing installation was left untouched.'
    return 1
  fi

  # Preserve any incomplete/older destination rather than deleting it.
  if [[ -e "$IDE_ROOT" || -L "$IDE_ROOT" ]]; then
    stamp="$(date +%Y%m%d-%H%M%S)"
    backup_root="$IDE_ROOT.backup.$stamp"
    if ! mv -- "$IDE_ROOT" "$backup_root"; then
      rm -rf "$work"
      err "Could not move the existing destination aside: $IDE_ROOT"
      return 1
    fi
    warn "Previous destination preserved as: $backup_root"
  fi
  if ! mv -- "$new_root" "$IDE_ROOT"; then
    if [[ -n "$backup_root" && -d "$backup_root" ]]; then mv -- "$backup_root" "$IDE_ROOT" || true; fi
    rm -rf "$work"
    err 'Could not move the validated source tree into the installation directory.'
    return 1
  fi

  rm -rf "$work"
  ok "Extracted MCU 8051 IDE $IDE_VERSION into $IDE_ROOT"
  install_ide_launcher || return 1
  case ":$PATH:" in
    *":$USER_BIN:"*) ;;
    *) warn "Add $USER_BIN to PATH (for this shell: export PATH=\"\$HOME/.local/bin:\$PATH\")" ;;
  esac
}

check_ide_link(){
  local launcher="$USER_BIN/mcu8051ide"
  local ide_entry="$IDE_ROOT/mcu8051ide"
  local resolved_launcher="" resolved_entry=""

  if [[ ! -f "$ide_entry" || ! -x "$ide_entry" ]] ||
     ! grep -Fq '# MCU 8051 IDE launcher.' "$ide_entry" 2>/dev/null ||
     ! grep -Fq 'exec tclsh lib/main.tcl' "$ide_entry" 2>/dev/null; then
    warn "The installation-root executable is missing, outdated, or not executable: $ide_entry"
    install_ide_launcher || return 1
  fi

  resolved_launcher="$(readlink -f -- "$launcher" 2>/dev/null || true)"
  resolved_entry="$(readlink -f -- "$ide_entry" 2>/dev/null || true)"
  if [[ -L "$launcher" && -n "$resolved_launcher" && "$resolved_launcher" == "$resolved_entry" ]]; then
    ok "IDE symbolic link is correct: $launcher -> $ide_entry"
    return 0
  fi

  if [[ -e "$launcher" || -L "$launcher" ]]; then
    warn "The existing launcher is not the required symbolic link: $launcher"
    ask 'Replace it with a link to the installation-root mcu8051ide executable? [Y/n]: ' 'Y'
    case "$ANSWER" in [Nn]*) warn 'IDE symbolic link was not changed.'; return 0;; esac
  else
    warn "IDE symbolic link is missing: $launcher"
  fi
  install_ide_launcher
}


# Install pipx from the distribution repositories, then use it to manage
# stcgal in the current user's isolated Python environment.
ensure_pipx(){
  detect_distro
  if ! command -v pipx >/dev/null 2>&1; then
    info 'pipx is not installed; installing the distribution package...'
    case "$DISTRO" in
      debian)
        install_packages pipx python3-venv || return 1
        ;;
      opensuse)
        # openSUSE package names can follow the active Python minor version.
        # Try the generic package first, then the versioned package names.
        local candidate installed=0
        for candidate in python3-pipx python313-pipx python312-pipx python311-pipx python-pipx; do
          if zypper --non-interactive --quiet search --match-exact --type package "$candidate" >/dev/null 2>&1; then
            if install_packages "$candidate"; then installed=1; break; fi
          fi
        done
        if (( ! installed )); then
          err 'Could not find/install pipx from the enabled openSUSE repositories.'
          return 1
        fi
        ;;
      *)
        err 'Unsupported distribution: install pipx and Python venv support manually.'
        return 1
        ;;
    esac
  fi

  command -v pipx >/dev/null 2>&1 || { err 'pipx is still unavailable after installation.'; return 1; }
  export PATH="$USER_BIN:$PATH"
  if ! pipx ensurepath >/dev/null 2>&1; then
    warn 'pipx ensurepath could not update your shell configuration; ~/.local/bin is enabled for this installer session.'
  fi
  ok "pipx is available: $(command -v pipx)"
}

ensure_stcgal(){
  ensure_pipx || return 1

  if ! command -v stcgal >/dev/null 2>&1; then
    info "Installing stcgal with USB support using pipx..."
    if ! pipx install 'stcgal[usb]'; then
      err "pipx could not install stcgal[usb]."
      return 1
    fi
  else
    ok "stcgal is already available: $(command -v stcgal)"
  fi

  export PATH="$USER_BIN:$PATH"
  if ! command -v stcgal >/dev/null 2>&1; then
    err 'stcgal was installed/reported by pipx, but its command is not on PATH.'
    warn "Ensure $USER_BIN is included in your PATH."
    return 1
  fi
  if ! stcgal -V >/dev/null 2>&1; then
    err 'The stcgal command exists, but its version check failed.'
    return 1
  fi
  ok "stcgal is ready: $(command -v stcgal)"
}

create_stcgal_plugin(){
  local plugin_dir="$IDE_ROOT/hwplugins"
  local plugin_file="$plugin_dir/stcgal_flash.tcl"
  local temp_file stamp backup

  mkdir -p "$plugin_dir" || { err "Could not create hardware plugin directory: $plugin_dir"; return 1; }
  temp_file="$(mktemp "$plugin_dir/.stcgal_flash.tcl.XXXXXX")" || return 1
  cat > "$temp_file" <<'STCGAL_PLUGIN'
# MCU 8051 IDE hardware plugin: flash the project's HEX file with stcgal.
namespace eval ::stcgal_plugin {
    variable serial_port "/dev/ttyUSB0"

    proc init {} {
        ::HwManager::add_menu_item "Flash with stcgal" ::stcgal_plugin::flash
    }

    proc flash {} {
        variable serial_port

        set proj_dir [::HwManager::get_project_dir]
        set main_path [::HwManager::get_project_main_file]
        set main_file [file rootname [file tail $main_path]]
        set hex_file [file join $proj_dir "${main_file}.hex"]

        if {![file exists $hex_file]} {
            tk_messageBox -icon error -title "HEX file not found" \
                -message "HEX file not found:\n$hex_file\n\nCompile your project first (F11)."
            return
        }

        if {[catch {exec xterm -hold -e stcgal -p $serial_port $hex_file &} err]} {
            tk_messageBox -icon error -title "Flash error" \
                -message "Could not start stcgal:\n$err\n\nCheck that xterm and stcgal are installed."
        }
    }
}

::stcgal_plugin::init
STCGAL_PLUGIN

  chmod 0644 "$temp_file"
  if [[ -f "$plugin_file" ]] && cmp -s "$temp_file" "$plugin_file"; then
    rm -f "$temp_file"
    ok "stcgal hardware plugin is already current: $plugin_file"
    return 0
  fi
  if [[ -e "$plugin_file" || -L "$plugin_file" ]]; then
    stamp="$(date +%Y%m%d-%H%M%S)"
    backup="$plugin_file.backup.$stamp"
    if ! mv -- "$plugin_file" "$backup"; then
      rm -f "$temp_file"
      err "Could not preserve the existing stcgal plugin: $plugin_file"
      return 1
    fi
    warn "Previous stcgal plugin preserved as: $backup"
  fi
  if ! mv -- "$temp_file" "$plugin_file"; then
    rm -f "$temp_file"
    err "Could not install the stcgal plugin: $plugin_file"
    return 1
  fi
  ok "Created stcgal hardware plugin: $plugin_file"
}

setup_stcgal_plugin(){
  head1 'Setting up the stcgal hardware flashing plugin'
  create_stcgal_plugin || return 1
  install_packages xterm || { warn 'xterm could not be installed; the plugin will not be able to open its flashing terminal until xterm is installed.'; }
  ensure_stcgal || {
    warn 'The IDE plugin file is installed, but stcgal is not ready. You can retry by running the installer again after fixing pipx/stcgal.'
    return 1
  }
  ok 'stcgal hardware flashing plugin setup is complete.'
}

check_sdcc(){
  local sdcc_path sdcc_dir profile="$HOME/.profile"
  if ! command -v sdcc >/dev/null 2>&1; then
    warn "SDCC is not installed. Installing it..."
    case "$DISTRO" in debian) install_packages sdcc;; opensuse) install_packages sdcc;; *) err "Install SDCC manually."; return 1;; esac
  fi
  sdcc_path="$(command -v sdcc 2>/dev/null || true)"
  if [[ -z "$sdcc_path" ]]; then err "SDCC still cannot be found after installation."; return 1; fi
  sdcc_dir="$(dirname "$(readlink -f "$sdcc_path")")"
  case ":$PATH:" in *":$sdcc_dir:"*) ;; *) export PATH="$sdcc_dir:$PATH"; info "Added $sdcc_dir to PATH for this session."; if [[ -w "$HOME" ]] && ! grep -Fq "$sdcc_dir" "$profile" 2>/dev/null; then printf '\n# Added by 8051Install: SDCC compiler\nexport PATH="%s:$PATH"\n' "$sdcc_dir" >> "$profile"; ok "Added SDCC directory to $profile"; fi;; esac
  ok "SDCC available: $sdcc_path"; sdcc --version 2>&1 | head -n1 || true
}

# Return success when the Signal fallback has already been applied. Accept
# both the separately supplied patch variants: one catch per signal, or one
# catch containing both trap registrations. Do not depend on comment wording.
signal_patch_is_applied(){
  local main_file="$1"
  grep -Fq 'signal trap SIGINT' "$main_file" &&
    grep -Fq 'signal trap SIGTERM' "$main_file" &&
    grep -Fq 'signal add SIGINT' "$main_file" &&
    grep -Fq 'signal add SIGTERM' "$main_file" &&
    grep -Eq 'catch[[:space:]]*\{' "$main_file" &&
    ! grep -Fq 'if {$::TCLX_AVAILABLE}' "$main_file"
}

# Apply the two Tcl package-version corrections, then ask for and test the
# user's Signal patch before applying it from the IDE source root.
repair_ide(){
  local ide_dir="$IDE_ROOT" main_file cli_file stamp signal_patch patch_default
  ask "MCU 8051 IDE source directory [$IDE_ROOT]: " "$IDE_ROOT"
  ide_dir="${ANSWER/#\~/$HOME}"
  ide_dir="$(realpath -m -- "$ide_dir")"
  [[ -f "$ide_dir/lib/main.tcl" && -f "$ide_dir/lib/cli.tcl" ]] || {
    err "Not an MCU 8051 IDE source tree: $ide_dir"; return 1;
  }
  main_file="$ide_dir/lib/main.tcl"
  cli_file="$ide_dir/lib/cli.tcl"

  patch_default="${SIGNAL_PATCH:-$HOME/tmp/TestingCode/mcu8051idemk2/mcu8051ide-signal.patch}"
  ask "Enter the full path to mcu8051ide-signal.patch [$patch_default]: " "$patch_default"
  signal_patch="${ANSWER/#\~/$HOME}"
  signal_patch="$(realpath -e -- "$signal_patch" 2>/dev/null || true)"
  [[ -n "$signal_patch" && -f "$signal_patch" ]] || {
    err 'Signal patch file not found. No source files have been changed.'
    return 1
  }

  if ! command -v patch >/dev/null 2>&1; then
    install_packages patch || { err 'Could not install the patch utility.'; return 1; }
  fi
  command -v patch >/dev/null 2>&1 || { err "The 'patch' utility is still unavailable."; return 1; }

  stamp="$(date +%Y%m%d-%H%M%S)"
  cp -a -- "$main_file" "$main_file.bak.$stamp"
  cp -a -- "$cli_file" "$cli_file.bak.$stamp"
  info "Backups created: *.bak.$stamp"

  # Correct both layers of the IDE's version checking:
  # 1) package require statements used during normal startup;
  # 2) LIBRARIES_TO_LOAD, used by --check-libraries.
  # Normalise any existing trailing hyphens to exactly one, making this
  # operation safe to run repeatedly.
  if grep -Eq '^[[:space:]]*\{img::png[[:space:]]+1\.3-\}' "$main_file"; then
    ok 'img::png minimum version in LIBRARIES_TO_LOAD is already corrected.'
  elif grep -Eq '^[[:space:]]*\{img::png[[:space:]]+1\.3-*\}' "$main_file"; then
    sed -i -E 's/^([[:space:]]*\{img::png[[:space:]]+1\.3)-*\}/\1-}/' "$main_file"
    ok 'Corrected img::png minimum version in LIBRARIES_TO_LOAD.'
  else
    err 'Could not find the img::png 1.3 entry in LIBRARIES_TO_LOAD.'
    return 1
  fi

  if grep -Eq '^[[:space:]]*\{Itcl[[:space:]]+3\.4-\}' "$main_file"; then
    ok 'Itcl minimum version in LIBRARIES_TO_LOAD is already corrected.'
  elif grep -Eq '^[[:space:]]*\{Itcl[[:space:]]+3\.4-*\}' "$main_file"; then
    sed -i -E 's/^([[:space:]]*\{Itcl[[:space:]]+3\.4)-*\}/\1-}/' "$main_file"
    ok 'Corrected Itcl minimum version in LIBRARIES_TO_LOAD.'
  else
    err 'Could not find the Itcl 3.4 entry in LIBRARIES_TO_LOAD.'
    return 1
  fi

  if grep -Eq 'package require img::png[[:space:]]+1\.3-([[:space:]}]|$)' "$main_file"; then
    ok 'img::png startup requirement is already corrected.'
  elif grep -Eq 'package require img::png[[:space:]]+1\.3-*([[:space:]}]|$)' "$main_file"; then
    sed -i -E 's/(package require img::png[[:space:]]+1\.3)-*/\1-/' "$main_file"
    ok 'Corrected img::png startup requirement in lib/main.tcl.'
  else
    err 'Could not find the expected img::png 1.3 startup requirement in lib/main.tcl.'
    return 1
  fi

  if grep -Eq 'package require Itcl[[:space:]]+3\.4-([[:space:]}]|$)' "$cli_file"; then
    ok 'Itcl startup requirement is already corrected.'
  elif grep -Eq 'package require Itcl[[:space:]]+3\.4-*([[:space:]]|$)' "$cli_file"; then
    sed -i -E 's/(package require Itcl[[:space:]]+3\.4)-*/\1-/' "$cli_file"
    ok 'Corrected Itcl startup requirement in lib/cli.tcl.'
  else
    err 'Could not find the expected Itcl 3.4 startup requirement in lib/cli.tcl.'
    return 1
  fi

  if signal_patch_is_applied "$main_file"; then
    ok 'Signal compatibility patch is already applied; skipping reapplication.'
  else
    info "Testing Signal patch supplied by the user: $signal_patch"
    if ! (cd "$ide_dir" && patch --dry-run --batch --forward -p1 < "$signal_patch"); then
      err 'Signal patch dry-run failed. The Signal patch has NOT been applied.'
      warn "Backups and the two Tcl version corrections remain in $ide_dir."
      return 1
    fi
    info 'Signal patch test passed. Applying it now...'
    if ! (cd "$ide_dir" && patch --batch --forward -p1 < "$signal_patch"); then
      err 'Signal patch application failed. Backups have been retained.'
      return 1
    fi
  fi

  if ! grep -Eq '^[[:space:]]*\{img::png[[:space:]]+1\.3-\}' "$main_file" ||
     ! grep -Eq '^[[:space:]]*\{Itcl[[:space:]]+3\.4-\}' "$main_file" ||
     ! grep -Eq 'package require img::png[[:space:]]+1\.3-([[:space:]}]|$)' "$main_file" ||
     ! grep -Eq 'package require Itcl[[:space:]]+3\.4-([[:space:]}]|$)' "$cli_file" ||
     ! signal_patch_is_applied "$main_file"; then
    err 'Final source verification failed; inspect the timestamped backups before proceeding.'
    return 1
  fi
  ok 'Both Tcl package-loading requirements, both library-checker minimums, and the Signal patch are verified.'
  info "IDE source root: $ide_dir"
  info "Signal patch checked: $signal_patch"
}


# Launch the installation-root executable through the user's symbolic link.
# Detach it from the menu process so the user can continue using the terminal.
launch_ide(){
  local launcher="$USER_BIN/mcu8051ide"
  if [[ ! -x "$launcher" ]]; then
    warn 'The IDE launcher is missing or not executable; attempting to create it.'
    install_ide_launcher || return 1
  fi
  info 'Launching MCU 8051 IDE...'
  nohup "$launcher" >/dev/null 2>&1 </dev/null &
  ok 'Launch command started. Check the desktop for the MCU 8051 IDE window.'
}

make_tclsh85_symlink(){
  local target link=/usr/bin/tclsh8.5
  target="$(command -v tclsh || true)"; [[ -n "$target" ]] || { err 'tclsh not installed.'; return 1; }
  if [[ -L "$link" && "$(readlink -f "$link")" == "$(readlink -f "$target")" ]]; then ok "$link already points to $target"; elif [[ -e "$link" || -L "$link" ]]; then warn "$link already exists; not replacing it."; else sudo ln -s "$target" "$link"; ok "Created $link -> $target"; fi
}

# Complete first-run setup. Option 1 in the main menu invokes this single
# function so the IDE, Tcl/Tk packages, Signal extension, source fixes, link,
# and SDCC are dealt with in one guided sequence.
full_install_ide(){
  head1 'Starting complete MCU 8051 IDE installation and configuration'
  download_ide || { err 'IDE download/extraction failed; later setup steps were skipped.'; return 1; }
  install_missing_tcl || { err 'Tcl/Tk package installation failed; later setup steps were skipped.'; return 1; }
  install_signal || { err 'Signal extension build/installation failed; later setup steps were skipped.'; return 1; }
  repair_ide || { err 'Tcl source corrections or Signal patch step failed; later setup steps were skipped.'; return 1; }
  check_ide_link || { err 'IDE launcher/symbolic-link setup failed.'; return 1; }
  check_sdcc || { err 'SDCC setup failed.'; return 1; }
  # The flashing plugin is an optional hardware feature: keep the IDE setup
  # usable even if pipx/stcgal cannot be installed on this machine.
  setup_stcgal_plugin || warn 'The IDE is installed, but stcgal plugin setup needs attention.'
  ok 'Complete MCU 8051 IDE setup sequence finished.'
  info "Installation directory: $IDE_ROOT"
  info "Application command: $USER_BIN/mcu8051ide"
}

tcl_menu(){
  while :; do
    numbered_menu 'Tcl/Tk package and IDE maintenance' \
      2 'Install missing standard Tcl/Tk packages' \
      3 'Build/install Signal Tcl extension' \
      4 'Check Tcl/Tk packages' \
      5 'Check IDE soft link' \
      6 'Apply Tcl version fixes and test/apply Signal patch' \
      7 'Check/install SDCC and configure PATH' \
      8 'Create/check tclsh8.5 compatibility link' \
      9 'Launch MCU 8051 IDE' \
      10 'Return to main menu'
    case "$MENU_CHOICE" in
      2) install_missing_tcl;;
      3) install_signal || warn 'Signal installation did not complete.';;
      4) check_tcl_packages;;
      5) check_ide_link;;
      6) repair_ide;;
      7) check_sdcc;;
      8) make_tclsh85_symlink;;
      9) launch_ide;;
      10) return;;
    esac
  done
}


# Alien/package conversion retained from the original helper.
ensure_alien_tools(){
  local -a missing=() packages=(); local p
  for p in alien dpkg-deb rpmbuild; do command -v "$p" >/dev/null 2>&1 || missing+=("$p"); done
  ((${#missing[@]})) || { ok 'Alien and package conversion tools are already installed.'; return 0; }
  if [[ "$DISTRO" == debian ]]; then
    packages=(alien dpkg rpm)
  elif [[ "$DISTRO" == opensuse ]]; then
    packages=(alien dpkg rpm-build)
  else
    err 'Cannot determine the package names needed for Alien.'; return 1
  fi
  install_packages "${packages[@]}" || warn 'Some conversion tools may still need manual installation.'
  command -v alien >/dev/null 2>&1 || { err 'Alien is unavailable in enabled repositories. Install alien manually, then retry.'; return 1; }
  command -v dpkg-deb >/dev/null 2>&1 || { err 'dpkg-deb is still missing.'; return 1; }
  command -v rpmbuild >/dev/null 2>&1 || { err 'rpmbuild is still missing.'; return 1; }
}
convert_package(){
  ensure_alien_tools || return 1
  ask 'Enter the full path to a .deb or .rpm package: ' ''; local pkg="${ANSWER/#\~/$HOME}" fmt arch build scripts log rc=0
  [[ -f "$pkg" ]] || { err "File not found: $pkg"; return 1; }; pkg="$(realpath "$pkg")"
  case "$pkg" in *.deb) fmt=--to-rpm; arch=x86_64;; *.rpm) fmt=--to-deb; arch=amd64;; *) err 'File must end in .deb or .rpm'; return 1;; esac
  menu 'Build mode' 'Generate build tree only (-g)' 'Build complete package'; [[ $MENU_CHOICE == 1 ]] && build=-g || build=''
  menu 'Include maintainer scripts?' 'Yes (--scripts)' 'No'; [[ $MENU_CHOICE == 1 ]] && scripts=--scripts || scripts=''
  ask "Target architecture [$arch]: " "$arch"; arch="$ANSWER"; mkdir -p "$OUTPUT_DIR"; log="$OUTPUT_DIR/alien-$(date +%Y%m%d-%H%M%S).log"
  local -a args=("$fmt" "--target=$arch" -v); [[ -n "$build" ]] && args+=("$build"); [[ -n "$scripts" ]] && args+=("$scripts"); args+=("$pkg")
  info "Running alien; log: $log"; (cd "$OUTPUT_DIR" && sudo alien "${args[@]}" 2>&1 | tee "$(basename "$log")") || rc=$?; sudo chown -R "$(id -un):$(id -gn)" "$OUTPUT_DIR" || true
  ((rc==0)) && ok "Conversion complete: $OUTPUT_DIR" || err "Alien failed with status $rc; see $log"
}

main(){
  banner
  while :; do
    menu 'Main menu' \
      'Download/install MCU 8051 IDE from SourceForge (complete setup)' \
      'Tcl/Tk package and Signal maintenance' \
      'Check/install SDCC and configure PATH' \
      'Check IDE soft link' \
      'Launch MCU 8051 IDE' \
      'Convert a package (.deb <-> .rpm)' \
      'Exit'
    case "$MENU_CHOICE" in
      1) full_install_ide;;
      2) tcl_menu;;
      3) check_sdcc;;
      4) check_ide_link;;
      5) launch_ide;;
      6) convert_package;;
      7) info 'Goodbye.'; exit 0;;
    esac
  done
}

# Allow controlled function-level tests by sourcing this file without
# starting the interactive menu.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
