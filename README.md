# MCU 8051 IDE – Installation, Maintenance and Hardware Development

**Author:** MD Harrington  
**Location:** Bexleyheath, Kent, United Kingdom  
**Installer:** `8051Install_mk3_1_14.sh`  
**Installer release:** 3.1.0  
**IDE version:** MCU 8051 IDE 1.4.9  
**Hardware plugins:** STC Programmer (`stcgal_flash.tcl`) and Serial Terminal (`serial_terminal.tcl`)  
**Companion utility:** `stcgal_menu_manager.sh`

---

# An Exceptional IDE Deserves Exceptional Attention

MCU 8051 IDE is an excellent development environment that deserved some attention and modernisation.

Over the course of two weeks of intensive evening development, often working until two or three in the morning, I have worked to improve the original IDE, resolve compatibility issues, introduce new functionality and make practical hardware development considerably more accessible.

This project brings together:

- Improvements and compatibility corrections to the original IDE.
- New hardware plugins for STC microcontroller programming and serial communications.
- A guided installation and maintenance system.
- An enhanced STCGAL programmer with configurable serial parity and stop bits.
- Starter projects and practical examples to help students and developers get started.

There is also a wider motivation behind this work: making 8051 development more accessible and helping users overcome the difficulties often encountered when sourcing inexpensive development boards and associated hardware from marketplaces such as AliExpress, TEMU and eBay.

**Most importantly, this work is for you.**

Whether you are a student, hobbyist, electronics enthusiast, educator or professional developer, I hope this package gives you the tools and confidence to explore, learn, experiment and create.

It needed only three things: effort, time and the willingness to see it through.

Enjoy, and Merry Christmas to everyone, wherever you are in the world.

**Now go and create!**

<p align="center">
  <img src="menu.png" width="507" alt="MCU 8051 IDE installation and management main menu">
</p>

## The Hardware Development Board

The development board used with this project provides an accessible platform for experimenting with 8051 microcontrollers, serial communications and embedded programming.

Similar boards are available through online electronics marketplaces, including AliExpress, eBay and Amazon. Check the actual board specification, MCU type, oscillator frequency, USB interface and schematic before purchasing.

<p align="center">
  <img src="mcudev.png" width="382" alt="8051 microcontroller development board">
</p>

## The MCU 8051 IDE Development Environment

The improved development environment brings together source editing, compilation, simulation and hardware programming through the additional plugins.

<p align="center">
  <img src="ide.png" width="900" alt="MCU 8051 IDE development environment">
</p>

---

# 1. Introduction

This repository contains a guided installer and maintenance utility for MCU 8051 IDE, together with two hardware plugins and a separate manager for the customised `stcgal` programmer.

The scripts are designed for **openSUSE (including Tumbleweed and Leap) and Debian/Ubuntu**. They use the distribution package manager (`zypper` or `apt-get`) for system dependencies and `pipx` for the standard Python `stcgal` application.

> **Important:** The IDE, compiler, programmer and hardware plugins have different jobs. MCU 8051 IDE edits, compiles (through SDCC) and simulates 8051 projects. `stcgal` writes a compiled Intel HEX file to a supported STC microcontroller through a serial connection. The serial-terminal plugin is a general-purpose serial monitor; it does not program a chip.

# 2. Contents

