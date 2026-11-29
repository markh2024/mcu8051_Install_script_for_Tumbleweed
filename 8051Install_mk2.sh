#!/usr/bin/env bash
#
# Conversion package for RPM to DEB / DEB to RPM  &  MCU 8051 IDE dependency helper
# Target: openSUSE Tumbleweed (zypper)
#
# Options (environment variables):
#   TYPE_DELAY=0      turn the typewriter effect off (default 0.008 seconds/char)
#   NO_COLOR=1        turn colours off
#
set -euo pipefail

# ----------------------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------------------
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="8051_IDE"
SIGNAL_REPO="https://github.com/wjoye/tclsignal.git"   # upstream of Debian/openSUSE tcl-signal

# The exact list MCU 8051 IDE loads (lib/main.tcl -> LIBRARIES_TO_LOAD)
#   name  minimum-version
TCL_LIBS=("BWidget 1.8" "Itcl 3.4-" "md5 2.0" "Tk 8.5" "img::png 1.3-" "tdom 0.8" "Signal 1.4" "Tcl 8.2")

# ----------------------------------------------------------------------------
# Colours and typewriter effect (disabled automatically when not on a terminal)
# ----------------------------------------------------------------------------
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    C_RESET=$'\e[0m';  C_BOLD=$'\e[1m'
    C_RED=$'\e[91m';   C_GREEN=$'\e[92m';  C_YELLOW=$'\e[93m'
    C_BLUE=$'\e[94m';  C_MAGENTA=$'\e[95m'; C_CYAN=$'\e[96m'
    C_GREY=$'\e[90m'
    TYPE_DELAY="${TYPE_DELAY:-0.008}"
else
    C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''
    C_BLUE=''; C_MAGENTA=''; C_CYAN=''; C_GREY=''
    TYPE_DELAY=0
fi

