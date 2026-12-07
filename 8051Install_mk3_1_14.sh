#!/usr/bin/env bash
# MCU 8051 IDE setup/dependency helper and DEB/RPM conversion utility.
# Supports Debian/Ubuntu and openSUSE (Leap/Tumbleweed).
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="8051Install"
APP_VERSION="3.1.0"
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
  C_WHITE=$'\e[97m'; C_ORANGE=$'\e[38;5;208m'; C_PINK=$'\e[38;5;204m'
  TYPE_DELAY="${TYPE_DELAY:-0.004}"
else
  C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_MAGENTA=''; C_CYAN=''; C_GREY=''
  C_WHITE=''; C_ORANGE=''; C_PINK=''; TYPE_DELAY=0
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

# ---------------------------------------------------------------------------
# Terminal interface: nested double-line frames, rainbow block-letter banner
# and colour-cycled menus. The layout adapts to the terminal width (up to 80
# columns). Colours and frame styles are all set in the variables below.
# ---------------------------------------------------------------------------
UI_UTF8=0
case "$(locale charmap 2>/dev/null || true)" in UTF-8) UI_UTF8=1;; esac
if [[ "$UI_UTF8" == 1 ]]; then
  B_H='═'; B_V='║'; B_TL='╔'; B_TR='╗'; B_BL='╚'; B_BR='╝'
else
  B_H='='; B_V='|'; B_TL='+'; B_TR='+'; B_BL='+'; B_BR='+'   # ASCII fallback
fi
FRM_O="$C_MAGENTA"; FRM_I="$C_MAGENTA"; ART_SHADOW="$C_MAGENTA"
ART_ROW_COLOURS=("$C_RED" "$C_ORANGE" "$C_YELLOW" "$C_GREEN" "$C_CYAN" "$C_MAGENTA")
UI_W=72

# Banner lettering (figlet "ANSI Shadow"): wide = "MCU 8051", narrow = "8051".
# The narrow version is used automatically on terminals under 69 columns.
ART_WIDE=(
  '███╗   ███╗ ██████╗██╗   ██╗     █████╗  ██████╗ ███████╗ ██╗'
  '████╗ ████║██╔════╝██║   ██║    ██╔══██╗██╔═████╗██╔════╝███║'
  '██╔████╔██║██║     ██║   ██║    ╚█████╔╝██║██╔██║███████╗╚██║'
  '██║╚██╔╝██║██║     ██║   ██║    ██╔══██╗████╔╝██║╚════██║ ██║'
  '██║ ╚═╝ ██║╚██████╗╚██████╔╝    ╚█████╔╝╚██████╔╝███████║ ██║'
  '╚═╝     ╚═╝ ╚═════╝ ╚═════╝      ╚════╝  ╚═════╝ ╚══════╝ ╚═╝'
)
ART_NARROW=(
  ' █████╗  ██████╗ ███████╗ ██╗'
  '██╔══██╗██╔═████╗██╔════╝███║'
  '╚█████╔╝██║██╔██║███████╗╚██║'
  '██╔══██╗████╔╝██║╚════██║ ██║'
  '╚█████╔╝╚██████╔╝███████║ ██║'
  ' ╚════╝  ╚═════╝ ╚══════╝ ╚═╝'
)

ui_setup(){
  local cols
  cols="$(tput cols 2>/dev/null || true)"
  [[ "$cols" =~ ^[0-9]+$ ]] || cols=80
  UI_W=$((cols - 8))
  if ((UI_W > 72)); then UI_W=72; fi
  if ((UI_W < 40)); then UI_W=40; fi
}

