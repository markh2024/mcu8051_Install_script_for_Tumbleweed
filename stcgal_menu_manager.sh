#!/usr/bin/env bash

set -Eeuo pipefail

# Global paths. Resolve the pipx interpreter and package location from the
# installed stcgal command so this works across Python versions and lib/lib64.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
USER_BIN="$HOME/.local/bin"
CUSTOM_PKG_DIR="$HOME/stcgal-custom/stcgal"
CUSTOM_LAUNCHER="$USER_BIN/stcgal-custom"
STCGAL_EXECUTABLE=""
STCGAL_PYTHON=""
STCGAL_DIR=""

resolve_stcgal_environment() {
    local candidate="" shebang="" first="" second="" venv_root=""
    local -a candidates=()

    local pipx_home="${PIPX_HOME:-$HOME/.local/share/pipx}"
    local detected app

    export PATH="$USER_BIN:$PATH"
    STCGAL_EXECUTABLE="$(command -v stcgal 2>/dev/null || true)"

    # If the pipx app link is missing, ask pipx to expose it again. This is a
    # link repair, not a reinstall, and leaves the existing venv untouched.
    if [[ -z "$STCGAL_EXECUTABLE" ]] && command -v pipx >/dev/null 2>&1; then
        detected="$(pipx environment --value PIPX_HOME 2>/dev/null || true)"
        [[ -n "$detected" ]] && pipx_home="$detected"
        detected="$(pipx environment --value PIPX_BIN_DIR 2>/dev/null || true)"
        [[ -n "$detected" ]] && export PATH="$detected:$PATH"
        pipx expose stcgal >/dev/null 2>&1 || true
        hash -r
        STCGAL_EXECUTABLE="$(command -v stcgal 2>/dev/null || true)"
    fi

    # Fallback for older pipx versions: use the executable in its venv
    # directly and add that venv's bin directory to this manager's PATH.
    if [[ -z "$STCGAL_EXECUTABLE" ]]; then
        app="$pipx_home/venvs/stcgal/bin/stcgal"
        if [[ -x "$app" ]]; then
            STCGAL_EXECUTABLE="$app"
            export PATH="$(dirname -- "$app"):$PATH"
            hash -r
        fi
    fi

    if [[ -z "$STCGAL_EXECUTABLE" || ! -x "$STCGAL_EXECUTABLE" ]]; then
        echo "ERROR: Standard stcgal executable was not found."
        echo "No usable pipx application link or stcgal venv executable was found."
        echo "Run the main MCU 8051 installer and choose STCGAL installation first."
        return 1
    fi

    IFS= read -r shebang < "$STCGAL_EXECUTABLE" || true
    if [[ "$shebang" == '#!'* ]]; then
        shebang="${shebang#\#!}"
        read -r first second _ <<< "$shebang"
        if [[ "$first" == "/usr/bin/env" || "$first" == "/bin/env" ]]; then
            candidate="$(command -v "$second" 2>/dev/null || true)"
        else
            candidate="$first"
        fi
        [[ -n "$candidate" && -x "$candidate" ]] && candidates+=("$candidate")
    fi

    # Common pipx locations are fallbacks only; the active command's shebang
    # is preferred and therefore remains correct if pipx is configured elsewhere.
    for venv_root in \
        "$HOME/.local/share/pipx/venvs/stcgal" \
        "${PIPX_LOCAL_VENVS:-/nonexistent}/stcgal"; do
        for candidate in "$venv_root/bin/python" "$venv_root/bin/python3"; do
            [[ -x "$candidate" ]] && candidates+=("$candidate")
        done
    done
    candidates+=("$(command -v python3 2>/dev/null || true)")

    for candidate in "${candidates[@]}"; do
        [[ -n "$candidate" && -x "$candidate" ]] || continue
        if "$candidate" -c 'import stcgal' >/dev/null 2>&1; then
            STCGAL_PYTHON="$candidate"
            break
        fi
    done
    if [[ -z "$STCGAL_PYTHON" ]]; then
        echo "ERROR: Could not find a Python interpreter that imports the installed stcgal package."
        return 1
    fi

    STCGAL_DIR="$("$STCGAL_PYTHON" -c 'import importlib.util, pathlib; s=importlib.util.find_spec("stcgal"); print(pathlib.Path(s.origin).parent if s and s.origin else "")' 2>/dev/null || true)"
    if [[ -z "$STCGAL_DIR" || ! -d "$STCGAL_DIR" ]]; then
        echo "ERROR: Could not locate the installed stcgal Python package."
        return 1
    fi

    echo "Standard stcgal: $STCGAL_EXECUTABLE"
    echo "Python interpreter: $STCGAL_PYTHON"
    echo "Python package: $STCGAL_DIR"
}