# tw [-n] COLOUR TEXT   - print TEXT one character at a time (typewriter style)
tw() {
    local newline=1
    if [[ "${1:-}" == "-n" ]]; then newline=0; shift; fi
    local colour="$1" text="$2" i
    printf '%s' "$colour"
    if [[ "$TYPE_DELAY" == "0" ]]; then
        printf '%s' "$text"
    else
        for ((i = 0; i < ${#text}; i++)); do
            printf '%s' "${text:i:1}"
            sleep "$TYPE_DELAY"
        done
    fi
    printf '%s' "$C_RESET"
    if (( newline )); then printf '\n'; fi
    return 0
}

info() { tw "$C_CYAN"   "$*"; }
ok()   { tw "$C_GREEN"  "$*"; }
warn() { tw "$C_YELLOW" "$*"; }
err()  { tw "$C_RED"    "$*"; }
head1() { tw "$C_BOLD$C_MAGENTA" "$*"; }

# try CMD...  - run a command, report failure instead of aborting the script
try() {
    if "$@"; then return 0; fi
    warn "Command failed: $*"
    return 1
}

# menu TITLE LAST_IS_RED(1|0) ITEM...   -> sets MENU_CHOICE (1-based)
menu() {
    local title="$1" lastred="$2"; shift 2
    local -a items=("$@")
    local -a palette=("$C_GREEN" "$C_YELLOW" "$C_BLUE" "$C_MAGENTA")
    local n=${#items[@]} i colour input

    printf '\n'
    head1 "$title"
    for ((i = 0; i < n; i++)); do
        colour="${palette[i % ${#palette[@]}]}"
        if (( lastred && i == n - 1 )); then colour="$C_RED"; fi
        printf '  %s%2d)%s ' "$C_BOLD$C_CYAN" "$((i + 1))" "$C_RESET"
        tw "$colour" "${items[i]}"
    done
    while true; do
        printf '%sEnter choice (1-%d): %s' "$C_BOLD$C_CYAN" "$n" "$C_RESET"
        read -r input || { printf '\n'; exit 0; }
        if [[ "$input" =~ ^[0-9]+$ ]] && (( 10#$input >= 1 && 10#$input <= n )); then
            MENU_CHOICE=$((10#$input))
            return 0
        fi
        err "Invalid option. Please choose 1-$n."
    done
}

# ask PROMPT DEFAULT -> sets ANSWER
ask() {
    local prompt="$1" default="${2:-}"
    printf '%s%s%s' "$C_BOLD$C_CYAN" "$prompt" "$C_RESET"
    read -r ANSWER || { printf '\n'; exit 0; }
    ANSWER="${ANSWER:-$default}"
}

banner() {
    [[ -t 1 ]] && clear
    tw "$C_BOLD$C_CYAN"    "------------------------------------------------"
    tw "$C_BOLD$C_YELLOW"  "- Conversion package for RPM to DEB, DEB to RPM -"
    tw "$C_BOLD$C_GREEN"   "-       & MCU 8051 IDE Dependency Helper        -"
    tw "$C_BOLD$C_CYAN"    "------------------------------------------------"
    printf '\n'
    tw "$C_MAGENTA" "Hello ${USER:-$(id -un)},"
    printf '\n'
}

# ----------------------------------------------------------------------------
# Tcl / Tk helpers
# ----------------------------------------------------------------------------
ensure_tclsh() {
    if ! command -v tclsh >/dev/null 2>&1; then
        warn "tclsh is missing. Installing base tcl and tk packages..."
        try sudo zypper --non-interactive install tcl tk || true
    fi
    if ! command -v tclsh >/dev/null 2>&1; then
        err "tclsh is still not available - cannot check libraries."
        return 1
    fi
}

# Directory in tclsh's auto_path where we install packages (/usr/lib64 on Tumbleweed)
detect_tcl_libdir() {
    local d
    d="$(tclsh <<'TCL'
foreach want {/usr/lib64 /usr/lib} {
    if {[lsearch -exact $auto_path $want] >= 0} { puts $want; break }
}
TCL
)"
    printf '%s\n' "${d:-/usr/lib64}"
}

# Map a Tcl package name to the openSUSE package that provides it
zypper_pkg_for() {
    case "$1" in
        Tcl)       echo "tcl" ;;
        Tk)        echo "tk" ;;
        BWidget)   echo "bwidget" ;;
        Itcl)      echo "itcl" ;;
        md5)       echo "tcllib" ;;
        img::png)  echo "tkimg" ;;
        tdom)      echo "tdom" ;;
        *)         echo "" ;;
    esac
}

MISSING_PKGS=()