# Typewriter output without a trailing newline (used inside frames).
typ(){
  local colour="$1" msg="$2" i
  printf '%s' "$colour"
  if [[ "$TYPE_DELAY" == 0 ]]; then printf '%s' "$msg"; else for ((i=0;i<${#msg};i++)); do printf '%s' "${msg:i:1}"; sleep "$TYPE_DELAY"; done; fi
  printf '%s' "$C_RESET"
}

_hr(){ local s; printf -v s '%*s' "$1" ''; printf '%s' "${s// /$B_H}"; }
_pad(){ printf '%*s' "$1" ''; }
_edge_l(){ printf '%s%s%s %s%s%s ' "$FRM_O" "$B_V" "$C_RESET" "$FRM_I" "$B_V" "$C_RESET"; }
_edge_r(){ printf ' %s%s%s %s%s%s\n' "$FRM_I" "$B_V" "$C_RESET" "$FRM_O" "$B_V" "$C_RESET"; }
f_otop(){ printf '%s%s%s%s%s\n' "$FRM_O" "$B_TL" "$(_hr $((UI_W + 6)))" "$B_TR" "$C_RESET"; }
f_obot(){ printf '%s%s%s%s%s\n' "$FRM_O" "$B_BL" "$(_hr $((UI_W + 6)))" "$B_BR" "$C_RESET"; }
f_itop(){ printf '%s%s%s %s%s%s%s%s %s%s%s\n' "$FRM_O" "$B_V" "$C_RESET" "$FRM_I" "$B_TL" "$(_hr $((UI_W + 2)))" "$B_TR" "$C_RESET" "$FRM_O" "$B_V" "$C_RESET"; }
f_ibot(){ printf '%s%s%s %s%s%s%s%s %s%s%s\n' "$FRM_O" "$B_V" "$C_RESET" "$FRM_I" "$B_BL" "$(_hr $((UI_W + 2)))" "$B_BR" "$C_RESET" "$FRM_O" "$B_V" "$C_RESET"; }

# row <colour> <left|center> <plain text>: one framed line, typed out.
row(){
  local colour="$1" align="$2" text="$3" pad l r
  pad=$((UI_W - ${#text})); if ((pad < 0)); then pad=0; fi
  l=0; if [[ "$align" == center ]]; then l=$((pad / 2)); fi
  r=$((pad - l))
  _edge_l; _pad "$l"; typ "$colour" "$text"; _pad "$r"; _edge_r
}
# row_rich <plain text (for width)> <pre-coloured text>: centred, printed at once.
row_rich(){
  local plain="$1" coloured="$2" pad l r
  pad=$((UI_W - ${#plain})); if ((pad < 0)); then pad=0; fi
  l=$((pad / 2)); r=$((pad - l))
  _edge_l; _pad "$l"; printf '%s' "$coloured"; _pad "$r"; _edge_r
}

# Rainbow block letters: each row of fill blocks gets its own colour, the
# shadow strokes are drawn in ART_SHADOW.
art_rows(){
  local -a art=(); local line ch cur want out w=0 l r i j
  if ((UI_W >= 61)); then art=("${ART_WIDE[@]}"); else art=("${ART_NARROW[@]}"); fi
  for line in "${art[@]}"; do if ((${#line} > w)); then w=${#line}; fi; done
  l=$(((UI_W - w) / 2)); r=$((UI_W - w - l))
  for ((i=0;i<${#art[@]};i++)); do
    line="${art[i]}"
    while ((${#line} < w)); do line+=' '; done
    out=''; cur=''
    for ((j=0;j<${#line};j++)); do
      ch="${line:j:1}"
      case "$ch" in
        ' ') out+=' '; continue;;
        '█') want="${ART_ROW_COLOURS[i % 6]}";;
        *)   want="$ART_SHADOW";;
      esac
      if [[ "$want" != "$cur" ]]; then out+="$want"; cur="$want"; fi
      out+="$ch"
    done
    out+="$C_RESET"
    _edge_l; _pad "$l"; printf '%s' "$out"; _pad "$r"; _edge_r
  done
}

banner(){
  local title='MCU 8051 INSTALL' d t dv tv
  if [[ -t 1 ]]; then clear || true; fi
  ui_setup; detect_distro
  dv="$(date '+%A, %d %B %Y')"; tv="$(date '+%H:%M:%S %Z')"
  f_otop
  f_itop
  row '' center ''
  if [[ "$UI_UTF8" == 1 ]]; then art_rows; row '' center ''; fi
  row "$C_BOLD$C_YELLOW" center "$title"
  f_ibot
  f_itop
  row "$C_BOLD$C_CYAN" center 'Written by MD Harrington'
  row "$C_BOLD$C_GREEN" center 'Bexleyheath, Kent, UK'
  d="${C_ORANGE}Date: ${C_BOLD}${C_WHITE}${dv}${C_RESET}"; t="${C_ORANGE}Time: ${C_BOLD}${C_WHITE}${tv}${C_RESET}"
  if ((${#dv} + ${#tv} + 14 <= UI_W)); then
    row_rich "Date: $dv  Time: $tv" "$d  $t"
  else
    row_rich "Date: $dv" "$d"; row_rich "Time: $tv" "$t"
  fi
  row "$C_WHITE" center "Version $APP_VERSION | Platform: $DISTRO (${PKG_MANAGER:-none found})"
  f_ibot
  f_obot
}

# numbered_menu <title> <number> <label> [<number> <label> ...]
# Draws a framed menu with the given option numbers (so published numbers stay
# stable) and sets MENU_CHOICE. Long labels wrap with a hanging indent.
numbered_menu(){
  local title="$1"; shift
  local -a numbers=() labels=() parts=() palette=("$C_GREEN" "$C_CYAN" "$C_BLUE" "$C_ORANGE" "$C_MAGENTA" "$C_PINK")
  local input i j n lo hi numw=1 col prefix indent
  while (($# >= 2)); do numbers+=("$1"); labels+=("$2"); shift 2; done
  lo="${numbers[0]}"; hi="${numbers[0]}"
  for n in "${numbers[@]}"; do
    if ((n < lo)); then lo=$n; fi
    if ((n > hi)); then hi=$n; fi
    if ((${#n} > numw)); then numw=${#n}; fi
  done
  ui_setup
  printf '\n'
  f_otop
  f_itop; row "$C_BOLD$C_WHITE" center "$title"; f_ibot
  f_itop
  for ((i=0;i<${#numbers[@]};i++)); do
    if [[ "${numbers[i]}" == 0 ]]; then col="$C_RED"; else col="${palette[i % 6]}"; fi
    printf -v prefix '  %*s) ' "$numw" "${numbers[i]}"
    printf -v indent '%*s' "${#prefix}" ''
    mapfile -t parts < <(printf '%s\n' "${labels[i]}" | fold -s -w $((UI_W - ${#prefix})))
    row "$C_BOLD$col" left "${prefix}${parts[0]:-}"
    for ((j=1;j<${#parts[@]};j++)); do row "$C_BOLD$col" left "${indent}${parts[j]}"; done
  done
  f_ibot
  f_obot
  printf '\n'
  while :; do
    printf '%sSelect an option [%s-%s]: %s' "$C_BOLD$C_CYAN" "$lo" "$hi" "$C_RESET"
    IFS= read -r input || exit 0
    for ((i=0;i<${#numbers[@]};i++)); do
      if [[ "$input" == "${numbers[i]}" ]]; then MENU_CHOICE="${numbers[i]}"; return 0; fi
    done
    err 'Choose one of the displayed option numbers.'
  done
}

# menu <title> <item> [<item> ...]: same look, items numbered 1..n.
menu(){
  local title="$1"; shift
  local -a args=(); local i=1 item
  for item in "$@"; do args+=("$i" "$item"); i=$((i + 1)); done
  numbered_menu "$title" "${args[@]}"
}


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

# Restore a missing pipx application link without rebuilding an existing
# virtual environment. pipx expose is preferred; the direct symlink fallback
# is used only when the venv app exists and its target path is genuinely free.
restore_stcgal_command(){
  local pipx_home="${PIPX_HOME:-$HOME/.local/share/pipx}"
  local pipx_bin="${PIPX_BIN_DIR:-$USER_BIN}"
  local detected app link

  if command -v pipx >/dev/null 2>&1; then
    detected="$(pipx environment --value PIPX_HOME 2>/dev/null || true)"
    [[ -n "$detected" ]] && pipx_home="$detected"
    detected="$(pipx environment --value PIPX_BIN_DIR 2>/dev/null || true)"
    [[ -n "$detected" ]] && pipx_bin="$detected"
  fi

  export PATH="$pipx_bin:$USER_BIN:$PATH"
  hash -r
  command -v stcgal >/dev/null 2>&1 && return 0

  # Newer pipx versions can restore missing application symlinks in-place.
  if command -v pipx >/dev/null 2>&1; then
    pipx expose stcgal >/dev/null 2>&1 || true
    export PATH="$pipx_bin:$USER_BIN:$PATH"
    hash -r
    command -v stcgal >/dev/null 2>&1 && return 0
  fi

  # Compatibility fallback for older pipx releases or damaged exposure
  # metadata. This does not reinstall or modify the Python environment.
  app="$pipx_home/venvs/stcgal/bin/stcgal"
  if [[ -x "$app" ]]; then
    mkdir -p "$pipx_bin" || return 1
    link="$pipx_bin/stcgal"

    if [[ -L "$link" && ! -e "$link" ]]; then
      rm -f -- "$link" || return 1
    fi

    if [[ -e "$link" || -L "$link" ]]; then
      if [[ -x "$link" ]]; then
        export PATH="$pipx_bin:$USER_BIN:$PATH"
        hash -r
        command -v stcgal >/dev/null 2>&1 && return 0
      fi
      warn "Cannot restore stcgal: an existing non-executable file occupies $link"
      return 1
    fi

    if ln -s "$app" "$link"; then
      export PATH="$pipx_bin:$USER_BIN:$PATH"
      hash -r
      if command -v stcgal >/dev/null 2>&1; then
        ok "Restored the missing pipx command link: $link"
        return 0
      fi
    fi
  fi

  return 1
}

ensure_stcgal(){
  ensure_pipx || return 1

  if restore_stcgal_command; then
    ok "Existing stcgal installation is available: $(command -v stcgal)"
  else
    info "Installing stcgal with USB support using pipx..."
    if ! pipx install 'stcgal[usb]'; then
      err "pipx could not install stcgal[usb]."
      return 1
    fi

    # pipx can report that the package is already installed while its app
    # symlink is missing. Repair that exposure before reporting failure.
    if ! restore_stcgal_command; then
      err 'stcgal was installed/reported by pipx, but its command link could not be restored.'
      warn "Check the pipx environment and the application link in $USER_BIN."
      return 1
    fi
  fi

  if ! stcgal -V >/dev/null 2>&1; then
    err 'The stcgal command exists, but its version check failed.'
    return 1
  fi
  ok "stcgal is ready: $(command -v stcgal)"
}

# Report both programmer launchers without changing or preferring either one.
check_stcgal_installation(){
  local offer_install="${1:-yes}" found=0 candidate
  export PATH="$USER_BIN:$PATH"

  head1 'Checking STCGAL programmer installations'
  if ! command -v stcgal >/dev/null 2>&1 && command -v pipx >/dev/null 2>&1; then
    info 'Checking whether an existing pipx environment has a missing command link...'
    if restore_stcgal_command; then
      ok "Restored access to the existing stcgal installation: $(command -v stcgal)"
    fi
  fi
  if command -v stcgal >/dev/null 2>&1; then
    candidate="$(command -v stcgal)"
    ok "Standard stcgal found: $candidate"
    stcgal -V 2>&1 || warn 'The standard stcgal command did not return a successful version check.'
    found=1
  else
    warn 'Standard stcgal is not installed or is not available on PATH.'
  fi

  if [[ -x "$USER_BIN/stcgal-custom" ]]; then
    ok "Custom stcgal launcher found: $USER_BIN/stcgal-custom"
    "$USER_BIN/stcgal-custom" --version 2>&1 || warn 'The custom stcgal launcher did not return a successful version check.'
    found=1
  elif command -v stcgal-custom >/dev/null 2>&1; then
    candidate="$(command -v stcgal-custom)"
    ok "Custom stcgal launcher found: $candidate"
    stcgal-custom --version 2>&1 || warn 'The custom stcgal launcher did not return a successful version check.'
    found=1
  else
    info 'Custom stcgal launcher has not been created yet.'
  fi

  if [[ "$offer_install" != "yes" ]]; then
    return 0
  fi

  if (( ! found )); then
    warn 'No stcgal installation was detected.'
    ask 'Install the standard stcgal package now? [Y/n]: ' 'Y'
    case "$ANSWER" in
      [Nn]*) warn 'Installation skipped. Other MCU 8051 IDE functions remain available.'; return 0 ;;
      *) ensure_stcgal ;;
    esac
  elif ! command -v stcgal >/dev/null 2>&1; then
    warn 'A custom launcher exists, but the standard stcgal installation is missing.'
    ask 'Install the standard stcgal package as well? [Y/n]: ' 'Y'
    case "$ANSWER" in [Nn]*) return 0;; *) ensure_stcgal;; esac
  fi
}

# The menu manager is distributed beside this installer as a separate script.
# Keeping it separate preserves its full diagnostic and custom-patching menu.
launch_stcgal_menu_manager(){
  local manager="$SCRIPT_DIR/stcgal_menu_manager.sh"
  if [[ ! -f "$manager" ]]; then
    err "STCGAL menu manager was not found: $manager"
    warn 'Keep stcgal_menu_manager.sh in the same directory as this installer.'
    return 1
  fi
  chmod u+x "$manager" 2>/dev/null || true
  export PATH="$USER_BIN:$PATH"
  bash "$manager"
}

stcgal_management_menu(){
  while :; do
    numbered_menu 'STCGAL Programmer Management' \
      1 'Check standard/custom stcgal; offer installation if missing' \
      2 'Install or repair standard stcgal (pipx + USB support)' \
      3 'Open the STCGAL customisation and diagnostic manager' \
      4 'Check both standard and custom programmer launchers' \
      0 'Return to the main menu'
    case "$MENU_CHOICE" in
      1) check_stcgal_installation || warn 'STCGAL check/installation needs attention.';;
      2) ensure_stcgal || warn 'Standard stcgal installation needs attention.';;
      3) launch_stcgal_menu_manager || warn 'Could not launch the STCGAL menu manager.';;
      4) check_stcgal_installation no || warn 'STCGAL check needs attention.';;
      0) return;;
    esac
  done
}

create_stcgal_plugin(){
  local plugin_dir="$IDE_ROOT/hwplugins"
  local plugin_file="$plugin_dir/stcgal_flash.tcl"
  local temp_file stamp backup

  mkdir -p "$plugin_dir" || { err "Could not create hardware plugin directory: $plugin_dir"; return 1; }
  temp_file="$(mktemp "$plugin_dir/.stcgal_flash.tcl.XXXXXX")" || return 1
  cat > "$temp_file" <<'STCGAL_PLUGIN'
# ==============================================================
# MCU 8051 IDE Hardware Plugin
# STC microcontroller programmer using stcgal
# ==============================================================

set AUTHOR      "MD Harrington"
set EMAIL       "eite2012.mh@gmail.com"
set P_VERSION   "1.3"
set MIN_IDE_VER "1.4"

# --------------------------------------------------------------
# Author links shown in the window (label, address).
# Only http:// and https:// addresses are opened.
# --------------------------------------------------------------
variable links {
    {"GitHub"    "https://github.com/"}
    {"Facebook"  "https://www.facebook.com/mark.harrington.14289/"}
    {"Instagram" "https://www.instagram.com/markukh2021/?hl=en"}
    {"Homepage"  "https://eliteprojects.x10host.com/"}
    {"Threads"   "https://www.threads.com/@markukh2021"}
}

# Author photo (96x96 PNG, base64). If it cannot be shown, the window
# simply appears without it.
variable photo_b64 {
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
L7jQX9refWR89poWGzdXzV33LOPGG5r84NIaex/QRtJq8Y//spijDx/kkXULKRulFdPCoD0TPqsi
u0XaussosluB9G5cJXbj+/8eMKxPABefePBj7jSQFUQxQwwN5s+PjI1FHn6om5/8YJTOhW38+q4p
TjpxCT/80XS87ZYyZfOg+e53O15x/iuefVneLf0Z9C/Y8xkyOcffpz5RVS77wV0XJu4GhRn9xD9O
htvvHFVjtipUdcWKbTo5U9Wzztmk5dI2nTN3h4pUdxvOU1dr68Vj/xdWfvP22mendnVPFJOcduon
P9GnrVamH/9Uvx68z8P6m7uresPNO/XGWyb0hl+OhPvva2lX2w16+WV3XKiqtLJm8ice5JaDXs0s
n6R0xU8fePmCedc0ynZYu3v6Paaq83q26MZ1Mzoz09BLLt6hDzxQ0w99pE+dGcgnHtlJ7WofLmb9
1hQ7+T++2fm4rOlioFBdkWmd2zOpN90yrSuXbdVly8b0J1dM6s9+NKyvesUWVc30peft0IULHtO+
vkzPfeEGf+5Z2/SKn9zb+NH37nm5qpKmIfnPTNT7T47gS0mzzKm2uPvOraesXnHNIPSrtY3sy5dM
6iOPzegPvtuvjzxc05UrN2tnx4iWyuMqVPW0k3fowFBdP/6JIe3qGMo3wdT+5wQgj0/hM25SMRMq
MqUwokcfvV7/4z9GtbNrva7fmOq1P5tQ2KJvfcOQqqZ68IGP6nW/qmc/+MGQ3vmbRwcf2/DwKXnb
T3X/w7MkAxqUNE2dqrJpw8Z9Tjv5yrthix5/Yt0fcMD2+PrXPqa33VFV6NeKqWpi6wo79aabZ/SK
nwzpT66c0OuuH9ey61ebVNW5amEAn24AW3U3NfZ0w912e75Un1rFyZSKtNS6usKIlkpT6ux2/ftP
9ut55+/Q0SGv73pLnx6wz2ZVTfWlL+tTGNG3vHk4Llky5Y886mH92Y9/fvfWrVv3yeuNg/tfGOYZ
UG2iUcmyllVVGs2J8gf+8povwF0KY/r8501kV187rqVyn7pkXKGq575gh9aD14WLNyps1B07Wnr+
S2fnR07m46lMTY2ZUTM7YE2K2ZGz46ckH/wmuwayTamQz/8ypq4iNTW7punVVKjmcyVtPvDNulo+
6I1BPfm0rfqS8wb13rVjetMtU7p0eb++4lUj2qgFde5R/ea3hvWO22e0VBrP8rFWt+s73nz9F3bu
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
}

# --------------------------------------------------------------
# Settings shown in the programming window (remembered between runs)
# --------------------------------------------------------------
variable serial_port    "/dev/ttyUSB0"
variable handshake_baud 2400
variable transfer_baud  19200
variable parity_sel     "default"
variable stopbits_sel   "default"

variable handshake_values {1200 2400 4800 9600 19200}
variable transfer_values  {1200 2400 4800 9600 19200 28800 38400 57600 115200 230400}

# Filled in each time the window opens
variable dlg            ".stcgal_flash_dlg"
variable dialog_result  ""
variable preview        ""
variable cur_hex        ""
variable cur_programmer ""
variable parity_opt     ""
variable parity_choices {}
variable stop_opt       ""
variable stop_choices   {}

# --------------------------------------------------------------
# Initialise plugin interface
# --------------------------------------------------------------
proc init {main_frame project_object current_namespace directory} {

    pack [label $main_frame.title \
        -text "STC Programmer" \
        -font {TkDefaultFont 10 bold}] \
        -anchor w -padx 6 -pady 6

    pack [label $main_frame.info \
        -text "Opens a window to choose the port,\nbaud rates, parity and stop bits." \
        -justify left] \
        -anchor w -padx 6 -pady 3

    pack [ttk::button $main_frame.flash \
        -text "Program chip..." \
        -command [namespace code flash]] \
        -fill x -padx 6 -pady 8

    pack [label $main_frame.author \
        -text "Written by MD Harrington" \
        -font {TkDefaultFont 9 bold}] \
        -anchor w -padx 6 -pady {10 2}

    ttk::frame $main_frame.links
    pack $main_frame.links -anchor w -padx 6
    make_links $main_frame.links top
}

# --------------------------------------------------------------
# Helpers: author photo and links
# --------------------------------------------------------------

# Create the photo image once. Returns 1 if it is available.
proc ensure_photo {} {
    variable photo_b64
    if {"stcgal_author_photo" in [image names]} {
        return 1
    }
    if {[catch {image create photo stcgal_author_photo -data $photo_b64}]} {
        return 0
    }
    return 1
}

# Open an address in the default browser.
proc open_url {url} {
    if {![regexp {^https?://[^[:space:]]+$} $url]} {
        return
    }

    foreach opener {xdg-open gio-open sensible-browser x-www-browser firefox chromium google-chrome} {
        set path [auto_execok $opener]
        if {$path ne ""} {
            if {![catch {exec $path $url > /dev/null 2> /dev/null < /dev/null &}]} {
                return
            }
        }
    }

    # No browser launcher found: put the address on the clipboard instead.
    catch {clipboard clear; clipboard append $url}
    tk_messageBox -icon info -title "Open link" \
        -message "No web browser launcher was found.\n\nThe address was copied to the clipboard:\n$url"
}

# Clickable links (blue, underlined, hand cursor) packed into PARENT.
proc make_links {parent side} {
    variable links

    if {"stcgal_link_font" ni [font names]} {
        font create stcgal_link_font {*}[font actual TkDefaultFont] -underline 1
    }

    set i 0
    foreach item $links {
        lassign $item text url
        set w $parent.link$i
        ttk::label $w -text $text -foreground "#0645ad" \
            -font stcgal_link_font -cursor hand2
        if {$side eq "top"} {
            pack $w -side top -anchor w -pady 1
        } else {
            pack $w -side left -padx {0 14}
        }
        bind $w <Button-1> [namespace code [list open_url $url]]
        bind $w <Enter>    [list $w configure -foreground "#c03000"]
        bind $w <Leave>    [list $w configure -foreground "#0645ad"]
        incr i
    }
}

# --------------------------------------------------------------
# Helpers: serial ports, stcgal option discovery, saved settings
# --------------------------------------------------------------

# Serial devices that are currently present.
proc list_ports {} {
    set ports {}
    foreach pattern {/dev/ttyUSB* /dev/ttyACM* /dev/ttyAMA* /dev/rfcomm*} {
        foreach p [lsort -dictionary [glob -nocomplain $pattern]] {
            lappend ports $p
        }
    }
    return $ports
}

# Text printed by "<programmer> --help" (stdout and stderr together).
proc get_help {programmer} {
    catch {exec $programmer --help 2>@1} output
    return $output
}

# Look for a long option containing KEYWORD (e.g. parity, stop) in the help
# text. Returns {option choices}; choices is the list inside {a,b,c} if the
# help shows one. Returns an empty list when the option does not exist.
proc detect_option {help keyword} {
    set pattern "(--\[a-z0-9_-\]*${keyword}\[a-z0-9_-\]*)"
    if {![regexp -nocase $pattern $help -> opt]} {
        return {}
    }
    set pos  [string first $opt $help]
    set from [expr {$pos + [string length $opt]}]
    set tail [string range $help $from [expr {$from + 60}]]
    set choices {}
    if {[regexp {^[ =]*\{([^\}]*)\}} $tail -> inner]} {
        foreach c [split $inner ,] {
            lappend choices [string trim $c]
        }
    }
    return [list $opt $choices]
}

# Turn the selection (e.g. even, 2) into the value this stcgal expects.
proc map_choice {sel choices free_form} {
    foreach c $choices {
        if {[string equal -nocase $c $sel]} {
            return $c
        }
    }
    foreach c $choices {
        if {[string equal -nocase $c [string index $sel 0]]} {
            return $c
        }
    }
    return $free_form
}

proc settings_file {} {
    if {![info exists ::env(HOME)]} {
        return ""
    }
    return [file join $::env(HOME) .config mcu8051ide stcgal_flash.conf]
}

proc load_settings {} {
    variable serial_port
    variable handshake_baud
    variable transfer_baud
    variable parity_sel
    variable stopbits_sel

    set path [settings_file]
    if {$path eq "" || ![file isfile $path]} {
        return
    }
    catch {
        set fh [open $path r]
        set data [read $fh]
        close $fh
        foreach key {serial_port handshake_baud transfer_baud parity_sel stopbits_sel} {
            if {[dict exists $data $key]} {
                set $key [dict get $data $key]
            }
        }
    }
}

proc save_settings {} {
    variable serial_port
    variable handshake_baud
    variable transfer_baud
    variable parity_sel
    variable stopbits_sel

    set path [settings_file]
    if {$path eq ""} {
        return
    }
    catch {
        file mkdir [file dirname $path]
        set fh [open $path w]
        puts $fh [dict create \
            serial_port    $serial_port \
            handshake_baud $handshake_baud \
            transfer_baud  $transfer_baud \
            parity_sel     $parity_sel \
            stopbits_sel   $stopbits_sel]
        close $fh
    }
}

# Arguments handed to stcgal for the current window settings.
proc build_args {hex_for_cmd} {
    variable serial_port
    variable handshake_baud
    variable transfer_baud
    variable parity_sel
    variable stopbits_sel
    variable parity_opt
    variable parity_choices
    variable stop_opt
    variable stop_choices

    set cmd_args [list -p $serial_port -l $handshake_baud -b $transfer_baud]

    if {$parity_opt ne "" && $parity_sel ne "default"} {
        lappend cmd_args $parity_opt \
            [map_choice $parity_sel $parity_choices \
                [string toupper [string index $parity_sel 0]]]
    }
    if {$stop_opt ne "" && $stopbits_sel ne "default"} {
        lappend cmd_args $stop_opt \
            [map_choice $stopbits_sel $stop_choices $stopbits_sel]
    }
    lappend cmd_args $hex_for_cmd
    return $cmd_args
}

# Live "Command:" line at the bottom of the window.
proc update_preview {args} {
    variable preview
    variable cur_hex
    variable cur_programmer

    set preview "Command:  [file tail $cur_programmer] [join [build_args [file tail $cur_hex]] { }]"
}

proc refresh_ports {} {
    variable dlg
    variable serial_port

    set ports [list_ports]
    catch {$dlg.f.port configure -values $ports}
    if {![file exists $serial_port] && [llength $ports] > 0} {
        set serial_port [lindex $ports 0]
    }
}

# --------------------------------------------------------------
# Window buttons
# --------------------------------------------------------------
proc on_no {} {
    variable dialog_result
    set dialog_result 0
}

proc on_yes {} {
    variable dlg
    variable dialog_result
    variable serial_port
    variable handshake_baud
    variable transfer_baud

    foreach {name label} {handshake_baud "Handshake baud rate" transfer_baud "Transfer baud rate"} {
        set value [set $name]
        if {![regexp {^[0-9]+$} $value] || [scan $value %d number] != 1 || $number <= 0} {
            tk_messageBox -parent $dlg -icon error \
                -title "Invalid value" \
                -message "$label must be a positive whole number."
            return
        }
        set $name $number
    }

    if {$serial_port eq "" || ![file exists $serial_port]} {
        tk_messageBox -parent $dlg -icon error \
            -title "Serial port not found" \
            -message "Serial port not found:\n$serial_port\n\nConnect the programmer and press Refresh."
        return
    }

    if {![file readable $serial_port] || ![file writable $serial_port]} {
        tk_messageBox -parent $dlg -icon error \
            -title "No permission" \
            -message "You do not have permission to use $serial_port.\n\nAdd your user to the 'dialout' group, then log out and in again."
        return
    }

    set dialog_result 1
}

# --------------------------------------------------------------
# The programming window. Returns 1 for Yes, 0 for No.
# --------------------------------------------------------------
proc show_dialog {proj_dir hex_file programmer} {
    variable dlg
    variable dialog_result
    variable serial_port
    variable parity_opt
    variable parity_choices
    variable stop_opt
    variable stop_choices
    variable handshake_values
    variable transfer_values
    variable cur_hex
    variable cur_programmer

    set ns [namespace current]
    set cur_hex $hex_file
    set cur_programmer $programmer

    # Which extra serial options does this stcgal understand?
    set help [get_help $programmer]
    lassign [detect_option $help parity] parity_opt parity_choices
    lassign [detect_option $help stop]   stop_opt   stop_choices

    load_settings
    set ports [list_ports]
    if {![file exists $serial_port] && [llength $ports] > 0} {
        set serial_port [lindex $ports 0]
    }

    if {[winfo exists $dlg]} {
        destroy $dlg
    }
    toplevel $dlg
    wm title $dlg "Program STC chip - stcgal"
    wm resizable $dlg 0 0
    catch {wm transient $dlg [winfo toplevel .]}
    wm protocol $dlg WM_DELETE_WINDOW [namespace code on_no]
    bind $dlg <Escape> [namespace code on_no]

    set f $dlg.f
    ttk::frame $f -padding 12
    pack $f -fill both -expand 1

    # Header: photo, name and links
    ttk::frame $f.hdr
    if {[ensure_photo]} {
        ttk::label $f.hdr.photo -image stcgal_author_photo
        pack $f.hdr.photo -side left -padx {0 14}
    }
    ttk::frame $f.hdr.txt
    pack $f.hdr.txt -side left -anchor w
    ttk::label $f.hdr.txt.name -text "MD Harrington" -font {TkDefaultFont 14 bold}
    set version ""
    catch {set version " v[set ${ns}::P_VERSION]"}
    ttk::label $f.hdr.txt.sub  -text "STC programmer plugin$version"
    pack $f.hdr.txt.name -anchor w
    pack $f.hdr.txt.sub  -anchor w -pady {0 6}
    ttk::frame $f.hdr.txt.links
    pack $f.hdr.txt.links -anchor w
    make_links $f.hdr.txt.links left
    ttk::separator $f.sep0 -orient horizontal

    # Information rows
    ttk::label $f.l_proj -text "Project:"
    ttk::label $f.v_proj -text [file tail $proj_dir]
    ttk::label $f.l_hex  -text "HEX file:"
    ttk::label $f.v_hex  -text [file tail $hex_file]
    ttk::label $f.l_prog -text "Programmer:"
    ttk::label $f.v_prog -text [file tail $programmer]
    ttk::separator $f.sep1 -orient horizontal

    # Serial port (drop-down list of detected ports; you can also type one)
    ttk::label $f.l_port -text "Serial port:"
    ttk::combobox $f.port -textvariable ${ns}::serial_port -values $ports -width 30
    ttk::button $f.refresh -text "Refresh" -command [namespace code refresh_ports]

    # Baud rates (drop-down lists; other numbers can be typed)
    ttk::label $f.l_hs -text "Baud rate (handshake, -l):"
    ttk::combobox $f.hs -textvariable ${ns}::handshake_baud -values $handshake_values -width 12
    ttk::label $f.l_tb -text "Transfer baud rate (-b):"
    ttk::combobox $f.tb -textvariable ${ns}::transfer_baud -values $transfer_values -width 12

    # Parity
    ttk::label $f.l_par -text "Parity:"
    ttk::frame $f.par
    foreach {text value} {Default default Even even Odd odd None none} {
        ttk::radiobutton $f.par.$value -text $text -value $value \
            -variable ${ns}::parity_sel
        pack $f.par.$value -side left -padx {0 12}
    }

    # Stop bits
    ttk::label $f.l_stop -text "Stop bits:"
    ttk::frame $f.stop
    foreach {text value} {Default default 1 1 2 2} {
        ttk::radiobutton $f.stop.s$value -text $text -value $value \
            -variable ${ns}::stopbits_sel
        pack $f.stop.s$value -side left -padx {0 12}
    }

    # Disable what this stcgal cannot do
    set missing {}
    if {$parity_opt eq ""} {
        lappend missing "parity"
        foreach w [winfo children $f.par] {$w state disabled}
    }
    if {$stop_opt eq ""} {
        lappend missing "stop bits"
        foreach w [winfo children $f.stop] {$w state disabled}
    }

    ttk::label $f.note -foreground "#a05000" -wraplength 460 -justify left -text \
        "[file tail $programmer] has no [join $missing { or }] option, so that setting is ignored (stcgal-custom adds it)."

    ttk::separator $f.sep2 -orient horizontal
    ttk::label $f.preview -textvariable ${ns}::preview -wraplength 460 -justify left

    ttk::label $f.ask -font {TkDefaultFont 10 bold} \
        -text "Ensure this is the correct project and target board.\nProgram the chip with these settings?"
    ttk::frame $f.btns
    ttk::button $f.btns.yes -text "Yes - Program" -command [namespace code on_yes]
    ttk::button $f.btns.no  -text "No - Cancel"   -command [namespace code on_no]
    pack $f.btns.no  -side right
    pack $f.btns.yes -side right -padx 8

    # Layout
    grid $f.hdr -columnspan 3 -sticky w
    grid $f.sep0 -columnspan 3 -sticky ew -pady 8
    grid $f.l_proj $f.v_proj -sticky w -pady 2
    grid $f.l_hex  $f.v_hex  -sticky w -pady 2
    grid $f.l_prog $f.v_prog -sticky w -pady 2
    grid $f.sep1 -columnspan 3 -sticky ew -pady 8
    grid $f.l_port $f.port $f.refresh -sticky w -pady 4
    grid $f.l_hs   $f.hs   -sticky w -pady 4
    grid $f.l_tb   $f.tb   -sticky w -pady 4
    grid $f.l_par  $f.par  -sticky w -pady 4
    grid configure $f.par  -columnspan 2
    grid $f.l_stop $f.stop -sticky w -pady 4
    grid configure $f.stop -columnspan 2
    if {[llength $missing] > 0} {
        grid $f.note -columnspan 3 -sticky w -pady 4
    }
    grid $f.sep2 -columnspan 3 -sticky ew -pady 8
    grid $f.preview -columnspan 3 -sticky w
    grid $f.ask -columnspan 3 -sticky w -pady {12 6}
    grid $f.btns -columnspan 3 -sticky e
    grid configure $f.refresh -padx {8 0}
    foreach w {l_proj l_hex l_prog l_port l_hs l_tb l_par l_stop} {
        grid configure $f.$w -padx {0 12}
    }

    # Keep the command line up to date
    foreach v {serial_port handshake_baud transfer_baud parity_sel stopbits_sel} {
        trace add variable ${ns}::$v write [namespace code update_preview]
    }
    update_preview

    # Show it modally; focus starts on "No" so Enter cannot start programming by accident.
    set dialog_result ""
    update idletasks
    catch {
        set parent [winfo toplevel .]
        set x [expr {[winfo rootx $parent] + ([winfo width $parent] - [winfo reqwidth $dlg]) / 2}]
        set y [expr {[winfo rooty $parent] + ([winfo height $parent] - [winfo reqheight $dlg]) / 3}]
        wm geometry $dlg +[expr {max($x, 0)}]+[expr {max($y, 0)}]
    }
    catch {tkwait visibility $dlg}
    catch {grab $dlg}
    focus $f.btns.no
    tkwait variable ${ns}::dialog_result

    foreach v {serial_port handshake_baud transfer_baud parity_sel stopbits_sel} {
        catch {trace remove variable ${ns}::$v write [namespace code update_preview]}
    }
    catch {grab release $dlg}
    destroy $dlg

    set answer $dialog_result
    if {$answer == 1} {
        save_settings
    }
    return $answer
}

# --------------------------------------------------------------
# Flash current active project
# --------------------------------------------------------------
proc flash {} {

    variable dlg
    variable parity_opt
    variable stop_opt

    # Already open? Just bring it to the front.
    if {[winfo exists $dlg]} {
        raise $dlg
        return
    }

    # Verify that an active project exists.
    if {![info exists ::X::project_menu_locked] ||
        $::X::project_menu_locked ||
        ![info exists ::X::actualProject] ||
        $::X::actualProject eq ""} {

        tk_messageBox -icon warning \
            -title "No project" \
            -message "Please open an MCU 8051 IDE project first."
        return
    }

    # Obtain the active project object.
    set project_object $::X::actualProject

    if {[catch {
        set main_path [$project_object cget -P_option_main_file]
        set proj_dir  [$project_object cget -projectPath]
    } project_error]} {

        tk_messageBox -icon error \
            -title "Project error" \
            -message "Unable to read the active project settings:\n$project_error"
        return
    }

    if {$proj_dir eq "" || ![file isdirectory $proj_dir]} {
        tk_messageBox -icon error \
            -title "Project error" \
            -message "Unable to determine a valid project directory:\n$proj_dir"
        return
    }

    set proj_dir [file normalize $proj_dir]

    # If no main file is configured, inspect the project file list.
    if {$main_path eq ""} {

        if {[catch {
            set project_files [$project_object get_project_files_list]
        } project_error]} {

            tk_messageBox -icon error \
                -title "Project error" \
                -message "Unable to retrieve the project file list:\n$project_error"
            return
        }

        set source_candidates {}

        # First two entries are metadata; file records start at index 2.
        foreach file_record [lrange $project_files 2 end] {

            set file_name [lindex $file_record 0]
            set file_path [lindex $file_record 8]

            if {$file_name eq ""} {
                continue
            }

            set extension [string tolower [file extension $file_name]]

            if {$extension ni {.c .asm .a51}} {
                continue
            }

            if {$file_path ne ""} {
                set source_path [file join $file_path $file_name]
            } else {
                set source_path $file_name
            }

            if {[file pathtype $source_path] ne "absolute"} {
                set source_path [file join $proj_dir $source_path]
            }

            set source_path [file normalize $source_path]

            if {$source_path ni $source_candidates} {
                lappend source_candidates $source_path
            }
        }

        if {[llength $source_candidates] == 1} {
            set main_path [lindex $source_candidates 0]

        } elseif {[llength $source_candidates] == 0} {

            tk_messageBox -icon error \
                -title "Project source not found" \
                -message "No C or assembly source file could be identified in the active project."
            return

        } else {

            tk_messageBox -icon error \
                -title "Multiple source files" \
                -message "The project has no configured main file and contains multiple source files.\n\nPlease configure the main file in the project settings."
            return
        }
    }

    # Resolve the configured or discovered source-file path.
    if {[file pathtype $main_path] eq "absolute"} {
        set source_path $main_path
    } else {
        set source_path [file join $proj_dir $main_path]
    }

    set source_path [file normalize $source_path]

    if {![file isfile $source_path]} {
        tk_messageBox -icon error \
            -title "Source file not found" \
            -message "The project's main source file could not be found:\n$source_path"
        return
    }

    # Derive the HEX filename from the source filename.
    set hex_file "[file rootname $source_path].hex"

    if {![file isfile $hex_file]} {
        tk_messageBox -icon error \
            -title "HEX file not found" \
            -message "HEX file not found:\n$hex_file\n\nCompile your project first (F11)."
        return
    }

    # Locate xterm.
    set xterm [auto_execok xterm]

    if {$xterm eq ""} {
        tk_messageBox -icon error \
            -title "Missing xterm" \
            -message "xterm is not installed."
        return
    }

    # Locate the custom STCGAL launcher first.
    set programmer ""

    if {[info exists ::env(HOME)]} {
        set candidate [file join $::env(HOME) .local bin stcgal-custom]

        if {[file executable $candidate]} {
            set programmer $candidate
        }
    }

    if {$programmer eq ""} {
        set programmer [auto_execok stcgal-custom]
    }

    # Fall back to the standard STCGAL installation.
    if {$programmer eq "" && [info exists ::env(HOME)]} {
        set candidate [file join $::env(HOME) .local bin stcgal]

        if {[file executable $candidate]} {
            set programmer $candidate
        }
    }

    if {$programmer eq ""} {
        set programmer [auto_execok stcgal]
    }

    if {$programmer eq ""} {
        tk_messageBox -icon error \
            -title "Missing stcgal" \
            -message "Cannot find stcgal.\n\nPlease install it using pipx."
        return
    }

    # Ask for the serial settings and confirmation (Yes / No).
    if {![show_dialog $proj_dir $hex_file $programmer]} {
        return
    }

    # Start stcgal in its own terminal.
    set cmd_args [build_args $hex_file]

    if {[catch {
        exec $xterm -hold -e $programmer {*}$cmd_args &
    } err]} {

        tk_messageBox -icon error \
            -title "Flash error" \
            -message "Could not start stcgal:\n$err"
    }
}

# --------------------------------------------------------------
# Required plugin manager procedures
# --------------------------------------------------------------
proc dispose {} {
}

proc restore_session {session_data} {
}

proc save_session {} {
    return ""
}

proc is_busy {} {
    return 0
}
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

create_serial_plugin(){
  local plugin_dir="$IDE_ROOT/hwplugins"
  local plugin_file="$plugin_dir/serial_terminal.tcl"
  local temp_file stamp backup

  mkdir -p "$plugin_dir" || { err "Could not create hardware plugin directory: $plugin_dir"; return 1; }
  temp_file="$(mktemp "$plugin_dir/.serial_terminal.tcl.XXXXXX")" || return 1
  cat > "$temp_file" <<'SERIAL_PLUGIN'
# ==============================================================
# MCU 8051 IDE Hardware Plugin
# Serial terminal: read from and write to a serial port
# ==============================================================

set AUTHOR      "MD Harrington"
set EMAIL       "eite2012.mh@gmail.com"
set P_VERSION   "1.0"
set MIN_IDE_VER "1.4"

# Port settings (written to the port when you press Open)
variable port       "/dev/ttyUSB0"
variable baud       9600
variable databits   8
variable parity     "none"
variable stopbits   1
variable dtr        0
variable rts        0

# Display and sending options
variable view       "ascii"
variable sendmode   "ascii"
variable ending     "none"
variable send_text  ""

# Live state
variable chan       ""
variable win        ".serial_term_win"
variable status     "Closed"
variable portinfo   "-"
variable lines_info "-"
variable poll_id    ""

variable baud_values {300 1200 2400 4800 9600 19200 38400 57600 115200 230400}

# --------------------------------------------------------------
# Side panel
# --------------------------------------------------------------
proc init {main_frame project_object current_namespace directory} {

    pack [label $main_frame.title \
        -text "Serial Terminal" \
        -font {TkDefaultFont 10 bold}] \
        -anchor w -padx 6 -pady 6

    pack [label $main_frame.info \
        -text "Read from and write to a\nserial port." \
        -justify left] \
        -anchor w -padx 6 -pady 3

    pack [ttk::button $main_frame.open \
        -text "Open terminal..." \
        -command [namespace code open_window]] \
        -fill x -padx 6 -pady 8

    pack [label $main_frame.author \
        -text "Written by MD Harrington" \
        -font {TkDefaultFont 9 bold}] \
        -anchor w -padx 6 -pady {10 2}
}

# --------------------------------------------------------------
# Helpers
# --------------------------------------------------------------
proc list_ports {} {
    set ports {}
    foreach pattern {/dev/ttyUSB* /dev/ttyACM* /dev/ttyAMA* /dev/rfcomm*} {
        foreach p [lsort -dictionary [glob -nocomplain $pattern]] {
            lappend ports $p
        }
    }
    return $ports
}

proc refresh_ports {} {
    variable win
    variable port
    set ports [list_ports]
    catch {$win.f.port configure -values $ports}
    if {![file exists $port] && [llength $ports] > 0} {
        set port [lindex $ports 0]
    }
}

# Append text to the log. TAG is "" for received data or "tx" for sent data.
proc log_add {text {tag ""}} {
    variable win
    set t $win.f.log.t
    if {![winfo exists $t]} {
        return
    }
    $t configure -state normal
    $t insert end $text $tag
    # keep the log from growing without limit
    if {[$t count -lines 1.0 end] > 5000} {
        $t delete 1.0 "end - 4000 lines"
    }
    $t see end
    $t configure -state disabled
}

proc clear_log {} {
    variable win
    set t $win.f.log.t
    $t configure -state normal
    $t delete 1.0 end
    $t configure -state disabled
}

proc save_log {} {
    variable win
    set file [tk_getSaveFile -parent $win -title "Save log" \
        -defaultextension .txt -initialfile serial_log.txt]
    if {$file eq ""} {
        return
    }
    if {[catch {
        set fh [open $file w]
        puts -nonewline $fh [$win.f.log.t get 1.0 "end - 1 chars"]
        close $fh
    } err]} {
        tk_messageBox -parent $win -icon error -title "Save failed" -message $err
    }
}

# --------------------------------------------------------------
# Open / close the port
# --------------------------------------------------------------
proc set_config_state {state} {
    variable win
    foreach w {port baud par_none par_even par_odd stop1 stop2 refresh} {
        catch {$win.f.$w configure -state $state}
    }
    # the data-bits box is a fixed list: "normal" for it means "readonly"
    if {$state eq "normal"} {set state readonly}
    catch {$win.f.data configure -state $state}
}

proc open_port {} {
    variable chan
    variable port
    variable baud
    variable databits
    variable parity
    variable stopbits
    variable status
    variable win

    if {![regexp {^[0-9]+$} $baud] || $baud <= 0} {
        tk_messageBox -parent $win -icon error -title "Invalid baud rate" \
            -message "The baud rate must be a positive whole number."
        return
    }
    if {![file exists $port]} {
        tk_messageBox -parent $win -icon error -title "Port not found" \
            -message "Serial port not found:\n$port\n\nConnect the device and press Refresh."
        return
    }

    if {[catch {
        set ch [open $port {RDWR NOCTTY NONBLOCK}]
    } err]} {
        tk_messageBox -parent $win -icon error -title "Cannot open port" \
            -message "$err\n\nIf this says permission denied, add your user to the 'dialout' group and log in again."
        return
    }

    set mode "$baud,[string index $parity 0],$databits,$stopbits"
    if {[catch {
        fconfigure $ch -mode $mode -blocking 0 -buffering none -translation binary
    } err]} {
        catch {close $ch}
        tk_messageBox -parent $win -icon error -title "Cannot configure port" \
            -message "Could not apply $mode:\n$err"
        return
    }

    set chan $ch
    fileevent $chan readable [namespace code on_readable]
    set_config_state disabled
    $win.f.toggle configure -text "Close"
    apply_lines
    read_port_info
    set status "Open: $port"
    poll_status
}

proc close_port {} {
    variable chan
    variable poll_id
    variable status
    variable win
    variable portinfo
    variable lines_info

    if {$poll_id ne ""} {
        catch {after cancel $poll_id}
        set poll_id ""
    }
    if {$chan ne ""} {
        catch {fileevent $chan readable {}}
        catch {close $chan}
        set chan ""
    }
    set status "Closed"
    set portinfo "-"
    set lines_info "-"
    if {[winfo exists $win.f.toggle]} {
        set_config_state normal
        $win.f.toggle configure -text "Open"
    }
}

proc toggle_port {} {
    variable chan
    if {$chan eq ""} {
        open_port
    } else {
        close_port
    }
}

# --------------------------------------------------------------
# Reading and writing port information
# --------------------------------------------------------------

# WRITE: set the DTR and RTS control lines.
proc apply_lines {} {
    variable chan
    variable dtr
    variable rts
    if {$chan eq ""} {
        return
    }
    catch {fconfigure $chan -ttycontrol [list DTR $dtr RTS $rts]}
}

# READ: ask the port which settings it is really using.
proc read_port_info {} {
    variable chan
    variable portinfo
    if {$chan eq ""} {
        return
    }
    if {[catch {fconfigure $chan -mode} m]} {
        set portinfo "unavailable"
    } else {
        set portinfo $m
    }
}

# READ: the input control lines (CTS, DSR, RING, DCD), once a second.
proc poll_status {} {
    variable chan
    variable lines_info
    variable poll_id

    if {$chan eq ""} {
        return
    }
    if {[catch {fconfigure $chan -ttystatus} st]} {
        set lines_info "unavailable"
    } else {
        set parts {}
        foreach {name value} $st {
            lappend parts "$name=[expr {$value ? {on} : {off}}]"
        }
        set lines_info [join $parts "  "]
    }
    set poll_id [after 1000 [namespace code poll_status]]
}

# --------------------------------------------------------------
# Receiving
# --------------------------------------------------------------
proc on_readable {} {
    variable chan
    variable view
    variable status

    if {$chan eq ""} {
        return
    }
    if {[catch {read $chan} data]} {
        log_add "\n\[Read error: $data\]\n" tx
        close_port
        return
    }
    if {$data ne ""} {
        if {$view eq "hex"} {
            binary scan $data H* hex
            regsub -all {..} [string toupper $hex] {& } text
        } else {
            set text [string map [list "\r" ""] $data]
            regsub -all {[^\n\t\x20-\x7e]} $text . text
        }
        log_add $text
    }
    if {[eof $chan]} {
        log_add "\n\[Port disconnected\]\n" tx
        close_port
    }
}

# --------------------------------------------------------------
# Sending
# --------------------------------------------------------------
proc send_data {} {
    variable chan
    variable send_text
    variable sendmode
    variable ending
    variable win

    if {$chan eq ""} {
        tk_messageBox -parent $win -icon warning -title "Port closed" \
            -message "Open the port first."
        return
    }
    if {$send_text eq ""} {
        return
    }

    if {$sendmode eq "hex"} {
        set clean [string map {" " ""} $send_text]
        if {![regexp {^[0-9A-Fa-f]+$} $clean] || [string length $clean] % 2 != 0} {
            tk_messageBox -parent $win -icon error -title "Invalid hex" \
                -message "Enter pairs of hex digits, for example: 48 65 6C 6C 6F"
            return
        }
        set bytes [binary format H* $clean]
        set shown [string toupper $send_text]
    } else {
        set eol [dict get {none "" cr "\r" lf "\n" crlf "\r\n"} $ending]
        set bytes [encoding convertto utf-8 "$send_text$eol"]
        set shown $send_text
    }

    if {[catch {puts -nonewline $chan $bytes; flush $chan} err]} {
        tk_messageBox -parent $win -icon error -title "Send failed" -message $err
        return
    }
    log_add "\n\[TX\] $shown\n" tx
    set send_text ""
}

# --------------------------------------------------------------
# The terminal window
# --------------------------------------------------------------
proc close_window {} {
    variable win
    close_port
    destroy $win
}

proc open_window {} {
    variable win
    variable baud_values

    if {[winfo exists $win]} {
        raise $win
        return
    }

    set ns [namespace current]
    toplevel $win
    wm title $win "Serial Terminal"
    wm minsize $win 640 480
    wm protocol $win WM_DELETE_WINDOW [namespace code close_window]

    set f $win.f
    ttk::frame $f -padding 10
    pack $f -fill both -expand 1

    # Port settings
    ttk::label $f.l_port -text "Port:"
    ttk::combobox $f.port -textvariable ${ns}::port -values [list_ports] -width 20
    ttk::button $f.refresh -text "Refresh" -command [namespace code refresh_ports]
    ttk::label $f.l_baud -text "Baud:"
    ttk::combobox $f.baud -textvariable ${ns}::baud -values $baud_values -width 9
    ttk::label $f.l_data -text "Data bits:"
    ttk::combobox $f.data -textvariable ${ns}::databits -values {5 6 7 8} -width 3 -state readonly

    ttk::label $f.l_par -text "Parity:"
    ttk::radiobutton $f.par_none -text "None" -value none -variable ${ns}::parity
    ttk::radiobutton $f.par_even -text "Even" -value even -variable ${ns}::parity
    ttk::radiobutton $f.par_odd  -text "Odd"  -value odd  -variable ${ns}::parity
    ttk::label $f.l_stop -text "Stop bits:"
    ttk::radiobutton $f.stop1 -text "1" -value 1 -variable ${ns}::stopbits
    ttk::radiobutton $f.stop2 -text "2" -value 2 -variable ${ns}::stopbits

    ttk::button $f.toggle -text "Open" -command [namespace code toggle_port]

    grid $f.l_port $f.port $f.refresh $f.l_baud $f.baud $f.l_data $f.data -sticky w -padx 3 -pady 3
    grid $f.l_par $f.par_none $f.par_even $f.par_odd $f.l_stop $f.stop1 $f.stop2 -sticky w -padx 3 -pady 3
    grid $f.toggle -row 0 -column 7 -rowspan 2 -sticky nsew -padx {10 0}

    # Port information (read back) and control lines
    ttk::labelframe $f.info -text "Port information" -padding 6
    ttk::checkbutton $f.info.dtr -text "DTR" -variable ${ns}::dtr -command [namespace code apply_lines]
    ttk::checkbutton $f.info.rts -text "RTS" -variable ${ns}::rts -command [namespace code apply_lines]
    ttk::label $f.info.st   -textvariable ${ns}::status
    ttk::label $f.info.mode -textvariable ${ns}::portinfo
    ttk::label $f.info.lines -textvariable ${ns}::lines_info
    ttk::label $f.info.l1 -text "Status:"
    ttk::label $f.info.l2 -text "Port reports (baud,parity,data,stop):"
    ttk::label $f.info.l3 -text "Input lines:"
    grid $f.info.l1 $f.info.st $f.info.dtr $f.info.rts -sticky w -padx 4 -pady 1
    grid $f.info.l2 $f.info.mode -sticky w -padx 4 -pady 1
    grid $f.info.l3 $f.info.lines -sticky w -padx 4 -pady 1
    grid $f.info -columnspan 8 -sticky ew -pady 6

    # Log
    ttk::frame $f.log
    text $f.log.t -height 16 -width 80 -wrap char -state disabled -font TkFixedFont \
        -yscrollcommand [list $f.log.sb set]
    ttk::scrollbar $f.log.sb -command [list $f.log.t yview]
    $f.log.t tag configure tx -foreground "#1a5fb4"
    pack $f.log.sb -side right -fill y
    pack $f.log.t -side left -fill both -expand 1
    grid $f.log -columnspan 8 -sticky nsew
    grid rowconfigure $f 3 -weight 1
    grid columnconfigure $f 6 -weight 1

    # View, clear, save
    ttk::frame $f.opts
    ttk::label $f.opts.l -text "Show received as:"
    ttk::radiobutton $f.opts.a -text "Text" -value ascii -variable ${ns}::view
    ttk::radiobutton $f.opts.h -text "Hex"  -value hex   -variable ${ns}::view
    ttk::button $f.opts.clear -text "Clear" -command [namespace code clear_log]
    ttk::button $f.opts.save -text "Save log..." -command [namespace code save_log]
    pack $f.opts.l $f.opts.a $f.opts.h -side left -padx 4
    pack $f.opts.save $f.opts.clear -side right -padx 3
    grid $f.opts -columnspan 8 -sticky ew -pady 6

    # Send row
    ttk::frame $f.send
    ttk::entry $f.send.e -textvariable ${ns}::send_text
    ttk::combobox $f.send.mode -textvariable ${ns}::sendmode -values {ascii hex} -width 6 -state readonly
    ttk::combobox $f.send.end -textvariable ${ns}::ending -values {none cr lf crlf} -width 6 -state readonly
    ttk::button $f.send.go -text "Send" -command [namespace code send_data]
    ttk::label $f.send.l1 -text "Send:"
    ttk::label $f.send.l2 -text "as"
    ttk::label $f.send.l3 -text "line end"
    pack $f.send.l1 -side left -padx {0 4}
    pack $f.send.e -side left -fill x -expand 1
    pack $f.send.l2 $f.send.mode $f.send.l3 $f.send.end $f.send.go -side left -padx 4
    grid $f.send -columnspan 8 -sticky ew
    bind $f.send.e <Return> [namespace code send_data]

    ttk::label $f.credit -text "Written by MD Harrington" -foreground "#56607a"
    grid $f.credit -columnspan 8 -sticky e -pady {8 0}
}

# --------------------------------------------------------------
# Required plugin manager procedures
# --------------------------------------------------------------
proc dispose {} {
    variable win
    close_port
    catch {destroy $win}
}

proc restore_session {session_data} {
}

proc save_session {} {
    return ""
}

proc is_busy {} {
    return 0
}
SERIAL_PLUGIN

  chmod 0644 "$temp_file"
  if [[ -f "$plugin_file" ]] && cmp -s "$temp_file" "$plugin_file"; then
    rm -f "$temp_file"
    ok "Serial terminal plugin is already current: $plugin_file"
    return 0
  fi
  if [[ -e "$plugin_file" || -L "$plugin_file" ]]; then
    stamp="$(date +%Y%m%d-%H%M%S)"
    backup="$plugin_file.backup.$stamp"
    if ! mv -- "$plugin_file" "$backup"; then
      rm -f "$temp_file"
      err "Could not preserve the existing serial terminal plugin: $plugin_file"
      return 1
    fi
    warn "Previous serial terminal plugin preserved as: $backup"
  fi
  if ! mv -- "$temp_file" "$plugin_file"; then
    rm -f "$temp_file"
    err "Could not install the serial terminal plugin: $plugin_file"
    return 1
  fi
  ok "Created serial terminal plugin: $plugin_file"
}

# The IDE only searches /usr/share and /usr/local/share for hardware plugins.
# Add the relative entry ../hwplugins so that $IDE_ROOT/hwplugins is searched too.
repair_hwplugin_path(){
  local mgr="$IDE_ROOT/lib/rightpanel/hwmanager.tcl" stamp backup
  if [[ ! -f "$mgr" ]]; then err "IDE plugin manager not found: $mgr"; return 1; fi
  if grep -Eq '^[[:space:]]*\.\./hwplugins[[:space:]]*$' "$mgr"; then
    ok "The IDE already searches $IDE_ROOT/hwplugins for hardware plugins."
    return 0
  fi
  if ! grep -Eq '^[[:space:]]*/usr/local/share/mcu8051ide/hwplugins[[:space:]]*$' "$mgr"; then
    err "Unexpected layout in $mgr; it was not changed."
    return 1
  fi
  stamp="$(date +%Y%m%d-%H%M%S)"
  backup="$mgr.bak.$stamp"
  cp -a -- "$mgr" "$backup" || { err "Could not back up $mgr"; return 1; }
  sed -i '/^[[:space:]]*\/usr\/local\/share\/mcu8051ide\/hwplugins[[:space:]]*$/a\\t\t../hwplugins' "$mgr"
  if grep -Eq '^[[:space:]]*\.\./hwplugins[[:space:]]*$' "$mgr"; then
    ok "Added ../hwplugins to the IDE plugin search list (backup: $backup)"
  else
    cp -a -- "$backup" "$mgr"
    err "Could not update $mgr; the original was restored."
    return 1
  fi
}

# Install both hardware plugins and make sure the IDE can find them.
setup_hardware_plugins(){
  local rc=0
  head1 'Setting up the hardware plugins (stcgal flash + serial terminal)'
  repair_hwplugin_path || rc=1
  create_serial_plugin || rc=1
  setup_stcgal_plugin || rc=1
  return "$rc"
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
  # The hardware plugins are optional features: keep the IDE setup usable
  # even if pipx/stcgal cannot be installed on this machine.
  setup_hardware_plugins || warn 'The IDE is installed, but hardware plugin setup needs attention.'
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
      10 'Return to main menu' \
      11 'Install/refresh hardware plugins (stcgal flash + serial terminal)'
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
      11) setup_hardware_plugins || warn 'Hardware plugin setup needs attention.';;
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
    numbered_menu 'MCU 8051 Install Menu' \
      1 'Download/install MCU 8051 IDE from SourceForge (complete setup)' \
      2 'Tcl/Tk package and Signal maintenance' \
      3 'Check/install SDCC and configure PATH' \
      4 'Check IDE soft link' \
      5 'Launch MCU 8051 IDE' \
      6 'Convert a package (.deb <-> .rpm)' \
      7 'STCGAL programmer installation and management' \
      0 'Exit'
    case "$MENU_CHOICE" in
      1) full_install_ide;;
      2) tcl_menu;;
      3) check_sdcc;;
      4) check_ide_link;;
      5) launch_ide;;
      6) convert_package;;
      7) stcgal_management_menu;;
      0) info 'Goodbye.'; exit 0;;
    esac
  done
}

# Allow controlled function-level tests by sourcing this file without
# starting the interactive menu.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