# Output files
INFO_FILE="stcgal_info.txt"
SOURCE_FILE="stcgal_source_info.txt"
INIT_FILE="Protocols.txt"
DETAILS_FILE="stcgal_protocol_details.txt"
PROTOCOL_FILE="Protocols_detection.txt"
AUTO_BAUD="Auto_Detection.txt"
STRUCTURE="Package_Structure.txt"
MAIN_ENTRY="Entrypoints.txt"
ARGSTEST="Argument.pass.txt"
PATCH_FILE="verifyPatch.txt"
TEST_FILE="Test_Installations.txt"

# Parallel global arrays (9 diagnostic reports only)
FUNCTIONS=(
    "device_check"             # 1
    "implementation"           # 2
    "Initialisation"           # 3
    "inspect_protocol_details" # 4
    "protocol_detection"       # 5
    "auto_detection"           # 6
    "package_structure"        # 7
    "entry_points"             # 8
    "argument_passing"         # 9
)

OUTPUT_FILES=(
    "$INFO_FILE"
    "$SOURCE_FILE"
    "$INIT_FILE"
    "$DETAILS_FILE"
    "$PROTOCOL_FILE"
    "$AUTO_BAUD"
    "$STRUCTURE"
    "$MAIN_ENTRY"
    "$ARGSTEST"
)

ALL_TRACKED_FILES=(
    "${OUTPUT_FILES[@]}"
    "$PATCH_FILE"
    "$TEST_FILE"
)

# --- Part 1: Environment & Device Check ---
device_check() {
    local out_file="$1"
    {
        echo "===== stcgal executable ====="
        command -v stcgal || true
        readlink -f "$(command -v stcgal)" || true

        echo
        echo "===== stcgal version ====="
        stcgal --version

        echo
        echo "===== stcgal options ====="
        stcgal --help | head -40

        echo
        echo "===== pipx installation ====="
        pipx list

        echo
        echo "===== Serial devices ====="
        find /dev -maxdepth 2 \( -name 'ttyUSB*' -o \
            -name 'ttyACM*' -o -path '/dev/serial/by-id/*' \) -print || true
    } > "$out_file" 2>&1
}

# --- Part 2: Python Package & Serial Implementation ---
implementation() {
    local out_file="$1"
    {
        local detected_dir
        detected_dir=$("$STCGAL_PYTHON" -c \
        'import importlib.util, pathlib; print(pathlib.Path(importlib.util.find_spec("stcgal").origin).parent)')

        echo "===== Python package location ====="
        echo "$detected_dir"

        echo
        echo "===== Serial implementation ====="
        grep -RnE 'serial\.Serial|Serial\(|baudrate|PARITY|STOPBITS|handshake' \
            "$detected_dir" --include='*.py' | head -100 || true
    } > "$out_file" 2>&1
} 

# --- Part 3: The exact serial initialisation code ---
Initialisation() {
    local out_file="$1"
    {
        echo "===== 1. Base protocol configuration ====="
        sed -n '65,105p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 2. Serial port initialisation ====="
        sed -n '285,365p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 3. Protocol-specific parity ====="
        sed -n '410,435p' "$STCGAL_DIR/protocols.py"
        sed -n '1040,1065p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 4. Command-line argument handling ====="
        sed -n '250,290p' "$STCGAL_DIR/frontend.py"
    } > "$out_file" 2>&1
} 