# Test all libraries MCU 8051 IDE needs. Fills MISSING_PKGS.
check_tcl_packages() {
    MISSING_PKGS=()
    local libs_tcl="" entry name ver status detail line colour

    for entry in "${TCL_LIBS[@]}"; do libs_tcl+="{$entry} "; done

    printf '\n'
    tw "$C_BOLD$C_CYAN" "------------------------------------------------"
    tw "$C_BOLD$C_CYAN" "- Checking MCU 8051 IDE Tcl/Tk Libraries         -"
    tw "$C_BOLD$C_CYAN" "------------------------------------------------"

    while IFS='|' read -r name ver status detail; do
        if [[ "$status" == "OK" ]]; then
            printf -v line '%-10s (need >= %-3s) : OK      (v%s)' "$name" "$ver" "$detail"
            colour="$C_GREEN"
        else
            printf -v line '%-10s (need >= %-3s) : MISSING (%s)' "$name" "$ver" "$detail"
            colour="$C_RED"
            MISSING_PKGS+=("$name")
        fi
        tw "$colour" "$line"
    done < <(TCL_LIST="$libs_tcl" tclsh <<'TCL'
foreach lib $env(TCL_LIST) {
    lassign $lib name ver
    set ok 0
    if {[catch {package require $name $ver} res]} {
        # Same Itcl workaround the IDE itself uses on Tcl >= 8.6
        if {$name eq "Itcl" && [package vcompare $::tcl_version 8.6] >= 0 \
                && ![catch {package require Itcl} res2]} {
            set res $res2; set ok 1
        }
        # Tk-based packages (Tk, BWidget, img::png) cannot load without a display,
        # but they ARE installed if their package index was found.
        if {[string match -nocase *display* $res] && [llength [package versions $name]]} {
            set res "[lindex [package versions $name] 0], installed - needs DISPLAY to load"
            set ok 1
        }
    } else {
        set ok 1
    }
    set res [string map [list \n { } | /] $res]
    if {$ok} { puts "$name|$ver|OK|$res" } else { puts "$name|$ver|MISSING|$res" }
}
TCL
)

    printf '\n'
    if (( ${#MISSING_PKGS[@]} == 0 )); then
        ok "All ${#TCL_LIBS[@]} required libraries are present."
    else
        warn "Missing: ${MISSING_PKGS[*]}"
    fi
}

install_missing_std() {
    local pkg zp done_any=0
    for pkg in "${MISSING_PKGS[@]}"; do
        zp="$(zypper_pkg_for "$pkg")"
        if [[ -z "$zp" ]]; then continue; fi    # Signal is handled by option 2
        done_any=1
        info "Installing $zp (provides $pkg)..."
        try sudo zypper --non-interactive install "$zp" || true
    done
    if (( ! done_any )); then
        info "Nothing to install from the standard repositories."
    fi
}

build_signal() {
    head1 "Building Signal (tclsignal) from $SIGNAL_REPO"

    try sudo zypper --non-interactive install gcc make autoconf automake tcl-devel git \
        || { err "Could not install the build tools."; return 0; }

    local libdir tclcfg tmp
    libdir="$(detect_tcl_libdir)"
    info "Installing into: $libdir"

    tmp="$(mktemp -d /tmp/tclsignal.XXXXXX)"

    if ! try git clone --depth 1 "$SIGNAL_REPO" "$tmp/tclsignal"; then
        err "git clone failed - check your network connection."
        rm -rf -- "$tmp"
        return 0
    fi

    # Point configure at tclConfig.sh if we can find it
    local -a cfg_args=("--prefix=/usr" "--libdir=$libdir")
    for tclcfg in /usr/lib64/tclConfig.sh /usr/lib64/tcl8.6/tclConfig.sh \
                  /usr/lib/tclConfig.sh /usr/lib/tcl8.6/tclConfig.sh; do
        if [[ -f "$tclcfg" ]]; then cfg_args+=("--with-tcl=$(dirname "$tclcfg")"); break; fi
    done

    info "Configuring, compiling and installing (output kept in a temporary log)..."
    if ( cd "$tmp/tclsignal" && ./configure "${cfg_args[@]}" && make && sudo make install ) \
            >"$tmp/build.log" 2>&1; then
        ok "tclsignal built and installed."
    else
        err "Build or install of tclsignal failed. Last lines of the log:"
        tail -n 25 "$tmp/build.log" || true
        rm -rf -- "$tmp"
        return 0
    fi
    rm -rf -- "$tmp"

    # tclsignal registers itself as "tclsignal"; MCU 8051 IDE asks for "Signal 1.4".
    info "Adding 'Signal' alias so MCU 8051 IDE can find it..."
    sudo mkdir -p "$libdir/Signal1.4"
    printf '%s\n' \
        '# Alias: MCU 8051 IDE does "package require Signal"; the real package is "tclsignal"' \
        'package ifneeded Signal 1.4 {package require tclsignal; package provide Signal 1.4}' \
        | sudo tee "$libdir/Signal1.4/pkgIndex.tcl" >/dev/null

    info "Verifying Signal package..."
    if tclsh <<< 'puts "Signal loaded: v[package require Signal 1.4]"'; then
        ok "Signal is working."
    else
        err "Signal still not found by tclsh."
        warn "tclsh looks in: $(tclsh <<< 'puts $auto_path')"
        warn "Either copy $libdir/tclsignal*/ and $libdir/Signal1.4/ into one of those folders,"
        warn "or run the IDE with TCLLIBPATH=\"$libdir\"."
    fi
}

# ----------------------------------------------------------------------------
# MCU 8051 IDE source-tree fixes and Signal compatibility patch
# ----------------------------------------------------------------------------
repair_mcu8051ide() {
    local ide_dir patch_file stamp main_file cli_file

    patch_file="$SCRIPT_DIR/mcu8051ide-signal.patch"
    printf '\n'
    ask "MCU 8051 IDE source directory [default: $HOME/mcu8051ide-1.4.9]: " \
        "$HOME/mcu8051ide-1.4.9"
    ide_dir="${ANSWER/#\~/$HOME}"
    ide_dir="$(realpath -m "$ide_dir")"

    if [[ ! -d "$ide_dir" ]]; then
        err "Directory not found: $ide_dir"
        return 1
    fi

    main_file="$ide_dir/lib/main.tcl"
    cli_file="$ide_dir/lib/cli.tcl"

    if [[ ! -f "$main_file" || ! -f "$cli_file" ]]; then
        err "This does not look like an MCU 8051 IDE source tree."
        err "Expected both lib/main.tcl and lib/cli.tcl."
        return 1
    fi

    if [[ ! -f "$patch_file" ]]; then
        err "Required patch file not found: $patch_file"
        warn "Keep mcu8051ide-signal.patch in the same directory as this script."
        return 1
    fi

    if ! command -v patch >/dev/null 2>&1; then
        err "'patch' is not installed. Install it with: sudo zypper install patch"
        return 1
    fi

    stamp="$(date +%Y%m%d-%H%M%S)"
    info "MCU 8051 IDE source tree: $ide_dir"
    info "Creating timestamped backups before making changes..."

    cp -a -- "$main_file" "$main_file.bak.$stamp"
    cp -a -- "$cli_file" "$cli_file.bak.$stamp"
    ok "Backups created with suffix .bak.$stamp"

    # Apply the two package-version compatibility adjustments only when needed.
    if grep -Fq 'package require img::png 1.3-' "$main_file"; then
        info "img::png requirement is already corrected."
    elif grep -Fq 'package require img::png 1.3' "$main_file"; then
        sed -i 's/package require img::png 1\.3/package require img::png 1.3-/' "$main_file"
        ok "Updated img::png requirement in lib/main.tcl"
    else
        err "Could not find the expected img::png requirement in lib/main.tcl."
        warn "The file was backed up; no automatic replacement was made."
        return 1
    fi

    if grep -Fq 'package require Itcl 3.4-' "$cli_file"; then
        info "Itcl requirement is already corrected."
    elif grep -Fq 'package require Itcl 3.4' "$cli_file"; then
        sed -i 's/package require Itcl 3\.4/package require Itcl 3.4-/' "$cli_file"
        ok "Updated Itcl requirement in lib/cli.tcl"
    else
        err "Could not find the expected Itcl requirement in lib/cli.tcl."
        warn "The file was backed up; no automatic replacement was made."
        return 1
    fi

    # Detect an already-applied patch before running patch's dry-run mode.
    if grep -Fq 'choose the syntax by trying it' "$main_file" &&
       grep -Fq 'signal add SIGINT' "$main_file"; then
        ok "Signal compatibility patch is already present."
        return 0
    fi

    info "Checking Signal patch with a dry run (no source changes)..."
    if ! ( cd "$ide_dir" && patch --dry-run -p1 < "$patch_file" ); then
        err "Patch dry run failed. The Signal patch has NOT been applied."
        warn "Check that this is the expected MCU 8051 IDE 1.4.9 source tree."
        return 1
    fi

    info "Dry run successful. Applying mcu8051ide-signal.patch..."
    if ( cd "$ide_dir" && patch -p1 < "$patch_file" ); then
        ok "Signal compatibility patch applied successfully."
    else
        err "Patch application failed."
        warn "Original main.tcl and cli.tcl backups are available with suffix .bak.$stamp"
        return 1
    fi

    ok "MCU 8051 IDE source corrections are complete."
    info "You can now continue with the normal build/install process."
}

make_tclsh85_symlink() {
    if [[ ! -e /usr/bin/tclsh8.5 ]]; then
        sudo ln -s /usr/bin/tclsh /usr/bin/tclsh8.5
        ok "Symlink created: /usr/bin/tclsh8.5 -> /usr/bin/tclsh"
    else
        info "/usr/bin/tclsh8.5 already exists."
    fi
}

tcl_deps_menu() {
    ensure_tclsh || return 0
    while true; do
        check_tcl_packages
        menu "Select an action:" 1 \
            "Install all missing standard packages (bwidget, itcl, tcllib, tkimg, tdom, tk)" \
            "Build and install missing 'Signal' (tclsignal) from github.com/wjoye/tclsignal" \
            "Apply MCU 8051 IDE source fixes and Signal compatibility patch" \
            "Create /usr/bin/tclsh8.5 symlink to /usr/bin/tclsh" \
            "Re-run the package check" \
            "Return to Main Menu"
        case "$MENU_CHOICE" in
            1) install_missing_std ;;
            2) build_signal ;;
            3) repair_mcu8051ide || true ;;
            4) make_tclsh85_symlink ;;
            5) : ;;
            6) return 0 ;;
        esac
    done
}

