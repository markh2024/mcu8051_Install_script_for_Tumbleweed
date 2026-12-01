# MCU 8051 IDE on openSUSE Tumbleweed

A practical guide for installer release **3.0.9** and installing/configuring **MCU 8051 IDE 1.4.9**
on openSUSE Tumbleweed and Debian-family systems. The Bash installer can
download and extract the official SourceForge source archive, install or
check Tcl/Tk dependencies, build TclSignal, apply the Tcl package-version
compatibility corrections, test and apply the Tclx/Signal compatibility
patch, create the launcher/symbolic link, and check SDCC.

The utility also retains its RPM/DEB package-conversion functions using
`alien`.

> **Important:** the installer prepares the source installation and its
> runtime dependencies. It does not claim to compile MCU 8051 IDE into a
> native binary; the IDE is launched through its Tcl entry point and the
> source tree's `mcu8051ide` launcher.

## Contents

-   [What this project fixes](#what-this-project-fixes)
-   [Repository contents](#repository-contents)
-   [Requirements](#requirements)
-   [Preparing openSUSE](#preparing-opensuse)
-   [Obtaining MCU 8051 IDE](#obtaining-mcu-8051-ide)
-   [Installing Tcl/Tk dependencies](#installing-tcltk-dependencies)
-   [Building and installing
    TclSignal](#building-and-installing-tclsignal)
-   [Repairing the MCU 8051 IDE source
    tree](#repairing-the-mcu-8051-ide-source-tree)
-   [Signal compatibility patch: reason and
    explanation](#signal-compatibility-patch-reason-and-explanation)
-   [How the patch was created](#how-the-patch-was-created)
-   [Applying and testing the patch
    manually](#applying-and-testing-the-patch-manually)
-   [Installer flow chart](#installer-flow-chart)
-   [Complete script explanation](#complete-script-explanation)
-   [Running the utility](#running-the-utility)
-   [Troubleshooting](#troubleshooting)
-   [Author links](#author-links)

## What this project fixes

The setup addresses three specific issues encountered when preparing MCU
8051 IDE 1.4.9 on openSUSE Tumbleweed.

### 1. TclSignal must be built from the correct repository

The Tcl Signal extension used here is obtained from:

-   <https://github.com/wjoye/tclsignal.git>

The installer clones this repository, configures it against the
installed Tcl development files, compiles it, and installs it. It then
creates a Tcl package alias named `Signal 1.4`, because MCU 8051 IDE
requests that package name while the extension's actual package is
`tclsignal`.

### 2. Tcl package version requirements need adjusting

The IDE 1.4.9 source has two separate version checks. The startup code
uses `package require`, while `--check-libraries` reads its expected
versions from the `LIBRARIES_TO_LOAD` list in `lib/main.tcl`. Updating
only the startup requirements is insufficient: the library checker
would continue to request the original versions and report failures.

The installer therefore updates both places. The two startup requirement
corrections are:

``` bash
sed -i 's/package require img::png 1\.3/package require img::png 1.3-/' lib/main.tcl
sed -i 's/package require Itcl 3\.4/package require Itcl 3.4-/' lib/cli.tcl
```

The trailing hyphen is intentional Tcl package-version syntax: it
accepts the specified version and compatible later versions. For example,
this permits the installed Itcl 4.3.7 and img::png 2.1.0 packages to
satisfy the IDE's older minimum requirements of 3.4 and 1.3.

The installer also changes the corresponding entries in
`LIBRARIES_TO_LOAD` from `{Itcl 3.4}` and `{img::png 1.3}` to
`{Itcl 3.4-}` and `{img::png 1.3-}`. This is the crucial correction for
`./mcu8051ide --check-libraries`. The repair is idempotent and normalises
the suffix to exactly one hyphen. Timestamped backups are made before
source files are changed.

### 3. Tclx and Signal can provide incompatible `signal` commands

Both optional libraries can define a Tcl command called `signal`. The
command that is available at runtime depends on which package was loaded
last. The IDE's original logic selects a command syntax based on whether
Tclx was detected, but that does not guarantee that Tclx still owns the
`signal` command.

The patch makes the code try Tclx's `signal trap` form. If that form
raises a Tcl error, it falls back to Signal's `signal add` form.

This tests the command syntax actually available at runtime instead of
relying on the library-presence flag.

## Repository contents

Keep the installer, Signal patch and documentation together where
convenient:

``` text
8051Install/
├── 8051Install.sh
├── mcu8051ide-signal.patch
├── README.md
└── REPORT.md
```

The repair menu asks for the Signal patch path. The default path is the
previously used location under `$HOME/tmp/TestingCode/`, but you can enter
another existing patch path at the prompt.

## Requirements

The documented target is **openSUSE Tumbleweed**, using `zypper`.

The installer uses or checks for:

-   Bash
-   `sudo`
-   `zypper`
-   Tcl (`tclsh`) and Tk
-   Git
-   GCC and Make
-   Autoconf and Automake
-   Tcl development files (`tcl-devel`)
-   `patch`
-   `sed`, `grep`, `realpath`, and standard shell utilities

The dependency menu can install several of the Tcl/Tk packages and build
tools. Install `patch` if it is not already available:

``` bash
sudo zypper install patch
```

The script may request administrator privileges for package
installation, system library installation, and creation of the optional
`/usr/bin/tclsh8.5` symlink.

## Preparing openSUSE

Refresh package metadata and install the basic tools:

``` bash
sudo zypper refresh
sudo zypper install bash git gcc make autoconf automake tcl tk tcl-devel patch
```

The script can also attempt to install its build tools when the Signal
build option is selected. Installing them beforehand makes the
preparation step explicit.

Make the installer executable:

``` bash
chmod +x 8051Install.sh
```

Run it as your normal user, not as root:

``` bash
./8051Install.sh
```

The script invokes `sudo` only for operations that need elevated
privileges. Running the entire script as root is not recommended because
its output directory and other user-created files could then acquire
root ownership.

## Obtaining MCU 8051 IDE

The installer downloads the official MCU 8051 IDE 1.4.9 source archive
from SourceForge using this project download endpoint:

```text
https://downloads.sourceforge.net/project/mcu8051ide/mcu8051ide/1.4.9/mcu8051ide-1.4.9.tar.gz
```

It verifies the archive checksum before extracting the source tree. The
default installation directory is:

``` text
$HOME/mcu8051ide-1.4.9/
```

The expected layout includes:

``` text
mcu8051ide-1.4.9/
└── lib/
    ├── main.tcl
    └── cli.tcl
```

If your source tree is elsewhere, the repair option asks for its
location. Enter the directory containing `lib/`, not the `lib/`
directory itself.

The installer prepares the source tree and creates the launcher used to
start the Tcl application. It does not compile MCU 8051 IDE into a native
binary. The IDE is launched from its source tree using `tclsh` and
`lib/main.tcl`.

## Installing Tcl/Tk dependencies

Start `8051Install.sh`. Main-menu option **2 — Tcl/Tk package and Signal
maintenance** opens the maintenance submenu. Its relevant actions are:

-   **2:** Install missing standard Tcl/Tk packages.
-   **3:** Build/install the Signal Tcl extension.
-   **4:** Check Tcl/Tk packages.
-   **6:** Apply Tcl version fixes and test/apply the Signal patch.

Main-menu option **1** runs the complete first-install workflow.

The package check tests the package names and minimum versions listed in
the script:

| Tcl package | Minimum version checked | openSUSE package / source |
|---|---:|---|
| `BWidget` | `1.8` | `bwidget` |
| `Itcl` | `3.4-` | `itcl` |
| `md5` | `2.0` | `tcllib` |
| `Tk` | `8.5` | `tk` |
| `img::png` | `1.3-` | `tkimg` |
| `tdom` | `0.8` | `tdom` |
| `Signal` | `1.4` | Built from TclSignal source |
| `Tcl` | `8.2` | `tcl` |

The Tcl package checker runs `package require` for each entry. Some
Tk-based packages cannot fully load in a terminal session without an X
display. The script therefore treats a package as installed when Tcl
reports a display-related loading error but the package index lists an
installed version.

For Itcl on Tcl 8.6 or later, the checker also tries
`package require Itcl` without a version if the version-constrained
request fails. This follows the compatibility workaround described in
the script.

The checker is a practical dependency check, not a guarantee that every
GUI component will work in every desktop session. The final confirmation
is to launch and exercise the IDE in the intended graphical environment.

## Building and installing TclSignal

In the Tcl/Tk dependency menu choose:

**Build and install missing 'Signal' (tclsignal) from
github.com/wjoye/tclsignal**

The script performs these steps:

1.  Installs the build prerequisites with `zypper`: `gcc`, `make`,
    `autoconf`, `automake`, `tcl-devel`, and `git`.

2.  Detects a Tcl library directory from Tcl's `auto_path`, preferring
    `/usr/lib64` and then `/usr/lib`.

3.  Creates a temporary build directory under `/tmp`.

4.  Clones the upstream repository:

    ``` bash
    git clone --depth 1 https://github.com/wjoye/tclsignal.git
    ```

5.  Looks for `tclConfig.sh` in common openSUSE Tcl locations and, if
    found, passes its directory to `configure`.

6.  Configures with `/usr` as the installation prefix and the detected
    Tcl library directory as the library destination.

7.  Runs `make` and `sudo make install`.

8.  Removes the temporary checkout after the build attempt.

9.  Creates a `Signal1.4/pkgIndex.tcl` package alias so that
    `package require Signal 1.4` loads `tclsignal` and provides the
    expected `Signal 1.4` package name.

10. Tests the alias with `tclsh`.

The build output is captured in a temporary log. If configuration,
compilation, or installation fails, the script prints the last 25 lines
to help diagnose the problem.

If Tcl cannot find the installed package, the script prints Tcl's
`auto_path` and suggests using `TCLLIBPATH` to include the detected
library directory. For example:

``` bash
TCLLIBPATH="/usr/lib64" your-ide-launch-command
```

Use the actual directory reported by the script on your machine.

## Repairing the MCU 8051 IDE source tree

From the main menu, option **1** runs the complete guided installation:
SourceForge download/extraction, Tcl/Tk package installation, TclSignal
build, source compatibility repairs, Signal patch, launcher/symbolic link,
and SDCC setup. The Tcl/Tk maintenance submenu also provides a separate
**Apply Tcl version fixes and test/apply Signal patch** operation (option
6) for an existing installation.

The repair operation asks for the MCU 8051 IDE source directory. The
default is:

``` text
$HOME/mcu8051ide-1.4.9
```

Before editing, it verifies:

-   The selected directory exists.
-   `lib/main.tcl` exists.
-   `lib/cli.tcl` exists.
-   The Signal patch path supplied at the prompt exists.
-   The `patch` command is installed (the installer can offer to install
    it when missing).

It then creates timestamped copies of the two Tcl files, for example:

``` text
lib/main.tcl.bak.20261129-183000
lib/cli.tcl.bak.20261129-183000
```

The four version corrections cover both runtime package loading and
the library checker's `LIBRARIES_TO_LOAD` list:

-   `lib/main.tcl`: `package require img::png 1.3-`
-   `lib/cli.tcl`: `package require Itcl 3.4-`
-   `lib/main.tcl`: `{img::png 1.3-}` in `LIBRARIES_TO_LOAD`
-   `lib/main.tcl`: `{Itcl 3.4-}` in `LIBRARIES_TO_LOAD`

Already-correct entries are left alone. The installer also avoids
creating a double-hyphen suffix. If an expected source entry cannot be
found, it stops rather than guessing at a different source layout.

Next it checks whether the Signal compatibility patch appears to have
been applied already. If not, it performs a dry run and applies the
patch only if the dry run succeeds.

The patch and source-tree repair are intended for the expected MCU 8051
IDE 1.4.9 source layout. Review any patch failure rather than forcing it
onto a different version.

## Signal compatibility patch: reason and explanation

### The underlying problem

The IDE supports Tclx and Signal as optional libraries. Both libraries
can define a command named `signal`.

The original code uses the Tclx availability variable to choose the
command syntax:

``` tcl
if {$::TCLX_AVAILABLE} {
    signal trap SIGINT  {signal_handler SIGINT}
    signal trap SIGTERM {signal_handler SIGTERM}
} else {
    signal add SIGINT   {signal_handler SIGINT}
    signal add SIGTERM  {signal_handler SIGTERM}
}
```

This assumes that if Tclx was loaded, the `signal` command still refers
to Tclx's implementation.

That assumption can be wrong. If Signal loads after Tclx, Signal's
command can replace Tclx's command. The variable `$::TCLX_AVAILABLE` may
still be true, but the active command may understand `signal add` rather
than `signal trap`.

The result is a mismatch between the syntax selected by the IDE and the
implementation of the command currently installed in the Tcl
interpreter.

### What the patch changes

The patch replaces the library-presence branch with a runtime attempt:

``` tcl
# Tclx and Signal both define a "signal" command and whichever loads last wins,
# so choose the syntax by trying it, not by which library is supposed to be present.
if {[catch {
    signal trap SIGINT  {signal_handler SIGINT}
    signal trap SIGTERM {signal_handler SIGTERM}
}]} {
    signal add SIGINT   {signal_handler SIGINT}
    signal add SIGTERM  {signal_handler SIGTERM}
}
```

Explanation:

-   `signal trap ...` tries the Tclx command form for `SIGINT` and
    `SIGTERM`.
-   Tcl's `catch` executes the enclosed script and returns a non-zero
    result if it raises an error.
-   If the Tclx form fails, the `if` body runs.
-   The fallback uses Signal's `signal add` syntax for the same two
    signals.
-   If the first form succeeds, the fallback is skipped.

The change is deliberately based on whether the command syntax works,
rather than on a flag that only records whether a library was loaded.

This is a compatibility fallback for the specific command-name collision
described above. It does not change how the signal handler itself is
implemented.

## How the patch was created

A patch records the difference between an original file and a modified
file. It is preferable to documenting manual edits alone because it can
be reviewed, tested, version-controlled, and applied consistently.

### 1. Preserve an original source tree

Keep an untouched copy of the MCU 8051 IDE source tree. For example:

``` bash
cp -a mcu8051ide-1.4.9 mcu8051ide-1.4.9-original
cp -a mcu8051ide-1.4.9 mcu8051ide-1.4.9-patched
```

Use the original tree as the reference and make the change in the
working copy.

### 2. Edit the target code

Edit `lib/main.tcl` in the working copy and replace the original
`$::TCLX_AVAILABLE` conditional with the `catch`-based code shown above.

Make sure the surrounding braces and indentation remain valid Tcl.

### 3. Generate a unified diff

From the parent directory containing both trees, generate a patch with
paths that can be applied using `-p1`:

``` bash
diff -u \
  --label a/lib/main.tcl \
  mcu8051ide-1.4.9-original/lib/main.tcl \
  --label b/lib/main.tcl \
  mcu8051ide-1.4.9-patched/lib/main.tcl \
  > mcu8051ide-signal.patch
```

The resulting patch has headers similar to:

``` diff
--- a/lib/main.tcl
+++ b/lib/main.tcl
```

The `a/` and `b/` prefixes are important. When `patch -p1` is used, it
strips the first path component and applies the change to
`lib/main.tcl`.

### 4. Review the patch

Read the generated file:

``` bash
cat mcu8051ide-signal.patch
```

Check that it changes only the intended signal-registration logic in
`lib/main.tcl`.

The patch included in this repository is the reviewed change for the
Tclx/Signal command conflict.

## Applying and testing the patch manually

All patch commands must be run from the **root of the MCU 8051 IDE
source tree**, where the `lib` directory is present.

For the default source location:

``` bash
cd "$HOME/mcu8051ide-1.4.9"
```

Keep the patch file somewhere accessible, such as beside the installer.
Set its path:

``` bash
PATCH_FILE="/path/to/mcu8051ide-signal.patch"
```

Replace `/path/to/` with the real path to the downloaded patch.

### 1. Check the source and patch

Confirm that the target file exists:

``` bash
test -f lib/main.tcl && echo "Found lib/main.tcl"
```

Confirm that the patch file exists:

``` bash
test -f "$PATCH_FILE" && echo "Found patch file"
```

### 2. Run the dry run first

``` bash
patch --dry-run -p1 < "$PATCH_FILE"
```

A successful dry run means the patch utility can find the expected
context and believes it can apply the change. A dry run does not modify
the source file.

Do not proceed if the dry run reports a failed hunk, reversed patch, or
unexpected file path. Check that you are in the source root and that the
source version matches the patch.

### 3. Back up the target file

``` bash
cp -a lib/main.tcl "lib/main.tcl.bak.$(date +%Y%m%d-%H%M%S)"
```

### 4. Apply the patch

Only after the dry run succeeds:

``` bash
patch -p1 < "$PATCH_FILE"
```

### 5. Inspect the changed code

``` bash
grep -n -A12 -B5 'choose the syntax by trying it' lib/main.tcl
```

You should see the `catch` attempt and the `signal add` fallback.

You can also inspect the full diff against a saved original:

``` bash
diff -u lib/main.tcl.bak.* lib/main.tcl
```

If multiple timestamped backups exist, specify the exact backup filename
rather than using a wildcard.

### 6. Check whether the patch is already applied

A second application should not be forced. Check for the new code:

``` bash
grep -n 'choose the syntax by trying it' lib/main.tcl
grep -n 'signal add SIGINT' lib/main.tcl
```

If the new code is present, treat the patch as already applied. If
`patch` reports that the patch appears to be reversed or already
applied, stop and inspect the file; do not use force options to make it
continue.

### 7. Test the IDE

After the dependency installation and source repairs:

1.  Follow the MCU 8051 IDE distribution's build/install instructions.
2.  Launch the IDE from the graphical desktop.
3.  Confirm that the Tcl package loading stage completes.
4.  Exercise the functions that rely on signal handling, including
    normal startup and orderly shutdown.
5.  If startup fails, capture the complete terminal output and inspect
    the Tcl package search path.

The patch's dry run verifies patch applicability, not runtime
correctness. A successful build and an actual IDE launch/test are still
required.

## Installer flow chart

The following Mermaid flow chart describes the main installation and
maintenance workflows. Option 1 performs the complete installation
sequence; the Tcl/Tk submenu exposes the individual maintenance actions.
The RPM/DEB conversion path is shown separately because it is an
independent function of the same script.

``` mermaid
flowchart TD
    A([Start 8051Install.sh]) --> B[Display banner and main menu]
    B --> C{Main menu choice}

    C -->|1 Complete IDE installation| D[Download and extract IDE source]
    D --> E[Install/check Tcl/Tk dependencies]
    E --> F[Build/install TclSignal]
    F --> G[Apply version fixes and test/apply Signal patch]
    G --> H[Create launcher and symbolic link]
    H --> I[Check/install SDCC and configure PATH]
    I --> B

    C -->|2 Tcl/Tk maintenance submenu| J[Check for tclsh]
    C -->|3 Check/install SDCC| SDCC[Check SDCC and configure PATH]
    SDCC --> B
    C -->|4 Check IDE soft link| LINK[Check IDE symbolic link]
    LINK --> B
    C -->|5 Launch IDE| LAUNCH[Launch MCU 8051 IDE]
    LAUNCH --> B
    J --> K{tclsh available?}
    K -->|No| L[Try to install tcl and tk]
    L --> M{tclsh now available?}
    M -->|No| N[Report error and return]
    M -->|Yes| O[Check Tcl/Tk package versions]
    K -->|Yes| O

    O --> P{Dependency menu choice}
    P -->|Install standard packages| Q[Map Tcl packages to distro packages]
    Q --> R[Install missing standard packages]
    R --> O

    P -->|Build Signal| S[Install build tools]
    S --> T[Clone wjoye/tclsignal]
    T --> U[Configure against Tcl]
    U --> V[Compile and install]
    V --> W[Create Signal 1.4 package alias]
    W --> X[Test package require Signal]
    X --> O

    P -->|Repair IDE source| Y[Ask for IDE source directory and patch path]
    Y --> Z[Back up Tcl source files]
    Z --> AA[Correct startup requirements and LIBRARIES_TO_LOAD]
    AA --> AB{Signal patch already present?}
    AB -->|Yes| O
    AB -->|No| AC[Run patch dry run]
    AC --> AD{Dry run succeeds?}
    AD -->|No| AE[Report failure; do not apply patch]
    AD -->|Yes| AF[Apply patch -p1]
    AF --> AG[Verify all four version fixes and Signal patch]
    AG --> O

    P -->|Create tclsh8.5 symlink| AH[Create compatibility symlink if absent]
    AH --> O
    P -->|Recheck| O
    P -->|Return| B

    C -->|Check Alien tools| AJ[Check Alien and helper commands]
    AJ --> AK[Install missing tools or offer repository setup]
    AK --> B

    C -->|Convert DEB/RPM| AL[Check conversion tools]
    AL --> AM[Ask for package path and validate extension]
    AM --> AN[Choose conversion direction and options]
    AN --> AO[Run alien and save log in 8051_IDE]
    AO --> B

    C -->|Exit| END([Exit])
    N --> B
    AE --> O
```

## Complete script explanation

This section explains the implementation in `8051Install.sh`, including
its shell-safety choices, Tcl checks, build process, source repair, and
package-conversion functions.

### 1. Interpreter, shell options, and configuration

``` bash
#!/usr/bin/env bash
set -euo pipefail
```

-   The shebang asks the system to run the file with Bash.
-   `-e` makes the script exit on many unhandled command failures.
-   `-u` treats the use of an unset variable as an error.
-   `pipefail` makes a pipeline return a failure if a command within it
    fails, rather than reporting only the last command's status.

The script defines:

``` bash
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="8051_IDE"
SIGNAL_REPO="https://github.com/wjoye/tclsignal.git"
```

`SCRIPT_DIR` is the directory containing the script. This is used to
find the companion patch reliably even when the script is launched from
another working directory.

`OUTPUT_DIR` is where converted packages and logs are stored. It is
relative to the directory from which the script is run.

`SIGNAL_REPO` identifies the upstream TclSignal Git repository.

`TCL_LIBS` is the list of Tcl packages and minimum-version expressions
checked by the dependency checker.

### 2. Terminal colours and output helpers

The script checks whether standard output is a terminal. If it is, it
defines ANSI colour sequences and enables the typewriter effect. If
output is redirected or piped, colours are disabled and the delay is set
to zero.

Environment options:

``` bash
NO_COLOR=1 ./8051Install.sh
TYPE_DELAY=0 ./8051Install.sh
```

`tw()` prints text, optionally one character at a time. The small
wrapper functions provide consistent message levels:

-   `info()` --- informational output
-   `ok()` --- successful operation
-   `warn()` --- warning
-   `err()` --- error
-   `head1()` --- section heading

`try()` runs a command and prints a warning if it fails. It returns a
failure status so the caller can decide whether to continue.

### 3. Menu and prompt functions

`menu()` prints a numbered menu, reads the user's choice, validates that
it is an integer within the available range, and stores the result in
`MENU_CHOICE`.

`ask()` displays a prompt and applies a default when the user presses
Enter without entering a value. The result is stored in `ANSWER`.

`banner()` clears the screen when run interactively and displays the
program heading.

These functions keep the menu code compact and give the different
sections a consistent interface.

### 4. Tcl interpreter detection

`ensure_tclsh()` checks whether `tclsh` is available in `PATH`. If it is
missing, the script attempts:

``` bash
sudo zypper --non-interactive install tcl tk
```

It checks again and reports an error if Tcl is still unavailable.

`detect_tcl_libdir()` runs a short Tcl script to inspect `auto_path`. It
prefers `/usr/lib64`, then `/usr/lib`, and uses `/usr/lib64` as a
fallback.

This directory is used as the Tcl extension installation location for
the Signal build.

### 5. Mapping Tcl package names to openSUSE packages

`zypper_pkg_for()` translates a Tcl package name into an openSUSE
package name.

For example:

``` bash
img::png) echo "tkimg" ;;
```

The Tcl package name and the operating-system package name are not
necessarily identical. This mapping lets the dependency checker report
Tcl names while the installer requests the appropriate package from
`zypper`.

Signal is deliberately not mapped to a standard package here. It is
built from the specified upstream Git repository using the separate
Signal menu action.

### 6. Checking Tcl packages

`check_tcl_packages()` clears the `MISSING_PKGS` array and sends the
required package list to a Tcl interpreter.

For each package it attempts:

``` tcl
package require $name $ver
```

If the request fails, it applies two special checks:

-   For Itcl on Tcl 8.6 or later, it tries loading Itcl without a
    version constraint.
-   For Tk-based packages, it recognises a display-related loading error
    as an installed package when Tcl can see a package version in its
    package index.

The Tcl helper prints a pipe-separated status line. Bash reads each line
and displays the result in colour. Packages that remain unavailable are
added to `MISSING_PKGS`.

This separates Tcl's package-resolution logic from the shell's menu and
package-installation logic.

### 7. Installing standard dependencies

`install_missing_std()` loops through `MISSING_PKGS`.

For each entry it:

1.  Calls `zypper_pkg_for()`.
2.  Skips entries with no standard package mapping.
3.  Installs the mapped package with `zypper`.

The function does not attempt to install Signal through the standard
repositories; the dedicated build function handles it.

### 8. Building TclSignal

`build_signal()` installs the required compiler and development tools,
detects the Tcl library directory, and creates a temporary directory.

It clones the configured repository, searches common locations for
`tclConfig.sh`, and passes the discovered Tcl configuration directory to
`configure`.

The build sequence is:

``` bash
./configure "${cfg_args[@]}"
make
sudo make install
```

The commands run inside the cloned repository. Their combined output is
redirected to a temporary log. If the build fails, the last 25 log lines
are displayed.

After installation, the script writes a package index for `Signal 1.4`.
This alias loads the actual `tclsignal` package and then provides the
package name expected by the IDE.

Finally, it runs:

``` bash
tclsh <<< 'puts "Signal loaded: v[package require Signal 1.4]"'
```

This verifies that the Tcl interpreter can resolve the alias and load
the package.

### 9. Repairing the IDE source tree

`repair_mcu8051ide()` is the source-repair function.

It obtains the source directory from the user, defaulting to
`$HOME/mcu8051ide-1.4.9`, and resolves the path. It then verifies the
two expected Tcl files and the patch file.

Before modifying anything, it creates timestamped backups with `cp -a`.

The two `grep` checks make the `sed` replacements idempotent: an
already-corrected line is left alone. If the expected source text is
missing, the function reports the problem instead of applying an
unverified edit.

The patch stage checks for the expected patched code. If it is not
present, the script runs:

``` bash
patch --dry-run -p1 < "$patch_file"
```

Only if that succeeds does it run:

``` bash
patch -p1 < "$patch_file"
```

The working directory is changed to the source root for both commands.
This matters because the patch contains paths beginning with `a/` and
`b/`; `-p1` strips those prefixes so the target becomes `lib/main.tcl`.

### 10. Tcl 8.5 compatibility symlink

`make_tclsh85_symlink()` creates:

``` text
/usr/bin/tclsh8.5 -> /usr/bin/tclsh
```

only if `/usr/bin/tclsh8.5` does not already exist.

This is an optional compatibility measure. A symlink does not install
Tcl 8.5 or turn a newer Tcl interpreter into Tcl 8.5; it only makes the
command name resolve to the installed `tclsh`. Use it only if the IDE's
launch scripts require that command name and you have confirmed that
this compatibility arrangement is suitable.

### 11. Tcl dependency menu

`tcl_menu()` provides the Tcl/Tk and IDE maintenance submenu:

The submenu allows the user to install standard packages, build Signal,
check dependencies, repair the IDE source tree, check the IDE symbolic
link, check/install SDCC, create the optional `tclsh8.5` compatibility
link, launch the IDE, or return to the main menu. Main-menu option 1
runs the complete first-install sequence without requiring the user to
select each step individually.

### 12. Alien and package-conversion helpers

The script also retains its original package conversion utility.

`add_alien_repo()` asks the user for an additional repository URL if
Alien is unavailable from enabled repositories. It validates that the
input begins with `http://` or `https://`, adds a repository alias,
refreshes it, and tries to install Alien.

`ensure_alien_tools()` checks for:

-   `rpmbuild`
-   `dpkg-deb`
-   `perl`
-   `make`
-   `alien`

It attempts to install missing helper packages and reports whether Alien
is ready.

`ensure_output_dir()` creates the `8051_IDE` output directory if it does
not already exist.

`convert_package()`:

1.  Ensures the conversion tools are installed.
2.  Asks for a `.deb` or `.rpm` file.
3.  Checks that the file exists and resolves its absolute path.
4.  Asks for the conversion direction.
5.  Selects the default target architecture (`x86_64` for RPM output and
    `amd64` for DEB output).
6.  Asks whether to generate a build tree only or build the complete
    package.
7.  Asks whether to include package maintainer scripts.
8.  Runs `alien` in the output directory and saves a timestamped log.
9.  Attempts to return ownership of generated output to the current
    user.

The input package is read by the conversion process; the script's
comment explicitly states that it does not delete the input package.

### 13. Main menu and program entry point

`main()` displays the banner and repeatedly offers four top-level
actions:

1.  Convert a package between DEB and RPM.
2.  Check and install MCU 8051 IDE Tcl/Tk dependencies.
3.  Check Alien and conversion tools.
4.  Exit.

The final line:

``` bash
main "$@"
```

starts the program and passes any command-line arguments to the main
function. The current script does not use positional command-line
options; its optional display settings are environment variables.

## Running the utility

From the directory containing the files:

``` bash
chmod +x 8051Install.sh
./8051Install.sh
```

Recommended first-install procedure:

1.  Choose **1 — Download/install MCU 8051 IDE** from the main menu.
2.  Follow the prompts for dependencies and the Signal patch path.
3.  Allow the installer to download and verify the SourceForge archive,
    install/check Tcl/Tk packages, build TclSignal, repair the source,
    create the launcher/symbolic link, and check SDCC.
4.  If you are repairing an existing installation instead, use the
    Tcl/Tk maintenance submenu and choose option **6 — Apply Tcl version
    fixes and test/apply Signal patch**.
5.  Run `./mcu8051ide --check-libraries` from the IDE source directory.
6.  Launch the IDE from the graphical desktop and test normal operation.

## Troubleshooting

### `tclsh` is not found

Install Tcl:

``` bash
sudo zypper install tcl tk
```

Then confirm:

``` bash
command -v tclsh
tclsh <<< 'puts [info patchlevel]'
```

### TclSignal build fails

Check that the development tools are installed:

``` bash
sudo zypper install gcc make autoconf automake tcl-devel git
```

Run the build option again and inspect the last lines of the build log
printed by the script. Also confirm that the GitHub repository is
reachable.

### `package require Signal 1.4` fails

Check Tcl's search path:

``` bash
tclsh <<< 'puts $auto_path'
```

Check whether the package alias exists in the detected Tcl library
directory:

``` bash
find /usr/lib64 /usr/lib -path '*/Signal1.4/pkgIndex.tcl' -print 2>/dev/null
```

The actual installation directory may differ. Use the path reported by
the installer and ensure it is visible to Tcl, for example with
`TCLLIBPATH`.

### Patch dry run fails

Make sure you are in the root of the MCU 8051 IDE source tree:

``` bash
cd "$HOME/mcu8051ide-1.4.9"
```

Check that the target file exists and that the patch file path is
correct:

``` bash
ls -l lib/main.tcl
ls -l /path/to/mcu8051ide-signal.patch
```

Check whether the patch was already applied:

``` bash
grep -n 'choose the syntax by trying it' lib/main.tcl
```

Do not force a patch onto a different source version. Inspect the
rejected hunk and compare the relevant source code with the expected
original context.

### Restore a backup

The repair function creates timestamped backups. To restore a specific
backup, first identify its exact name:

``` bash
ls -l lib/main.tcl.bak.*
```

Then restore it, substituting the chosen backup filename:

``` bash
cp -a lib/main.tcl.bak.YYYYMMDD-HHMMSS lib/main.tcl
```

Restore `cli.tcl` in the same way if necessary.

## Author links

-   **GitHub:** <https://github.com/>
-   **Facebook:** <https://www.facebook.com/mark.harrington.14289/>
-   **Instagram:** <https://www.instagram.com/markukh2021/?hl=en>
-   **Homepage:** <https://eliteprojects.x10host.com/>
-   **Threads:** <https://www.threads.com/@markukh2021>

------------------------------------------------------------------------

*This documentation describes the supplied installer and Signal patch.
Package availability, upstream source contents, and openSUSE packaging
can change over time. Review build output and test the IDE on the target
system before relying on the installation.*