# --- Part 4: Deep Protocol & Parity Inspection ---
inspect_protocol_details() {
    local out_file="$1"
    {
        echo "===== Parity assignments and serial initialisation ====="
        grep -n -B4 -A5 -E 'self\.ser\.parity|serial\.Serial\(' \
            "$STCGAL_DIR/protocols.py" || true

        echo
        echo "===== Protocol construction and initialisation ====="
        grep -n -B5 -A8 -E 'Protocol\(|protocol_class|protocols\[|baud_handshake' \
            "$STCGAL_DIR/frontend.py" || true

        echo
        echo "===== Serial connection and disconnection methods ====="
        grep -n -B3 -A12 -E 'def connect|def disconnect|def initialize\(' \
            "$STCGAL_DIR/protocols.py" || true
    } > "$out_file" 2>&1
}

# --- Part 5: Protocol Detection ---
protocol_detection() {
    local out_file="$1"
    {
        echo "===== 1. First dynamic parity change ====="
        sed -n '210,255p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 2. Second dynamic parity change ====="
        sed -n '665,710p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 3. Automatic protocol detection ====="
        sed -n '378,475p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 4. Main programmer initialisation ====="
        sed -n '1,100p' "$STCGAL_DIR/frontend.py"
    } > "$out_file" 2>&1
}

# --- Part 6: Auto Detection ---
auto_detection() {
    local out_file="$1"
    {
        echo "===== 1. Identify the protocol containing the second parity change ====="
        sed -n '630,705p' "$STCGAL_DIR/protocols.py"

        echo
        echo "===== 2. Find automatic protocol handover ====="
        grep -n -B8 -A15 -E 'protocol_name|\.initialize\(' \
            "$STCGAL_DIR/frontend.py" "$STCGAL_DIR/protocols.py" || true

        echo
        echo "===== 3. Inspect the programmer run sequence ====="
        grep -n -A100 'def run(' "$STCGAL_DIR/frontend.py" || true
    } > "$out_file" 2>&1
}

# --- Part 7: Package Structure ---
package_structure() {
    local out_file="$1"
    local target="$HOME/stcgal-custom"
    {
        echo "===== Source package ====="
        ls -ld "$STCGAL_DIR"

        echo
        echo "===== Existing custom destination ====="
        if [ -e "$target" ]; then
            echo "Destination already exists:"
            ls -ld "$target"
        else
            echo "Destination is available."
        fi

        echo
        echo "===== Python and PySerial ====="
        "$STCGAL_PYTHON" -c \
        'import sys, serial, stcgal; print("Python:", sys.version); print("PySerial:", serial.VERSION); print("stcgal:", stcgal.__version__)'

        echo
        echo "===== Installed command entry point ====="
        head -n 1 "$STCGAL_EXECUTABLE"
    } > "$out_file" 2>&1
}

# --- Part 8: Entry Points ---
entry_points() {
    local out_file="$1"
    {
        echo "===== Installed launcher ====="
        sed -n '1,80p' "$STCGAL_EXECUTABLE"

        echo
        echo "===== Package files ====="
        find "$STCGAL_DIR" -maxdepth 2 -type f -printf '%P\n' | sort

        echo
        echo "===== Registered command entry point ====="
        "$STCGAL_PYTHON" - << 'EOF'
from importlib.metadata import distribution
dist = distribution("stcgal")
print("Distribution:", dist.metadata["Name"])
print("Version:", dist.version)
for entry in dist.entry_points:
    if entry.group == "console_scripts":
        print(entry.name, "=", entry.value)
EOF

        echo
        echo "===== Package startup file ====="
        if [ -f "$STCGAL_DIR/__main__.py" ]; then
            sed -n '1,160p' "$STCGAL_DIR/__main__.py"
        else
            echo "No __main__.py found."
        fi
    } > "$out_file" 2>&1
}

# --- Part 9: Argument Passing ---
argument_passing() {
    local out_file="$1"
    {
        echo "===== Serial connection and parity assignments ====="
        grep -n -C 4 -E \
            'serial\.Serial|self\.ser\.parity|PARITY =|def connect|def initialize\(' \
            "$STCGAL_DIR/protocols.py" || true

        echo
        echo "===== Frontend protocol creation and arguments ====="
        grep -n -C 5 -E \
            'def initialize_protocol|StcAutoProtocol|add_argument\("-b"|add_argument\("-l"|def run\(' \
            "$STCGAL_DIR/frontend.py" || true

        echo
        echo "===== Protocol class inheritance ====="
        grep -n -E '^class .*Protocol' "$STCGAL_DIR/protocols.py" || true
    } > "$out_file" 2>&1
}