# ----------------------------------------------------------------------------
# Alien helpers
# ----------------------------------------------------------------------------
add_alien_repo() {
    warn "Alien is not in your enabled repositories."
    info "Find a Tumbleweed repo at https://software.opensuse.org/package/alien"
    info "(tick 'Show community packages'), then paste the repository URL here."
    ask "Repository URL (Enter to skip): " ""
    if [[ -z "$ANSWER" ]]; then
        warn "Skipped adding a repository."
        return 1
    fi
    if [[ ! "$ANSWER" =~ ^https?:// ]]; then
        err "That does not look like an http(s) URL."
        return 1
    fi
    if ! sudo zypper lr alien-extra >/dev/null 2>&1; then
        try sudo zypper --non-interactive addrepo --refresh "$ANSWER" alien-extra || return 1
    else
        info "Repository alias 'alien-extra' already exists - reusing it."
    fi
    try sudo zypper --non-interactive --gpg-auto-import-keys refresh alien-extra || return 1
    try sudo zypper --non-interactive install alien
}

ensure_alien_tools() {
    printf '\n'
    head1 "Checking Alien and its helper tools..."
    local -a need_pkgs=()
    local tool pkg
    # tool:openSUSE-package
    for pair in "rpmbuild:rpm-build" "dpkg-deb:dpkg" "perl:perl" "make:make"; do
        tool="${pair%%:*}"; pkg="${pair##*:}"
        if command -v "$tool" >/dev/null 2>&1; then
            ok   "  $tool : OK"
        else
            err  "  $tool : MISSING (package: $pkg)"
            need_pkgs+=("$pkg")
        fi
    done

    if command -v alien >/dev/null 2>&1; then
        ok "  alien : OK"
    else
        err "  alien : MISSING"
        info "Trying to install alien from your enabled repositories..."
        if ! try sudo zypper --non-interactive install alien; then
            add_alien_repo || true
        fi
    fi

    if (( ${#need_pkgs[@]} )); then
        info "Installing helper tools: ${need_pkgs[*]}"
        try sudo zypper --non-interactive install "${need_pkgs[@]}" || true
    fi

    if command -v alien >/dev/null 2>&1; then
        ok "Alien is ready."
        return 0
    fi
    err "Alien is still not installed - conversion is not possible yet."
    return 1
}

# ----------------------------------------------------------------------------
# Package conversion
# ----------------------------------------------------------------------------
ensure_output_dir() {
    if [[ -d "$OUTPUT_DIR" ]]; then
        info "Directory '$OUTPUT_DIR' exists."
    else
        warn "Directory '$OUTPUT_DIR' does not exist. Creating it now..."
        mkdir -p "$OUTPUT_DIR"
        ok "Created directory '$OUTPUT_DIR'."
    fi
}

# NOTE: the package you enter is only ever READ - this script never deletes it.
convert_package() {
    local PKG_FILE FORMAT_FLAG DEFAULT_ARCH BUILD_FLAG SCRIPT_FLAG TARGET_ARCH LOG_FILE rc=0

    ensure_alien_tools || return 0

    printf '\n'
    ask "Please enter the path to your package (.deb or .rpm): " ""
    PKG_FILE="$ANSWER"
    PKG_FILE="${PKG_FILE/#\~/$HOME}"

    if [[ ! -f "$PKG_FILE" ]]; then
        err "Error: File '$PKG_FILE' not found."
        return 0
    fi
    PKG_FILE="$(realpath "$PKG_FILE")"

    menu "Select conversion direction:" 1 \
        "DEB to RPM (--to-rpm)" "RPM to DEB (--to-deb)" "Cancel - back to Main Menu"
    case "$MENU_CHOICE" in
        1)
            if [[ "$PKG_FILE" != *.deb ]]; then
                err "Error: Expected a .deb file for DEB to RPM conversion."; return 0
            fi
            FORMAT_FLAG="--to-rpm"; DEFAULT_ARCH="x86_64" ;;
        2)
            if [[ "$PKG_FILE" != *.rpm ]]; then
                err "Error: Expected an .rpm file for RPM to DEB conversion."; return 0
            fi
            FORMAT_FLAG="--to-deb"; DEFAULT_ARCH="amd64" ;;
        3) return 0 ;;
    esac

    menu "Select build mode:" 0 "Generate build tree only (-g)" "Build complete package"
    case "$MENU_CHOICE" in 1) BUILD_FLAG="-g" ;; 2) BUILD_FLAG="" ;; esac

    menu "Include package maintainer scripts (--scripts)?" 0 \
        "Yes (recommended for desktop apps)" "No"
    case "$MENU_CHOICE" in 1) SCRIPT_FLAG="--scripts" ;; 2) SCRIPT_FLAG="" ;; esac

    printf '\n'
    ask "Enter target architecture [default: $DEFAULT_ARCH]: " "$DEFAULT_ARCH"
    TARGET_ARCH="$ANSWER"

    printf '\n'
    ensure_output_dir

    local -a ALIEN_ARGS=("$FORMAT_FLAG" "--target=$TARGET_ARCH" "-v")
    if [[ -n "$BUILD_FLAG"  ]]; then ALIEN_ARGS+=("$BUILD_FLAG");  fi
    if [[ -n "$SCRIPT_FLAG" ]]; then ALIEN_ARGS+=("$SCRIPT_FLAG"); fi
    ALIEN_ARGS+=("$PKG_FILE")

    LOG_FILE="log_$(date +%Y-%m-%d_%H-%M-%S).txt"

    printf '\n'
    info "Output folder : $OUTPUT_DIR/"
    info "Running       : sudo alien ${ALIEN_ARGS[*]}"
    info "Logging to    : $OUTPUT_DIR/$LOG_FILE"
    tw "$C_GREY" "----------------------------------------"

    ( cd "$OUTPUT_DIR" && sudo alien "${ALIEN_ARGS[@]}" 2>&1 | tee "$LOG_FILE" ) || rc=$?

    # Hand ownership of anything alien created (as root) back to the current user
    sudo chown -R "$(id -un)":"$(id -gn)" "$OUTPUT_DIR" || true

    tw "$C_GREY" "----------------------------------------"
    if (( rc == 0 )); then
        ok "Done. Output and log saved inside '$OUTPUT_DIR/'."
    else
        err "alien exited with status $rc - see '$OUTPUT_DIR/$LOG_FILE'."
    fi
}

# ----------------------------------------------------------------------------
# Main menu
# ----------------------------------------------------------------------------
main() {
    banner
    while true; do
        menu "Main Menu:" 1 \
            "Convert a package (.deb <-> .rpm) into ./$OUTPUT_DIR" \
            "Check & install MCU 8051 IDE Tcl/Tk dependencies (including Signal)" \
            "Check Alien and conversion tools (adds a repository if needed)" \
            "Exit"
        case "$MENU_CHOICE" in
            1) convert_package ;;
            2) tcl_deps_menu ;;
            3) ensure_alien_tools || true ;;
            4) info "Exiting."; exit 0 ;;
        esac
        printf '\n'
    done
}

main "$@"
