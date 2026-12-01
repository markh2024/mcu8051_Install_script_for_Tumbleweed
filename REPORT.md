# MCU 8051 IDE 1.4.9 — Diagnostic and Compatibility Repair Report

**System:** openSUSE Tumbleweed  
**IDE:** MCU 8051 IDE 1.4.9  
**Tcl package versions observed:** Itcl 4.3.7; img::png 2.1.0  
**Report date:** 1 December 2026

## 1. Purpose

This report records the terminal investigations used to diagnose the startup
failure:

Ive now updated the README.md and  script  , tested this again and its now fully functional


```text
ERROR: Unable to load library img::png
```

The IDE's own `--check-libraries` option also reported failures for Itcl and
img::png, even though both packages were installed and Tcl could load them.
The investigation distinguished missing dependencies from outdated version
requirements in the IDE source.

## 2. Initial symptom

The IDE briefly displayed its startup screen and then stopped with an error
stating that it could not load `img::png`. Its diagnostic tip recommended:

```bash
./mcu8051ide --check-libraries
```

The first library-check output showed that the packages were present, but the
version checks failed:

| Tcl package | IDE's original requirement | Present? | Version check |
|---|---:|---:|---:|
| BWidget | 1.8 | Yes | Pass |
| Itcl | 3.4 | Yes | Fail |
| md5 | 2.0 | Yes | Pass |
| Tk | 8.5 | Yes | Pass |
| img::png | 1.3 | Yes | Fail |
| tdom | 0.8 | Yes | Pass |
| Tcl | 8.2 | Yes | Pass |

This showed that the problem was not simply that Itcl and PNG were absent.

## 3. Commands used and what they established

### 3.1 Check the installed Tcl package versions

The following Tcl script was run:

```bash
tclsh <<'TCL_EOF'
foreach package {Itcl img::png} {
    puts "\n$package:"
    if {[catch {package present $package} version]} {
        puts "  Not loaded: $version"
    } else {
        puts "  Loaded version: $version"
    }
    if {[catch {package require $package} version]} {
        puts "  Load error: $version"
    } else {
        puts "  Available version: $version"
    }
}
TCL_EOF
```

Observed output:

```text
Itcl:
  Not loaded: package Itcl is not present
  Available version: 4.3.7

img::png:
  Not loaded: package img::png is not present
  Available version: 2.1.0
```

**Why this command was used:** `package present` checks whether a package is
already loaded in the current interpreter. `package require` asks Tcl to find
and load it. The different results are normal when a package has not yet been
loaded: `package present` reports that it is not loaded, while `package require`
can load it and return its version.

**Finding:** the system supplied Itcl 4.3.7 and img::png 2.1.0. Both were newer
than the IDE's original minimum versions, 3.4 and 1.3.

### 3.2 Inspect package requirements in the IDE source

Command:

```bash
grep -nE 'package require (img::png|Itcl)' \
    lib/main.tcl lib/cli.tcl
```

The output identified these relevant locations:

```text
lib/main.tcl:177: if {![catch {package require Itcl}]} {
lib/main.tcl:247: if {[catch {package require img::png 1.3-} e]} {
lib/cli.tcl:774: package require Itcl 3.4-
```

The line at `main.tcl:177` is an Itcl fallback which requests the package
without a version constraint. It is not the versioned Itcl check in
`cli.tcl`.

**Why this command was used:** it located the runtime package-loading code and
showed which source files contained the requirements. It also prevented an
unnecessary edit to the unversioned Itcl fallback.

### 3.3 Inspect the library list in `main.tcl`

Command:

```bash
sed -n '65,90p' lib/main.tcl
```

The relevant original source was:

```tcl
set LIBRARIES_TO_LOAD {
        {BWidget        1.8}
        {Itcl           3.4}
        {md5            2.0}
        {Tk             8.5}
        {img::png       1.3}
        {tdom           0.8}
        {Tclx           8.0}
        {Signal         1.4}
        {Tcl            8.2}
}
```

**Why this command was used:** this list contains the package names and
versions used by the IDE's library checker. It revealed a second set of
requirements, separate from the individual `package require` statements.

### 3.4 Locate the checker and its version test

First search:

```bash
grep -RniE 'img::png|Itcl|check-libraries|package vsatisfies|package present' \
    lib --include='*.tcl'
```

Second search:

```bash
grep -RniE 'Version .*YES|Version .*NO|version.*required|version.*check|vsatisfies' \
    lib --include='*.tcl'
```

These searches located the `--check-libraries` implementation in
`lib/cli.tcl`, including the version-check block around lines 669–712.

The relevant code was:

```tcl
if {[catch {package require $library}]} {
    # report package not present
}

if {[catch {package require $library $version}]} {
    # report version failure
}
```

**Why these commands were used:** the first search located the package list,
package-loading code and command-line diagnostic option. The second narrowed
the search to the version-checking implementation.

**Finding:** the checker first tests whether a package can be loaded, then
performs another `package require` using the version taken from
`LIBRARIES_TO_LOAD`. Correcting only the runtime statements would therefore
not correct the diagnostic check.