# --- Part 10: Patch Custom Source Code ---
patch_Code() {
    local out_file="$1"

    if [[ ! -d "$CUSTOM_PKG_DIR" ]]; then
        echo "ERROR: Directory $CUSTOM_PKG_DIR does not exist."
        return 1
    fi

    if [[ ! -x "$STCGAL_PYTHON" ]]; then
        echo "ERROR: Python interpreter not found: $STCGAL_PYTHON"
        return 1
    fi

    if [[ ! -f "$CUSTOM_PKG_DIR/protocols.py" ||
          ! -f "$CUSTOM_PKG_DIR/frontend.py" ]]; then
        echo "ERROR: Required Python source files are missing."
        return 1
    fi

    echo "Checking custom stcgal source..."

    if (
        "$STCGAL_PYTHON" - "$CUSTOM_PKG_DIR" <<'PY_PATCH'
from pathlib import Path
from datetime import datetime
import py_compile
import shutil
import sys

root = Path(sys.argv[1])
protocol_file = root / "protocols.py"
frontend_file = root / "frontend.py"

protocol_text = protocol_file.read_text()
frontend_text = frontend_file.read_text()

changes = [
    (
        protocol_file,
        """        self.linearBaseAddress = 0

    def progress_text_cb""",
        '''        self.linearBaseAddress = 0
        self.parity_override = None
        self.stopbits = serial.STOPBITS_ONE

    def configure_serial(self, parity, stopbits):
        """Configure optional serial parity and stop-bit overrides."""

        parity_values = {
            "protocol": None,
            "none": serial.PARITY_NONE,
            "even": serial.PARITY_EVEN,
            "odd": serial.PARITY_ODD,
            "mark": serial.PARITY_MARK,
            "space": serial.PARITY_SPACE,
        }

        stopbit_values = {
            "1": serial.STOPBITS_ONE,
            "1.5": serial.STOPBITS_ONE_POINT_FIVE,
            "2": serial.STOPBITS_TWO,
        }

        if parity not in parity_values:
            raise ValueError("Invalid parity setting: " + str(parity))

        if stopbits not in stopbit_values:
            raise ValueError("Invalid stop-bit setting: " + str(stopbits))

        self.parity_override = parity_values[parity]
        self.stopbits = stopbit_values[stopbits]

    def set_parity(self, protocol_parity):
        """Apply the manual override or preserve protocol-selected parity."""

        if self.parity_override is None:
            self.ser.parity = protocol_parity
        else:
            self.ser.parity = self.parity_override

    def progress_text_cb''',
    ),
    (
        protocol_file,
        """        packet = self.read_packet()
        if packet[0] == 0x80:
            # need to re-ack
            self.ser.parity = serial.PARITY_EVEN""",
        """        packet = self.read_packet()
        if packet[0] == 0x80:
            # need to re-ack
            self.set_parity(serial.PARITY_EVEN)""",
    ),
    (
        protocol_file,
        "self.ser = serial.Serial(port=self.port, parity=self.PARITY)",
        """self.ser = serial.Serial(
            port=self.port,
            parity=(
                self.parity_override
                if self.parity_override is not None
                else self.PARITY
            ),
            stopbits=self.stopbits
        )""",
    ),
    (
        protocol_file,
        "self.ser.parity = self.PARITY",
        "self.set_parity(self.PARITY)",
    ),
    (
        protocol_file,
        '''        self.options = Stc89Option(status_packet[1])
        self.options.print()

        self.ser.parity = "E"''',
        """        self.options = Stc89Option(status_packet[1])
        self.options.print()

        self.set_parity(serial.PARITY_EVEN)""",
    ),
    (
        frontend_file,
        """        self.protocol.debug = opts.debug

    def emit_options""",
        """        self.protocol.debug = opts.debug
        self.protocol.configure_serial(opts.parity, opts.stopbits)

    def emit_options""",
    ),
    (
        frontend_file,
        """    parser.add_argument("-l", "--handshake", help="handshake baud rate (default: 2400)", type=BaudType(), default=2400)
    parser.add_argument("-o", "--option", help="set option (can be used multiple times, see documentation)", action="append")""",
        """    parser.add_argument("-l", "--handshake", help="handshake baud rate (default: 2400)", type=BaudType(), default=2400)
    parser.add_argument("--parity", help="serial parity (default: protocol)", choices=["protocol", "none", "even", "odd", "mark", "space"], default="protocol")
    parser.add_argument("--stopbits", help="serial stop bits (default: 1)", choices=["1", "1.5", "2"], default="1")
    parser.add_argument("-o", "--option", help="set option (can be used multiple times, see documentation)", action="append")""",
    ),
]

states = []
for path, old, new in changes:
    source = path.read_text()
    old_count = source.count(old)
    new_count = source.count(new)

    if old_count == 1 and new_count == 0:
        states.append("original")
    elif old_count == 0 and new_count == 1:
        states.append("patched")
    else:
        raise SystemExit(
            f"ERROR: Incomplete or unexpected patch state in {path.name}. "
            f"Original matches={old_count}, patched matches={new_count}. "
            "No source files have been changed."
        )

if all(state == "patched" for state in states):
    print("All serial configuration changes are already installed.")
    print("No backup or source modification is necessary.")
    py_compile.compile(str(protocol_file), doraise=True)
    py_compile.compile(str(frontend_file), doraise=True)
    print("Python syntax checks passed.")
    raise SystemExit(0)

if not all(state == "original" for state in states):
    raise SystemExit(
        "ERROR: Mixed patch state detected. No source files have been changed."
    )

# Build both complete patched files in memory before writing anything.
updated = {}
for path in (protocol_file, frontend_file):
    source = path.read_text()
    for change_path, old, new in changes:
        if change_path == path:
            source = source.replace(old, new, 1)
    updated[path] = source

stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
backups = {
    protocol_file: root / f"protocols.py.pre-serial-settings-{stamp}",
    frontend_file: root / f"frontend.py.pre-serial-settings-{stamp}",
}

# Back up both originals before modifying either source file.
for path, backup in backups.items():
    shutil.copy2(path, backup)
    print(f"Backup created: {backup.name}")

try:
    protocol_file.write_text(updated[protocol_file])
    frontend_file.write_text(updated[frontend_file])

    py_compile.compile(str(protocol_file), doraise=True)
    py_compile.compile(str(frontend_file), doraise=True)

except Exception:
    print("ERROR: Patch or syntax verification failed. Restoring originals.")
    for path, backup in backups.items():
        shutil.copy2(backup, path)
    raise

print("All serial configuration changes applied successfully.")
print("Both Python syntax checks passed.")
PY_PATCH
    ) > "$out_file" 2>&1; then
        echo "Patch verification:"
        cat "$out_file"
        echo "Patch operation successful."
    else
        local rc=$?
        echo "ERROR: Patch operation failed (exit status $rc)."
        cat "$out_file"
        return "$rc"
    fi
}

