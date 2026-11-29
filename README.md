# MCU 8051 IDE on openSUSE Tumbleweed
## This solves the issues  for the 8051 development board sold by Temu and AliExpress
<p align="center">
  <img src="8052RCU.avif" alt="The Development Board ">
</p>



<p align="center">
  <img src="8051IDE.png" alt="The ide for the 8051, 52 and other devices " width="500">
</p>


## Where to obtain the package from 

Download link for the mcu8051ide can  be obtained from https://sourceforge.net/projects/mcu8051ide

Download this  from the above link  and place this in the same folder as this bash script 



A practical guide to preparing **MCU 8051 IDE 1.4.9** on openSUSE
Tumbleweed, including Tcl/Tk dependencies, the TclSignal library, two
Tcl package-version compatibility corrections, and a patch for the
Tclx/Signal command conflict.

This repository also contains a Bash utility for RPM/DEB package
conversion using `alien`.

> **Important scope note:** `8051Install.sh` does not download, compile,
> or install MCU 8051 IDE itself. It installs/checks supporting Tcl/Tk
> components, builds and installs TclSignal, and repairs an existing MCU
> 8051 IDE source tree. You must obtain and build/install MCU 8051 IDE
> separately using its own project instructions.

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

The IDE source contains package requirements that can reject compatible
package versions because of the way the version requirement is
expressed.

From the root of the MCU 8051 IDE source tree, the corrections are:

``` bash
sed -i 's/package require img::png 1\.3/package require img::png 1.3-/' lib/main.tcl
sed -i 's/package require Itcl 3\.4/package require Itcl 3.4-/' lib/cli.tcl
```

The trailing hyphen is intentional. It changes the Tcl package version
constraint used by `package require`.

The installer makes timestamped backups of both files before changing
them and checks whether each correction is already present.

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

Keep the installer and patch together in the same directory:

``` text
8051Install/
├── 8051Install.sh
├── mcu8051ide-signal.patch
└── README.md
```

The script locates its companion patch relative to the script's own
location. Do not move the patch into a different directory unless you
also change the script.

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

Obtain the MCU 8051 IDE 1.4.9 source archive or source tree from the
project's trusted distribution source and extract it into your home
directory.

The repair option assumes this default directory:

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

**The repair operation does not compile or install the IDE.** After
dependencies and source corrections are complete, follow the
build/install instructions supplied with the MCU 8051 IDE source
distribution.

## Installing Tcl/Tk dependencies

Start `8051Install.sh`, then choose:

1.  **Check & install MCU 8051 IDE Tcl/Tk dependencies**
2.  **Install all missing standard packages**

The package check tests the package names and minimum versions listed in
the script:

  Tcl package     Requirement checked openSUSE package mapping
  ------------- --------------------- -----------------------------
  `BWidget`                     `1.8` `bwidget`
  `Itcl`                       `3.4-` `itcl`
  `md5`                         `2.0` `tcllib`
  `Tk`                          `8.5` `tk`
  `img::png`                   `1.3-` `tkimg`
  `tdom`                        `0.8` `tdom`
  `Signal`                      `1.4` Built from TclSignal source
  `Tcl`                         `8.2` `tcl`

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

In the Tcl/Tk dependency menu choose:

**Apply MCU 8051 IDE source fixes and Signal compatibility patch**

The script asks for the MCU 8051 IDE source directory. The default is:

``` text
$HOME/mcu8051ide-1.4.9
```

Before editing, it verifies:

-   The selected directory exists.
-   `lib/main.tcl` exists.
-   `lib/cli.tcl` exists.
-   `mcu8051ide-signal.patch` is present beside the installer.
-   The `patch` command is installed.

It then creates timestamped copies of the two Tcl files, for example:

``` text
lib/main.tcl.bak.20261129-183000
lib/cli.tcl.bak.20261129-183000
```

The two version corrections are applied only when the original
requirement is found. If the corrected requirement is already present,
the script reports that no change is needed. If neither expected form is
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

The following Mermaid flow chart describes the menu structure and the
main MCU 8051 IDE dependency/repair workflow. The RPM/DEB conversion
path is shown separately because it is an independent function of the
same script.

``` mermaid
flowchart TD
    A([Start 8051Install.sh]) --> B[Display banner and main menu]
    B --> C{Main menu choice}

    C -->|MCU 8051 IDE dependencies| D[Check for tclsh]
    D --> E{tclsh available?}
    E -->|No| F[Try to install tcl and tk]
    F --> G{tclsh now available?}
    G -->|No| H[Report error and return]
    G -->|Yes| I[Check Tcl/Tk package versions]
    E -->|Yes| I

    I --> J{Dependency menu choice}
    J -->|Install standard packages| K[Map Tcl packages to zypper packages]
    K --> L[Install missing standard packages]
    L --> I

    J -->|Build Signal| M[Install build tools]
    M --> N[Clone wjoye/tclsignal]
    N --> O[Configure against Tcl]
    O --> P[Compile and install]
    P --> Q[Create Signal 1.4 package alias]
    Q --> R[Test package require Signal]
    R --> I

    J -->|Repair IDE source| S[Ask for IDE source directory]
    S --> T[Check main.tcl cli.tcl and patch file]
    T --> U[Back up Tcl source files]
    U --> V[Correct img::png and Itcl requirements]
    V --> W{Signal patch already present?}
    W -->|Yes| I
    W -->|No| X[Run patch dry run]
    X --> Y{Dry run succeeds?}
    Y -->|No| Z[Report failure; do not apply patch]
    Y -->|Yes| AA[Apply patch -p1]
    AA --> AB[Report source repairs complete]
    AB --> I

    J -->|Create tclsh8.5 symlink| AC[Create compatibility symlink if absent]
    AC --> I
    J -->|Recheck| I
    J -->|Return| B

    C -->|Check Alien tools| AD[Check Alien and helper commands]
    AD --> AE[Install missing tools or offer repository setup]
    AE --> B

    C -->|Convert DEB/RPM| AF[Check conversion tools]
    AF --> AG[Ask for package path and validate extension]
    AG --> AH[Choose conversion direction and options]
    AH --> AI[Run alien and save log in 8051_IDE]
    AI --> B

    C -->|Exit| END([Exit])
    H --> B
    Z --> I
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

`tcl_deps_menu()` first checks for `tclsh`, then repeatedly:

1.  Checks the Tcl packages.
2.  Displays the dependency actions.
3.  Runs the selected operation.
4.  Returns to the package check/menu.

The menu allows the user to install standard packages, build Signal,
repair the IDE source tree, create the optional symlink, recheck
dependencies, or return to the main menu.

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

Recommended MCU 8051 IDE preparation order:

1.  Choose the Tcl/Tk dependency menu.
2.  Install missing standard packages.
3.  Build and install TclSignal from the specified GitHub repository.
4.  Apply the source fixes and Signal compatibility patch.
5.  Re-run the package check.
6.  Build/install MCU 8051 IDE using the instructions supplied with its
    source distribution.
7.  Launch it from the graphical desktop and test normal operation.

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