### 3.5 Inspect Itcl's compatibility fallback

Command:

```bash
sed -n '160,215p' lib/main.tcl
```

This showed that `libraryLoadFailed` has an Itcl fallback for Tcl 8.6 and
later. It attempts:

```tcl
package require Itcl
```

before trying the IDE's bundled Itcl 3.4 shared library.

**Why this command was used:** Itcl 4.3.7 is newer than the IDE's original
Itcl 3.4 requirement. The source needed to be checked to ensure the normal
startup fallback could use the installed package rather than unnecessarily
loading an old bundled library.

### 3.6 Re-run the library checker

Command:

```bash
./mcu8051ide --check-libraries
```

After the startup `package require` statements had been corrected, the
checker still reported Itcl 3.4 and img::png 1.3 as failures. This confirmed
that the checker was using the unchanged `LIBRARIES_TO_LOAD` entries.

**Why this command was used:** it tested the IDE's own diagnostic path rather
than relying only on a separate Tcl test.

## 4. Corrections made to the installed IDE source

The Tcl package version suffix `-` allows the requested version or a later
compatible version. The final corrections were applied in both places used
by the IDE.

### 4.1 Runtime package requirements

`lib/main.tcl`:

```tcl
package require img::png 1.3-
```

`lib/cli.tcl`:

```tcl
package require Itcl 3.4-
```

### 4.2 Library-checker minimum versions

The `LIBRARIES_TO_LOAD` list in `lib/main.tcl` now contains:

```tcl
{Itcl           3.4-}
{img::png       1.3-}
```

This second correction was decisive. The checker obtains the version it
requests from this list, so it too must use the compatible minimum-version
syntax.

### 4.3 Why the suffix must be exactly one hyphen

The intended values are `3.4-` and `1.3-`, not `3.4--` or `1.3--`.
The doubled suffix was spotted during verification and corrected before the
successful final check.

## 5. Outcome

After correcting the two entries in `LIBRARIES_TO_LOAD`, the user confirmed
that the library check worked. The observed package versions were:

| Package | Installed version | IDE minimum after correction |
|---|---:|---:|
| Itcl | 4.3.7 | 3.4- |
| img::png | 2.1.0 | 1.3- |

This establishes that the two reported version failures were caused by the
IDE's old version constraints, not by the absence of the packages.

The Signal patch addresses a separate Tcl command-name collision between
Tclx's `signal trap` syntax and Signal's `signal add` syntax. The investigation
did not establish that Signal caused the Itcl/img::png version-check failure;
therefore, the Signal patch was kept as a separate compatibility repair.

## 6. Changes carried into installer version 3.0.9

The installer repair operation now corrects and verifies all four entries:

1. `lib/main.tcl`: `package require img::png 1.3-`.
2. `lib/cli.tcl`: `package require Itcl 3.4-`.
3. `lib/main.tcl`: `{img::png 1.3-}` in `LIBRARIES_TO_LOAD`.
4. `lib/main.tcl`: `{Itcl 3.4-}` in `LIBRARIES_TO_LOAD`.

The operation creates timestamped backups, recognises already-corrected
entries, normalises accidental repeated hyphens to exactly one, and verifies
the final source contents. It then dry-runs the user-supplied Signal patch
before applying it. The full installation workflow invokes this repair step
after downloading the IDE and installing the Tcl/Tk and Signal dependencies.

## 7. Recommended verification commands after running the updated installer

From the IDE source directory:

```bash
# Confirm the two minimum-version entries in LIBRARIES_TO_LOAD.
grep -nE '^[[:space:]]*\{(Itcl|img::png)' lib/main.tcl

# Confirm the runtime package requirements.
grep -nE 'package require (img::png|Itcl)' lib/main.tcl lib/cli.tcl

# Run the IDE's own dependency/version checker.
./mcu8051ide --check-libraries

# Launch the IDE from the desktop session.
./mcu8051ide
```

The library checker verifies package discovery and Tcl version constraints. A
successful check is not a substitute for launching the GUI and exercising
normal startup and shutdown.

## 8. Validation of the updated installer

The updated installer is version **3.0.9**. The following validation was
performed during preparation of this release:

- `bash -n 8051Install_mk3_0_9.sh` completed successfully, confirming valid
  Bash syntax.
- The `repair_ide` function was exercised against a temporary test source
tree containing the original version entries and original signal-registration
  block.
- A test Signal patch was supplied to the repair function. Its dry run
  succeeded and the patch was applied to the temporary fixture.
- The test confirmed that the function changed the two `LIBRARIES_TO_LOAD`
  entries, changed both versioned `package require` statements, and verified
  the patched Signal handler.
- The test confirmed that the repair operation creates timestamped backups
  before modifying the Tcl source files.

This is a controlled fixture test of the installer repair logic. It does not
replace running the installer on the target openSUSE/Debian machine, checking
real package installation, or launching MCU 8051 IDE in its desktop session.

 