# --- Part 11: Restore Original Backup ---
restore_backup() {
    if [[ ! -d "$CUSTOM_PKG_DIR" ]]; then
        echo "ERROR: Directory $CUSTOM_PKG_DIR does not exist."
        return 1
    fi

    local latest_proto
    local latest_front
    latest_proto=$(ls -1t "$CUSTOM_PKG_DIR"/protocols.py.pre-serial-settings-* 2>/dev/null | head -n 1 || true)
    latest_front=$(ls -1t "$CUSTOM_PKG_DIR"/frontend.py.pre-serial-settings-* 2>/dev/null | head -n 1 || true)

    if [[ -z "$latest_proto" || -z "$latest_front" ]]; then
        echo "No backup files (*.pre-serial-settings-*) found in $CUSTOM_PKG_DIR."
        return 1
    fi

    echo "Found backups:"
    echo "  - $(basename "$latest_proto")"
    echo "  - $(basename "$latest_front")"
    read -rp "Restore these files to protocols.py and frontend.py? [y/N]: " confirm

    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        cp -av "$latest_proto" "$CUSTOM_PKG_DIR/protocols.py"
        cp -av "$latest_front" "$CUSTOM_PKG_DIR/frontend.py"
        echo "Backup restored successfully."
    else
        echo "Restore cancelled."
    fi
}