- [Project links and starter projects](#3-project-links-and-starter-projects)
- [Files and installation locations](#4-files-and-installation-locations)
- [Requirements and platform support](#5-requirements-and-platform-support)
- [Main installer menu](#6-main-installer-menu)
- [Complete installation sequence](#7-complete-installation-sequence)
- [Tcl/Tk dependencies and Signal extension](#8-tcltk-dependencies-and-signal-extension)
- [The Tcl signal compatibility patch](#9-the-tcl-signal-compatibility-patch)
- [IDE source-version corrections](#10-ide-source-version-corrections)
- [Hardware plugin installation and discovery](#11-hardware-plugin-installation-and-discovery)
- [STC programmer plugin](#12-stc-programmer-plugin-code-and-operation)
- [Serial terminal plugin](#13-serial-terminal-plugin-code-and-operation)
- [STCGAL installation and recovery](#14-stcgal-installation-and-recovery)
- [STCGAL customisation manager](#15-stcgal-customisation-manager)
- [Custom parity and stop-bit implementation](#16-how-the-custom-parity-and-stop-bit-patch-works)
- [SDCC setup](#17-sdcc-setup)
- [Package conversion utility](#18-package-conversion-utility)
- [Troubleshooting](#19-troubleshooting)
- [Flowcharts](#20-flowcharts)
- [Version and maintenance notes](#21-version-and-maintenance-notes)

---

# 3. Project links and starter projects

- **MCU 8051 IDE project on SourceForge:** https://sourceforge.net/projects/mcu8051ide/
- **MCU 8051 IDE 1.4.9 source archive:** https://downloads.sourceforge.net/project/mcu8051ide/mcu8051ide/1.4.9/mcu8051ide-1.4.9.tar.gz
- **Starter projects and 8051 code walkthroughs:** [docs/StarterProjects.md](docs/StarterProjects.md)
- **Standalone serial terminal plugin:** [serial_terminal.tcl](serial_terminal.tcl)
- **Main installer:** [8051Install_mk3_1_14.sh](8051Install_mk3_1_14.sh)
- **STCGAL customisation manager:** [stcgal_menu_manager.sh](stcgal_menu_manager.sh)

The starter-project guide covers:

- Setting up SDCC.
- Compiling and simulating a blinking LED project.
- Understanding 8051 Special Function Registers (SFRs).
- Working with timers.
- A 4-bit HD44780 LCD example.

The guide identifies the compiler version used when its examples were prepared.

Board wiring, oscillator frequency and STC-specific features must still be checked against the actual development board and its schematic.

---

# 4. Files and installation locations

Keep the main installer and the STCGAL manager in the **same directory**.

The installer locates the manager relative to its own location (`SCRIPT_DIR`), rather than searching the user's `PATH`.

## Repository files

| File | Purpose |
|---|---|
| `8051Install_mk3_1_14.sh` | Main installation, maintenance and package-conversion menu |
| `stcgal_menu_manager.sh` | Diagnostics and source customisation for the STCGAL Python package |
| `serial_terminal.tcl` | Standalone copy of the serial-terminal hardware plugin |
| `README.md` | Main project documentation |
| `docs/StarterProjects.md` | Companion 8051 starter-project guide |
| `menu.png` | Installer menu screenshot |
| `mcudev.png` | Development board photograph |
| `ide.png` | IDE screenshot |

## Default installation paths

| Path | Purpose |
|---|---|
| `~/mcu8051ide-1.4.9` | IDE source/install root (`IDE_ROOT`) |
| `~/mcu8051ide-1.4.9/mcu8051ide` | Real executable launcher inside the IDE root |
| `~/.local/bin/mcu8051ide` | User command linked to the real launcher |
| `~/mcu8051ide-1.4.9/hwplugins/` | Hardware plugin directory |
| `~/.local/share/8051-install-helper/logs/` | Signal extension build logs |
| `~/stcgal-custom/stcgal/` | Customised Python package source |
| `~/.local/bin/stcgal-custom` | Custom STCGAL launcher |
| `~/.config/mcu8051ide/stcgal_flash.conf` | STC plugin's remembered serial/programming settings |

`IDE_ROOT` and `OUTPUT_DIR` can be overridden through environment variables before launching the installer.

The STCGAL custom package and launcher paths are based on `$HOME`.

## Installing the scripts

Extract the supplied integrated archive so that the following files sit together:

```text
8051Install_mk3_1_14.sh
stcgal_menu_manager.sh
serial_terminal.tcl
README.md
docs/
```

Make the scripts executable:

```bash
chmod +x 8051Install_mk3_1_14.sh stcgal_menu_manager.sh
```

Start the installer:

```bash
./8051Install_mk3_1_14.sh
```

The installer can also be started by passing its full path.

The main installer launches the STCGAL manager using Bash, but the manager should still be kept beside the installer.

---

# 5. Requirements and platform support

## Supported distribution families

The installer detects the operating system using `/etc/os-release` and selects the appropriate package manager.

| Distribution family | Package manager |
|---|---|
| openSUSE Tumbleweed | `zypper` |
| openSUSE Leap | `zypper` |
| Debian | `apt-get` |
| Ubuntu | `apt-get` |

It checks whether requested system packages are already installed before invoking the package manager. This avoids unnecessary repository refreshes when all requested packages are present.

## General tools

The installation workflow uses:

- Bash.
- Tcl/Tk.
- `tar`.
- `sha256sum`.
- `curl` or `wget`.
- `git`.
- `make`.
- A C compiler.
- `sudo`.
- The relevant distribution package utilities.

Some tools are checked or installed when their associated menu operation needs them.

## Python programmer tools

The STCGAL functions use `pipx` to isolate the standard `stcgal` installation.

USB serial support is requested using the `stcgal[usb]` extra.

The manager discovers the Python interpreter and package directory from the installed application rather than assuming a fixed Python minor version or a `lib64` directory.

## Serial permissions and hardware

A USB-to-serial adapter commonly appears as:

```text
/dev/ttyUSB0
/dev/ttyACM0
```

The user's account must have permission to read and write the selected device.

On systems using the `dialout` group, the account can be added with:

```bash
sudo usermod -aG dialout "$USER"
```

Log out and back in for the group change to take effect.

Group names and device permissions vary by distribution.

The installer cannot verify board wiring, power, bootloader state, reset sequence, target chip or USB-serial adapter. Follow the development board manufacturer's instructions before programming.

---

# 6. Main installer menu

The main menu is displayed by `main()` and uses `numbered_menu()` for validated menu input.

| Option | Operation | What it does |
|---:|---|---|
| 1 | Download/install MCU 8051 IDE (complete setup) | Runs the complete first-install sequence |
| 2 | Tcl/Tk package and Signal maintenance | Opens the Tcl/Tk maintenance submenu |
| 3 | Check/install SDCC and configure PATH | Ensures SDCC is available and configures PATH |
| 4 | Check IDE soft link | Checks or repairs the user launcher link |
| 5 | Launch MCU 8051 IDE | Starts the IDE detached from the menu terminal |
| 6 | Convert a package (`.deb` ↔ `.rpm`) | Opens the Alien conversion workflow |
| 7 | STCGAL programmer installation and management | Opens the STCGAL submenu |
| 0 | Exit | Leaves the installer |

## Tcl/Tk maintenance submenu

Option 2 in the main menu opens the Tcl/Tk maintenance submenu.

| Option | Operation |
|---:|---|
| 2 | Install missing standard Tcl/Tk packages |
| 3 | Build/install the Signal Tcl extension |
| 4 | Check Tcl/Tk packages |
| 5 | Check IDE soft link |
| 6 | Apply Tcl version fixes and test/apply the Signal patch |
| 7 | Check/install SDCC and configure PATH |
| 8 | Create/check `tclsh8.5` compatibility link |
| 9 | Launch MCU 8051 IDE |
| 10 | Return to main menu |
| 11 | Install/refresh hardware plugins (STCGAL flash and serial terminal) |

The submenu keeps its published option numbers rather than renumbering them from 1.

## STCGAL submenu

Option 7 in the main menu opens a separate programmer submenu.

| Option | Operation | Behaviour |
|---:|---|---|
| 1 | Check standard/custom `stcgal`; offer installation if missing | Detects both launchers, repairs an exposed pipx command when possible, and offers installation when no usable standard installation is found |
| 2 | Install or repair standard `stcgal` | Ensures pipx is available, installs `stcgal[usb]` if required, and restores the command link if missing |
| 3 | Open the STCGAL customisation and diagnostic manager | Starts `stcgal_menu_manager.sh` from the installer's directory |
| 4 | Check both standard and custom programmer launchers | Performs detection without offering a new installation |
| 0 | Return to the main menu | Closes the submenu only |

Declining an optional STCGAL installation does not disable the other MCU 8051 IDE maintenance functions.

---

# 7. Complete installation sequence

Main-menu option 1 calls `full_install_ide()`.

Its operations are deliberately ordered so that later configuration is performed only after earlier prerequisites succeed.

1. **Download and extract the IDE.**

   The installer downloads MCU 8051 IDE 1.4.9 from SourceForge, checks the archive against the embedded SHA-256 checksum, verifies that it is a valid tar archive, extracts it into a temporary directory, checks for `lib/main.tcl` and `lib/cli.tcl`, and installs the source tree under `IDE_ROOT`.

   If the source tree already exists, it skips the download and ensures the launcher instead.

2. **Check/install Tcl/Tk packages.**

   `install_missing_tcl()` checks the packages needed by the IDE and installs mapped distribution packages where possible.

   Signal is handled separately because it is built from source.

3. **Build/install TclSignal.**

   `install_signal()` locates the `tclConfig.sh` matching the active `tclsh`, installs build dependencies, clones the TclSignal source, inspects the configure script's supported arguments, builds and installs it, then adds a `Signal 1.4` compatibility package index.

4. **Repair IDE source.**

   `repair_ide()` corrects the `img::png` and `Itcl` package version requirements, makes timestamped backups, tests the supplied Signal patch with `patch --dry-run`, applies it when needed, and verifies the final source.

5. **Create/check the IDE launcher.**

   The real launcher is written inside `IDE_ROOT`; `~/.local/bin/mcu8051ide` points to it.

   This preserves the IDE's expected working directory and relative file lookups.

6. **Check/install SDCC.**

   `check_sdcc()` ensures the compiler is available and adjusts `PATH`.

7. **Set up the hardware plugins.**

   The installer repairs the plugin search path, writes the STCGAL programmer and serial-terminal plugin files, installs `xterm` if needed, and ensures the standard STCGAL installation is usable.

   Hardware plugins are optional at the overall-installation level: a plugin setup warning does not undo the already completed IDE setup.

## Installation flowchart

```mermaid
flowchart TD
    A["Start main installer"] --> B["Detect distribution and package manager"]
    B --> C["Download IDE 1.4.9"]
    C --> D["Verify SHA-256 and archive"]
    D --> E["Extract IDE source"]
    E --> F["Check/install Tcl and Tk packages"]
    F --> G["Build and install TclSignal"]
    G --> H["Repair Tcl package requirements"]
    H --> I["Test and apply Signal compatibility patch"]
    I --> J["Create IDE launcher and user link"]
    J --> K["Check/install SDCC"]
    K --> L["Add hardware plugin search path"]
    L --> M["Create STCGAL and serial-terminal plugins"]
    M --> N["Check xterm and standard stcgal"]
    N --> O["Report setup result"]
```

---

# 8. Tcl/Tk dependencies and Signal extension

The installer checks these Tcl packages and versions.

| Package | Requested version | Notes |
|---|---:|---|
| BWidget | 1.8 | Standard Tcl/Tk widget library |
| Itcl | 3.4 or later | Checker also handles common Itcl layouts used with Tcl 8.6+ |
| md5 | 2.0 | Tcl package library |
| Tk | 8.5 | GUI toolkit requirement expressed by the IDE |
| img::png | 1.3 or later | PNG image support |
| tdom | 0.8 | Tcl DOM/XML package |
| Signal | 1.4 | Compatibility package name provided after TclSignal installation |
| Tcl | 8.2 | Tcl runtime package requirement |

The package checker distinguishes a missing package from a package that is installed but cannot be loaded in the current session.

For example, a display-dependent package may fail to load when no graphical display is available.

## How the Signal extension is installed

The IDE requests a package named `Signal 1.4`.

The Tcl extension source used by the installer is the TclSignal repository:

https://github.com/wjoye/tclsignal.git

The installer does not assume that the Tcl headers and library files are in a fixed architecture-specific directory.

It reads Tcl's active configuration, discovers the current Tcl library path, and checks the upstream `configure --help` output before passing optional configure arguments.

The build log is saved below:

```text
~/.local/share/8051-install-helper/logs/
```

After installing the extension, the installer creates a `Signal1.4/pkgIndex.tcl` compatibility entry.

That entry maps the IDE's expected package name/version to the installed `tclsignal` package and provides `Signal 1.4` to the Tcl package system.

---

# 9. The Tcl signal compatibility patch

## The problem

The IDE registers operating-system signal handlers for `SIGINT` and `SIGTERM`.

Two Tcl extensions involved in the installation can both provide a Tcl command named `signal`, but their command syntax is different:

- Tclx uses the `signal trap` form.
- TclSignal/Signal uses the `signal add` form.

The command that Tcl actually resolves depends on which implementation was loaded into the interpreter.

A test such as `$::TCLX_AVAILABLE` only reports whether Tclx is available; it does not reliably establish which `signal` command implementation currently owns the command name.

Selecting syntax solely from that flag can therefore choose the wrong command form and cause an error during IDE startup.

## The supplied change

The patch replaces the Tclx-availability branch with a run-time test of the command syntax.

```diff
--- a/lib/main.tcl
+++ b/lib/main.tcl
@@ -787,10 +787,12 @@
        exit 1
    }

-   if {$::TCLX_AVAILABLE} {
+   # Tclx and Signal both define a "signal" command and whichever loads last wins,
+   # so choose the syntax by trying it, not by which library is supposed to be present.
+   if {[catch {
        signal trap SIGINT   {signal_handler SIGINT}
        signal trap SIGTERM  {signal_handler SIGTERM}
-   } else {
+   }]} {
        signal add SIGINT    {signal_handler SIGINT}
        signal add SIGTERM   {signal_handler SIGTERM}
    }
```

The installer applies the external patch file supplied at the prompt.

The default path shown by the installer is only a suggested location; the patch file must exist at the path entered by the user.

## Line-by-line explanation

The following code begins the test:

```tcl
if {[catch {
```

`catch` executes the enclosed Tcl script and returns a non-zero result when the script raises a Tcl error.

Here it is used as a capability test: try the Tclx-style syntax and detect whether the active `signal` command accepts it.

The following lines attempt to register the IDE's existing signal handler:

```tcl
    signal trap SIGINT {signal_handler SIGINT}
    signal trap SIGTERM {signal_handler SIGTERM}
```

These use the `trap` syntax for the two termination signals.

The closing braces end the script passed to `catch` and the condition:

```tcl
}]} {
```

If either registration raises an error, Tcl enters the fallback block.

The fallback is:

```tcl
    signal add SIGINT {signal_handler SIGINT}
    signal add SIGTERM {signal_handler SIGTERM}
```

This tries the alternative `add` syntax used by the Signal command implementation.

## Why this patch is needed

The corrected code chooses the syntax that the active Tcl command actually accepts, rather than inferring the command implementation from a package-presence flag.

That makes signal registration more resilient to the Tclx/Signal load-order situation described in the source comment.

The patch does not replace the IDE's signal handler or change what the handler does.

It changes how the handler is registered.

## How the installer applies and verifies it

`repair_ide()` performs these operations:

1. Prompts for the IDE source directory (default: `IDE_ROOT`).
2. Prompts for the `mcu8051ide-signal.patch` file (using `SIGNAL_PATCH` or a default example path as the initial suggestion).
3. Checks that `lib/main.tcl` and `lib/cli.tcl` exist and that the `patch` utility is available.
4. Makes timestamped backups of both Tcl files.
5. Corrects the `img::png` and `Itcl` package version requirements.
6. Checks whether the Signal patch is already applied.
7. If necessary, runs a dry-run with `patch --dry-run --batch --forward -p1` from the IDE source root.
8. Applies the patch only if the dry-run succeeds.
9. Verifies the package requirement changes and the presence of both `signal trap` and `signal add` registrations inside a `catch` block.

The patch check is idempotent: if the expected compatibility change is already present, the installer skips applying it again.

A failed dry-run prevents application of the Signal patch.

Backups are retained for inspection and recovery.

## Signal patch decision flow

```mermaid
flowchart TD
    A["IDE starts signal registration"] --> B["Try signal trap for SIGINT and SIGTERM"]
    B --> C{"Did both Tcl commands succeed?"}
    C -->|Yes| D["Keep Tclx trap registrations"]
    C -->|No| E["Try signal add for SIGINT and SIGTERM"]
    E --> F["Use the Signal command form"]
    D --> G["Continue IDE startup"]
    F --> G
```

---

# 10. IDE source-version corrections

The installer also adjusts two package-version requirements in the upstream source:

- `img::png` is normalised to `1.3-` in `lib/main.tcl`.
- `Itcl` is normalised to `3.4-` in both the main library-check list and the `package require` used by `lib/cli.tcl`.

A trailing hyphen in Tcl's package version requirement expresses a minimum-version constraint rather than requiring only one exact version.

This matters because the installer checks both the normal IDE startup path and the library-checking path.

Correcting only one of them can leave the other path rejecting an otherwise suitable installed package.

The repair function creates timestamped `.bak.<date>` copies before editing.

It normalises repeated trailing hyphens so that rerunning the repair does not keep changing the same lines.

---

# 11. Hardware plugin installation and discovery

The main installer generates two plugin files in:

```text
~/mcu8051ide-1.4.9/hwplugins/
    stcgal_flash.tcl
    serial_terminal.tcl
```

The generated STC programmer plugin declares version `1.3` and minimum IDE version `1.4`.

The serial terminal plugin declares version `1.0` and minimum IDE version `1.4`.

## Plugin file installation

Each plugin creation function writes to a temporary file in the destination directory.

If the existing file is byte-for-byte identical, the temporary file is deleted and the plugin is left untouched.

If a different file exists, it is renamed to a timestamped `.backup.<date>` file before the new plugin is moved into place.

This preserves earlier plugin versions.

## Why the plugin search path must be repaired

The upstream IDE hardware manager searches its configured plugin directories.

A plugin placed in `IDE_ROOT/hwplugins` will not be discovered unless that directory is part of the effective search list.

The installer function `repair_hwplugin_path()` checks:

```text
lib/rightpanel/hwmanager.tcl
```

It adds the relative path `../hwplugins` after the expected `/usr/local/share/mcu8051ide/hwplugins` entry.

It first makes a timestamped backup and checks whether the local path is already present.

If the source file has an unexpected layout, it stops instead of editing an unknown section.

## Additional loader-loop correction

During plugin discovery testing, another issue was identified.

The manager first builds a local list called `search_paths`, but the scan loop must iterate over that updated list.

The required form is:

```tcl
foreach dir $search_paths {
    # Search the directory for hardware plugin files.
}
```

If the loop instead uses the original `$PLUGIN_SEARCH_PATHS` variable, appending `../hwplugins` to `$search_paths` has no effect on the actual scan.

**Important:** The installer version documented here adds the path but does not automatically rewrite that `foreach` loop.

On a source tree where the old loop is still present, verify and change it to use `$search_paths` as a separate loader correction.

## Plugin setup sequence

`setup_hardware_plugins()` calls the path repair, serial plugin creation and STCGAL plugin setup.

`setup_stcgal_plugin()` creates the plugin, requests `xterm`, and checks/installs standard `stcgal`.

If `xterm` cannot be installed, the plugin file remains present but cannot start its flashing terminal until `xterm` is available.

If `stcgal` is not ready, the installer reports that the plugin has been installed but cannot yet flash.

---

# 12. STC programmer plugin: code and operation

The generated file is:

```text
hwplugins/stcgal_flash.tcl
```

It adds an **STC Programmer** panel to the IDE hardware pane.

Its main button opens the programming configuration window.

The plugin itself does not implement the STC bootloader protocol. It constructs command-line arguments and starts the external `stcgal` program.

## 12.1 Plugin metadata and entry point

The top of the plugin declares author metadata, plugin version and minimum IDE version.

Its `init` procedure builds the side-panel UI and connects the **Program chip...** button to the `flash` procedure.

The plugin also creates its header, author photo and clickable author links.

If a system browser cannot be launched, the link helper copies the URL to the clipboard and displays it.

## 12.2 Active project detection

When the user presses **Program chip...**, `flash()` first checks that an active MCU 8051 IDE project exists.

It obtains the active project object from:

```tcl
::X::actualProject
```

It reads:

- `-P_option_main_file` — the configured project main/source file.
- `-projectPath` — the project directory.

If the project's main-file setting is blank, the plugin asks the project object for its file list.

It skips the first two metadata records, then reads each file record's filename at index 0 and path at index 8.

Only `.c`, `.asm` and `.a51` files are considered source candidates.

- Exactly one matching source file: the plugin selects it automatically.
- No matching source files: it reports that it cannot identify a source file.
- More than one matching source file: it asks the user to configure the project's main file rather than guessing.

This avoids selecting an arbitrary file from a multi-source project.

## 12.3 HEX file resolution

The selected or configured source path is resolved relative to the project directory unless it is already absolute.

The plugin derives the Intel HEX filename by replacing the source extension with `.hex` in the same directory.

For example:

```text
Project source:  /home/user/8015Projects/LCDI2C/LCD_I2C.c
Expected HEX:    /home/user/8015Projects/LCDI2C/LCD_I2C.hex
```

The file must already exist.

If it does not, the plugin tells the user to compile the project first using F11.

It does not compile the project itself.

## 12.4 Finding the programmer

The plugin checks for the custom launcher first:

1. `~/.local/bin/stcgal-custom`
2. `stcgal-custom` found through the process `PATH`
3. `~/.local/bin/stcgal`
4. `stcgal` found through `PATH`

This makes the customised build the preferred choice while retaining the standard installation as a fallback.

It also checks for `xterm`, because the programmer is launched in a held-open terminal window so its progress and error messages remain visible.

## 12.5 Serial settings and confirmation window

Before starting a flash, `show_dialog()` presents the project name, HEX filename and selected programmer.

The dialog provides:

| Setting | Default | Purpose |
|---|---:|---|
| Serial port | `/dev/ttyUSB0` | Device connected to the STC board |
| Handshake baud (`-l`) | 2400 | Initial bootloader handshake speed |
| Transfer baud (`-b`) | 19200 | Data transfer speed |
| Parity | Default/protocol | Preserve protocol parity or select an available override |
| Stop bits | Default/protocol | Preserve the programmer default or select an available override |

The baud fields use drop-down suggestions but allow other numeric values.

The port list is refreshed from common serial device patterns:

- `ttyUSB`
- `ttyACM`
- `ttyAMA`
- `rfcomm`

The user can also type a device path.

The plugin runs the selected programmer's `--help` output through an option detector.

If it finds a parity or stop-bit option, the related control is enabled and the selection is included in the command.

If the selected standard programmer does not advertise an option, that control is disabled and the dialog warns that the setting will be ignored.

The customised `stcgal` version adds the `--parity` and `--stopbits` CLI options described later.

The plugin displays a live command preview as settings change.

It validates that the baud rates are positive whole numbers and checks that the selected serial device exists and is readable and writable.

The confirmation buttons are:

- **Yes - Program**
- **No - Cancel**

The dialog initially focuses No so that pressing Enter does not accidentally start programming.

The selected settings are saved in:

```text
~/.config/mcu8051ide/stcgal_flash.conf
```

They are loaded the next time the dialog opens.

## 12.6 Starting the flash

After confirmation, the plugin constructs the argument list and starts the selected programmer using:

```bash
xterm -hold -e stcgal-program [options] project.hex
```

The actual executable is whichever launcher was found (custom first, standard second).

The held-open xterm displays the programmer session.

The plugin reports errors if xterm or the programmer executable cannot be found or the process cannot be started.

## STC programmer installation and recovery flowchart

```mermaid
flowchart TD
    A["Check stcgal command"] --> B{"Found on PATH?"}

    B -->|Yes| H["Run stcgal -V"]
    B -->|No| C["Read pipx environment"]

    C --> C1{"pipx available?"}
    C1 -->|No| ERR1["Error: pipx not installed"]
    C1 -->|Yes| D["Try pipx expose stcgal"]

    D --> E{"Command restored?"}
    E -->|Yes| H
    E -->|No| F["Check venvs/stcgal/bin/stcgal"]

    F --> G{"Executable exists and link can be made?"}
    G -->|Yes| H
    G -->|No| I["Install stcgal[usb] with pipx"]

    I --> I1{"Install succeeded?"}
    I1 -->|No| ERR2["Error: Installation failed"]
    I1 -->|Yes| J["Restore or check command"]

    J --> J1{"Command accessible?"}
    J1 -->|No| ERR3["Error: PATH or symlink failure"]
    J1 -->|Yes| H

    H --> H1{"Exit code 0?"}
    H1 -->|Yes| K["Report verified executable"]
    H1 -->|No| ERR4["Error: stcgal broken or missing dependencies"]
```

---

# 13. Serial terminal plugin: code and operation

The serial terminal is a separate plugin.

It is useful for examining UART output from a development board, sending test commands and checking serial wiring.

It does not interact with project HEX files or the STC programming bootloader.

Its panel opens a terminal window with the following features:

- Automatic detection of common serial devices (`/dev/ttyUSB*`, `/dev/ttyACM*`, `/dev/ttyAMA*` and `/dev/rfcomm*`), plus a Refresh button.
- Editable baud rate with common values from 300 through 230400.
- Selectable data bits (5, 6, 7 or 8), parity (none/even/odd) and stop bits (1 or 2).
- DTR and RTS controls.
- Display of received data as ASCII text or hexadecimal bytes.
- Sending data as ASCII or hex, with no line ending, CR, LF or CRLF.
- A receive/transmit log with Clear and Save log functions.

## How its code works

`open_port()` validates the baud rate, opens the selected serial device for read/write, and configures the Tcl channel with the selected serial mode.

It registers `on_readable()` through Tcl's `fileevent` mechanism so data is processed when the port becomes readable, rather than continuously blocking the GUI.

`on_readable()` reads incoming bytes and appends either their text representation or a hexadecimal representation to the log.

`send_data()` validates hexadecimal input when hex mode is selected, converts ASCII to UTF-8 when text mode is selected, adds the selected line ending and writes the bytes to the open channel.

The DTR/RTS controls are applied using the channel's tty-control configuration.

A periodic `after` callback reads port status information and updates the window.

Closing the port removes the file event and cancels the scheduled status poll.

The plugin exposes the required IDE lifecycle procedures:

- `dispose`
- `restore_session`
- `save_session`
- `is_busy`

These allow the hardware manager to manage the plugin consistently.

---

# 14. STCGAL installation and recovery

## Standard STCGAL installation

The standard installer uses `ensure_pipx()` and `ensure_stcgal()`.

The recovery sequence is:

1. Check whether `pipx` is installed; install it from the supported distribution repositories if missing.
2. Enable the user's `~/.local/bin` in the current installer session and run `pipx ensurepath` when possible.
3. Look for the standard `stcgal` command.
4. If the command is missing, ask pipx for the configured `PIPX_HOME` and `PIPX_BIN_DIR`, then try `pipx expose stcgal` to restore the application link.
5. If necessary, check the executable inside the existing pipx virtual environment and create a missing user command link when the destination is free.
6. Only if no usable existing command can be recovered, run `pipx install 'stcgal[usb]'`.
7. Run `stcgal -V` to verify the command.

This recovery sequence is important when pipx reports that `stcgal` is already installed but the command is not on `PATH`.

It attempts to restore the exposure/link instead of repeatedly trying to install a package whose virtual environment already exists.

## Existing-installation flowchart

```mermaid
flowchart TD
    A["Check stcgal command"] --> B{"Found on PATH?"}

    B -->|Yes| H["Run stcgal -V"]
    B -->|No| C["Read pipx environment"]

    C --> D["Try pipx expose stcgal"]
    D --> E{"Command restored?"}

    E -->|Yes| H
    E -->|No| F["Check venvs/stcgal/bin/stcgal"]

    F --> G{"Executable exists and link can be made?"}

    G -->|Yes| H
    G -->|No| I["Install stcgal[usb] with pipx"]

    I --> J["Restore/check command"]
    J --> H

    H --> K["Report verified executable"]
```

---

# 15. STCGAL customisation manager

`stcgal_menu_manager.sh` is deliberately kept separate from the main installer.

The main installer launches it from the same directory.

It discovers the installed standard `stcgal` executable, follows its Python shebang where possible, identifies the interpreter that can import `stcgal`, and asks Python's import machinery for the actual package directory.

This supports different Python minor versions and `lib`/`lib64` layouts.

At startup it requires a usable standard STCGAL installation because it needs that installation to locate the matching Python environment and package source.

If the standard command or pipx environment cannot be found, it tells the user to run the main installer first.

## Manager menu

| Option | Operation | Output or effect |
|---:|---|---|
| 1 | Run all diagnostic reports | Creates nine diagnostic text files |
| 2 | Apply code patch | Adds or verifies custom parity and stop-bit support; report is written to `verifyPatch.txt` |
| 3 | Create custom launcher | Writes `~/.local/bin/stcgal-custom` with the discovered Python interpreter in its shebang |
| 4 | Test both installations | Tests custom version/options, standard version and custom package import location; writes `Test_Installations.txt` |
| 5 | Restore original backup | Restores the latest saved `protocols.py` and `frontend.py` backups after confirmation |
| 6 | Clean up all generated `.txt` logs | Removes the manager's tracked reports and test/patch output files |
| 0 | Exit | Closes the manager |

## Nine diagnostic reports

| Report | What it examines |
|---|---|
| `stcgal_info.txt` | Executable path, version, command help, pipx list and detected serial devices |
| `stcgal_source_info.txt` | Python package location and serial implementation references |
| `Protocols.txt` | Base protocol settings, serial initialisation, parity assignments and frontend arguments |
| `stcgal_protocol_details.txt` | Parity changes, protocol construction, connection and disconnection methods |
| `Protocols_detection.txt` | Protocol-specific parity changes and automatic protocol detection |
| `Auto_Detection.txt` | Automatic protocol handover and programmer run sequence |
| `Package_Structure.txt` | Source/custom directories, Python/PySerial versions and installed command entry point |
| `Entrypoints.txt` | Launcher script, package files, Python console-script entry points and package startup file |
| `Argument.pass.txt` | Serial initialisation, parity assignments, frontend arguments and protocol inheritance |

The report files are written in the manager's current working directory.

The manager also tracks `verifyPatch.txt` and `Test_Installations.txt` for cleanup.

## Custom package directory prerequisite

The patch operation works on this directory:

```text
~/stcgal-custom/stcgal/
    protocols.py
    frontend.py
    ...
```

The current manager expects this custom package source tree to exist already; it does not create or populate the initial copy from the pipx package.

Before selecting menu option 2 for the first time, ensure the custom source has been copied into that location.

Do not patch the pipx-managed package in place.

The design keeps the customised Python source separate from the standard pipx environment.

## Manager operation flowchart

```mermaid
flowchart TD
    A["Start STCGAL manager"] --> B["Discover standard stcgal installation"]
    B --> C{"Standard installation usable?"}

    C -->|No| D["Report missing installation"]
    C -->|Yes| E["Discover Python interpreter and package path"]

    E --> F["Display manager menu"]
    F --> G{"Select operation"}

    G -->|1| H["Generate nine diagnostic reports"]
    G -->|2| I["Verify/apply custom source patch"]
    G -->|3| J["Create custom launcher"]
    G -->|4| K["Test standard and custom installations"]
    G -->|5| L["Restore original source backups"]
    G -->|6| M["Clean generated reports"]
    G -->|0| N["Exit manager"]

    H --> F
    I --> F
    J --> F
    K --> F
    L --> F
    M --> F
```

---

# 16. How the custom parity and stop-bit patch works

## Why the custom patch exists

The standard STCGAL protocol code selects serial parity as part of its protocol negotiation.

In the customisation work, the requirement was to allow an operator to override the protocol-selected parity and choose a stop-bit count while keeping the original protocol behaviour as the default.

This is useful when a particular STC device, USB-to-serial bridge or serial setup requires settings that differ from the defaults selected by the detected STC protocol.

It is not a universal guarantee that every STC chip or adapter accepts every combination.

`protocol` remains the default parity mode and one stop bit remains the default.

## Files modified

The manager changes only the custom package source files:

```text
~/stcgal-custom/stcgal/protocols.py
~/stcgal-custom/stcgal/frontend.py
```

The standard pipx-managed package is left as the standard reference installation.

## Changes in `protocols.py`

### 1. Add persistent per-protocol settings

The patch adds:

- `parity_override`
- `stopbits`

`None` for `parity_override` means do not override; use the protocol's parity.

Stop bits default to PySerial's one-stop-bit constant.

### 2. Add `configure_serial(parity, stopbits)`

This method validates the textual choices and maps them to PySerial constants.

| CLI choice | PySerial setting |
|---|---|
| `protocol` | `None` (retain protocol-selected parity) |
| `none` | `serial.PARITY_NONE` |
| `even` | `serial.PARITY_EVEN` |
| `odd` | `serial.PARITY_ODD` |
| `mark` | `serial.PARITY_MARK` |
| `space` | `serial.PARITY_SPACE` |
| Stop bits `1` | `serial.STOPBITS_ONE` |
| Stop bits `1.5` | `serial.STOPBITS_ONE_POINT_FIVE` |
| Stop bits `2` | `serial.STOPBITS_TWO` |

Invalid strings raise `ValueError` instead of being passed silently to PySerial.

### 3. Centralise parity selection in `set_parity()`

When the setting is `protocol`, the method applies the parity requested by the active protocol.

When a manual override is selected, it applies that override instead.

### 4. Apply settings when the serial port is created

The `serial.Serial(...)` call receives the selected parity and stop-bit values.

The patch also replaces direct protocol parity assignments with `set_parity()`, including the protocol's even-parity acknowledgement/re-acknowledgement paths.

This is important: changing only the initial serial-port setup would not be enough if later protocol code changed parity again.

## Changes in `frontend.py`

### 1. Pass settings into the active protocol

Once the frontend has created its protocol object and set its debug option, it calls:

```python
self.protocol.configure_serial(opts.parity, opts.stopbits)
```

### 2. Add command-line arguments

The frontend adds:

```text
--parity {protocol,none,even,odd,mark,space}
--stopbits {1,1.5,2}
```

The defaults are:

```text
--parity protocol
--stopbits 1
```

This preserves the original protocol-selected parity and one stop bit.

The existing handshake (`-l`) and transfer baud (`-b`) parameters remain available.

## How the patcher protects the source

The patcher does not blindly run a sequence of text replacements.

It uses exact old/new code blocks and checks the match state for every change.

**Original state:**

- Each original block is present exactly once.
- Its patched form is absent.

**Patched state:**

- Each original block is absent.
- Its patched form is present exactly once.

**Unexpected/mixed state:**

- A block is missing, duplicated or partly patched.
- The operation stops without changing either source file.

If every change is already patched, the manager reports that no backup or source modification is necessary and runs Python syntax checks.

If every change is in the original state, it builds both updated files in memory, creates timestamped backups of both originals, writes the new files and compiles both with `py_compile`.

If the write or syntax check fails, the manager restores the original files from the backups.

This avoids leaving `protocols.py` and `frontend.py` in different patch states.

## Custom patch flowchart

```mermaid
flowchart TD
    A["Select Apply code patch"] --> B["Check custom package and Python"]
    B --> C["Read protocols.py and frontend.py"]
    C --> D["Compare every original and patched code block"]

    D --> E{"All already patched?"}
    E -->|Yes| F["Run Python syntax checks"]
    E -->|No| G{"All blocks exactly original?"}

    G -->|No| H["Stop: mixed or unexpected state; write nothing"]
    G -->|Yes| I["Build both updated files in memory"]

    I --> J["Back up both original files"]
    J --> K["Write both patched files"]
    K --> L["Compile both with py_compile"]

    L --> M{"Both compile?"}
    M -->|Yes| N["Report patch successful"]
    M -->|No| O["Restore both backups"]
```

## Creating and testing the custom launcher

The manager creates:

```text
~/.local/bin/stcgal-custom
```

Its shebang is the Python interpreter discovered from the standard installation.

The launcher inserts `~/stcgal-custom` at the front of `sys.path` before importing `stcgal.frontend.cli`.

This ensures the custom package is imported before the pipx-installed standard package.

Menu option 4 runs:

- The custom launcher's version and help checks.
- The standard launcher's version.
- The paths of the custom Python package and `protocols.py`.

These checks confirm which package is imported; they do not replace a real hardware programming test.

---

# 17. SDCC setup

MCU 8051 IDE does not contain its own C compiler.

It invokes SDCC (Small Device C Compiler).

The installer checks for the `sdcc` command and installs the distribution package if it is absent.

It adds the directory containing the resolved SDCC executable to the current process `PATH`.

If the directory is not already recorded and the user's home directory is writable, it appends a PATH line to `~/.profile` so future login shells can find SDCC.

Check manually with:

```bash
sdcc --version
```

For 8051 C projects, ensure the compiler build includes the MCS-51 (`mcs51`) target.

The starter-project guide explains a first compile, HEX output and simulator use.

---

# 18. Package conversion utility

Main-menu option 6 runs the retained Alien conversion helper.

It checks for:

- `alien`
- `dpkg-deb`
- `rpmbuild`

It offers distribution packages when needed.

It accepts a `.deb` or `.rpm` input and converts to the other format.

The user can choose:

- Whether to generate only an Alien build tree or build the complete package.
- Whether to include maintainer scripts.
- Which target architecture to use.

Output and the conversion log are stored under the configured output directory (default `8051_IDE`).

Package conversion is separate from installing or configuring MCU 8051 IDE.

---

# 19. Troubleshooting

| Symptom | Checks and corrective action |
|---|---|
| `mcu8051ide` command not found | Check that `~/.local/bin` is on `PATH`; use main-menu option 4 to check/repair the symbolic link. |
| IDE launcher exists but IDE does not start | Check `tclsh`, Tcl/Tk package checks, Signal package loading and the Signal patch. Run Tcl submenu option 4, then option 6. |
| `Signal 1.4` cannot be loaded | Run Tcl submenu option 3; inspect the build log under `~/.local/share/8051-install-helper/logs/`; verify the package index in the active Tcl library directory. |
| Signal patch dry-run fails | Check that the patch file is the correct version for IDE 1.4.9 and that the selected source directory is the correct IDE root. The patch must apply from that root with `-p1`. |
| `img::png` or `Itcl` version check fails | Run Tcl submenu option 6 and inspect the timestamped `.bak.*` files if verification reports an unexpected source layout. |
| A hardware plugin file exists but is not visible | Check `hwmanager.tcl` includes `../hwplugins` and that the plugin search loop iterates over the effective `search_paths` variable. Restart the IDE after changing plugin discovery code. |
| STCGAL says installed but command is missing | Use main-menu option 7, then option 1 or 2. The installer tries `pipx expose stcgal` and a missing-link repair before reinstalling. |
| `stcgal` cannot open the serial port | Check the selected device path, USB adapter, permissions/group membership, cable and board power. |
| STCGAL plugin says HEX file not found | Compile the active IDE project first and confirm the project's configured main file points to the source that produced the HEX file. |
| STCGAL plugin reports multiple source files | Set the correct Project main file in the IDE project settings; the plugin deliberately refuses to guess. |
| Custom parity/stop controls are disabled | The selected `stcgal` executable does not advertise the options. Use the custom launcher after applying the custom package patch and creating its launcher. |
| Custom manager reports mixed patch state | Do not force replacements. Inspect `protocols.py` and `frontend.py` against their timestamped backups and resolve the partial modification before retrying. |
| `xterm` is missing | Install `xterm` using the distribution package manager or rerun hardware-plugin setup. The plugin uses `xterm -hold -e` for visible programmer output. |
| SDCC is not found | Run main-menu option 3 or Tcl submenu option 7, then open a new login shell if `~/.profile` was updated. |

## Recovery and safety notes

- Do not delete timestamped `.backup.*` or `.bak.*` files until the updated IDE/plugins have been tested.
- The standard STCGAL package is managed by pipx. Avoid editing its installed package files directly; the custom source tree exists so the standard installation remains available for comparison and recovery.
- The custom patcher is designed to stop on a mixed or unexpected source state. Do not bypass those checks with global search-and-replace commands.
- A successful `--version`, `--help` or Python compile check does not prove that a particular chip can be programmed. Confirm the hardware using the correct board-specific procedure.
- Compile the IDE project again whenever its source changes; the programmer plugin uses the existing `.hex` file and does not rebuild it.

---

# 20. Flowcharts

The following Mermaid flowcharts are included in the relevant sections above:

1. Complete IDE installation.
2. Tcl Signal registration and compatibility.
3. STCGAL programmer detection and recovery.
4. Existing STCGAL installation recovery.
5. STCGAL manager operation.
6. Custom parity and stop-bit patching.

All diagrams use quoted node labels to avoid Mermaid parsing problems when labels contain special characters, command-line options or square brackets.

They are intended for Markdown viewers that support Mermaid, including GitHub.

---

# 21. Version and maintenance notes

This README describes the script behaviour in the accompanying:

```text
8051Install_mk3_1_14.sh
stcgal_menu_manager.sh
```

The installer filename identifies the script revision, while the reported installer release is 3.1.0.

The STCGAL custom patch currently targets the source patterns in the installed `stcgal` package.

A future upstream release may change those patterns.

If the manager reports an unexpected or mixed patch state, stop and inspect the source rather than assuming the old patch still applies.

The project starter guide is kept separately at:

```text
docs/StarterProjects.md
```

This keeps the installer and IDE maintenance instructions distinct from the 8051 programming examples.

---

# A Final Word

This project started with a simple idea: take an excellent 8051 development environment and make it easier for people to install, maintain and use with real hardware.

The result is more than an installer.

It brings together IDE compatibility improvements, compiler configuration, hardware programming, serial communications, Python package management and practical learning resources.

I hope it proves useful to students, hobbyists, educators and developers alike.

**Thank you for taking the time to explore the project.**

**MD Harrington**

*Bexleyheath, Kent, United Kingdom*

**Enjoy, Merry Christmas, and happy developing!**