# --- Part 12: Create Custom Launcher ---
create_custom_launcher() {
    mkdir -p "$HOME/.local/bin"

    {
        printf '#!%s\n' "$STCGAL_PYTHON"
        cat <<'PY'
import os
import sys

# Ensure the customised package is imported before the pipx installation.
sys.path.insert(0, os.path.join(os.path.expanduser("~"), "stcgal-custom"))

from stcgal.frontend import cli

if __name__ == "__main__":
    sys.argv[0] = sys.argv[0].removesuffix(".exe")
    sys.exit(cli())
PY
    } > "$CUSTOM_LAUNCHER"

    chmod 755 "$CUSTOM_LAUNCHER"
    echo "Created executable launcher at: $CUSTOM_LAUNCHER"
}

# --- Part 13: Test Both Installations ---
test_both_installations() {
    local out_file="${1:-$TEST_FILE}"

    if [[ ! -x "$CUSTOM_LAUNCHER" ]]; then
        echo "ERROR: $CUSTOM_LAUNCHER not found or not executable."
        echo "Please run 'Create custom launcher' from the menu first."
        return 1
    fi

    {
        echo "===== Custom stcgal version ====="
        "$CUSTOM_LAUNCHER" --version

        echo
        echo "===== Custom serial options ====="
        "$CUSTOM_LAUNCHER" --help | grep -E \
            'parity|stopbits|handshake|transfer baud' || true

        echo
        echo "===== Original stcgal version ====="
        "$STCGAL_EXECUTABLE" --version

        echo
        echo "===== Confirm custom package location ====="
        "$STCGAL_PYTHON" -c '
import sys
sys.path.insert(0, sys.argv[1])
import stcgal
import stcgal.protocols
print("Package:", stcgal.__file__)
print("Protocols:", stcgal.protocols.__file__)
' "$HOME/stcgal-custom"
    } 2>&1 | tee "$out_file"

    echo
    echo "Test results also saved to $out_file"
}

# --- Part 14: Cleanup & Execution Helpers ---
cleanup_report_files() {
    for file in "${OUTPUT_FILES[@]}"; do
        if [[ -n "$file" && -f "$file" ]]; then
            rm -v "$file"
        fi
    done
}

cleanup_all_files() {
    for file in "${ALL_TRACKED_FILES[@]}"; do
        if [[ -n "$file" && -f "$file" ]]; then
            rm -v "$file"
        fi
    done
}

list_generated_files() {
    echo
    echo "Tracked report files:"
    for file in "${OUTPUT_FILES[@]}"; do
        if [[ -f "$file" ]]; then
            echo "  [CREATED] $file"
        else
            echo "  [MISSING] $file"
        fi
    done
}

run_all_reports() {
    cleanup_report_files
    for i in "${!FUNCTIONS[@]}"; do
        local func="${FUNCTIONS[$i]}"
        local file="${OUTPUT_FILES[$i]}"
        
        echo "Running $func -> $file"
        "$func" "$file"
    done
    list_generated_files
}

# --- Interactive Menu ---
show_menu() {
    while true; do
        echo
        echo "=========================================="
        echo "        stcgal Customisation Menu         "
        echo "=========================================="
        echo "  1) Run all diagnostic reports (9 files)"
        echo "  2) Apply code patch (verifyPatch.txt)"
        echo "  3) Create custom launcher (stcgal-custom)"
        echo "  4) Test both installations"
        echo "  5) Restore original backup"
        echo "  6) Clean up all generated .txt logs"
        echo "  0) Exit"
        echo "=========================================="
        read -rp "Select an option [0-6]: " choice
        echo

        case "$choice" in
            1) run_all_reports ;;
            2) patch_Code "$PATCH_FILE" ;;
            3) create_custom_launcher ;;
            4) test_both_installations "$TEST_FILE" ;;
            5) restore_backup ;;
            6) cleanup_all_files ;;
            0) echo "Exiting."; exit 0 ;;
            *) echo "Invalid selection. Please enter a number between 0 and 6." ;;
        esac
    done
}

# --- Entry Point ---
if ! resolve_stcgal_environment; then
    echo
    echo "STCGAL menu manager cannot start until the standard stcgal installation is available."
    exit 1
fi

clear
show_menu
