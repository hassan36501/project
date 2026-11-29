# Verification and proof status

Last reviewed: 2026-11-29

## Local toolchain and checks

Alire 2.1.1 is installed at `C:\ALIRE\bin\alr.exe`; it is not on this
PowerShell session's `PATH`. GNAT and `gprbuild` are available through
`alr exec`.

The following checks completed locally on the working branch:

| Check | Command | Result |
|---|---|---|
| Library build | `alr -n build` | **Passed** |
| Unit suite | `alr -n build` in `tests`, then `.\bin\tests.exe` | **Passed:** `all tests passed`, including 512 reference-model operations, invalid records, sequence gaps, deletion/replay, crash injection, and capacity refusal |
| RAM showcase | `alr -n build` and `alr -n run` in `showcase` | **Passed on current source:** `showcase ok`, recovery counts 5 then 6 |
| File-device checks | `devices/file/check_file_device.ps1` | **Passed on current source:** rebuilt file-device and test executables; invalid size, interrupted creation, sync/persistence, short-read, sync failure, and repeated showcase checks passed |
| File-device process crash | `devices/file/check_file_device.ps1` | **Passed on current source:** before-sync and after-sync process termination/recovery cases. This demonstrates process termination, not power loss |
| SPARK flow, root | `gnatprove -P legder.gpr --mode=flow --checks-as-errors=on` | **Passed:** 29 checks on current source |
| SPARK flow, instantiated log/store harness | `gnatprove -P tests/proof_harness.gpr --mode=flow --checks-as-errors=on` | **Passed:** 100 checks on current source |
| SPARK flow, record harness | `gnatprove -P tests/record_proof_harness.gpr --mode=flow --checks-as-errors=on` | **Passed:** 34 checks on current source |

The library build, unit suite (including 512 reference-model operations), RAM
showcase, file-device checks, and all three SPARK flow runs were rerun on the
current working source and passed. Current-source deductive checks also
completed for the root project and record harness (details below).

## Deductive proof results

Current-source all-mode commands completed with `--checks-as-errors=on`,
`--level=1`, `--timeout=5`, and `-j2`:

| Target | Result |
|---|---|
| Root project (`legder.gpr`) | **192 checks proved**; generic Log and Store are skipped by this target |
| Record harness (`tests/record_proof_harness.gpr`) | **198 checks proved** |
| Instantiated log/store harness (`tests/proof_harness.gpr`) | **Failed with 20 unproved checks out of 456**; details below |

The record harness proves the encoded record properties and buffer checks for
its exercised meaningful-field record. The Store `Open` checks prove in the
instantiated run, but the full harness does not: `Apply` has an unproved
sortedness postcondition, and there are unproved obligations in `Find`,
`Delete`, `Get`, and ghost helpers. The full run reports 20 unproved checks;
several harness assertions also time out. A targeted `Open` run proved its
47 selected checks, but that is not a substitute for proving `Apply` and the
whole package. CI keeps this instantiated proof attempt non-blocking.

| Goal | Status |
|---|---|
| R1: meaningful-field encode/decode round trip | **Proved in current record harness** |
| R2: record buffer index safety | **Proved in current record harness** |
| L1: recovery accepts only a valid consecutive prefix | **Not fully proved; instantiated Log/Store run remains incomplete** |
| L2/L3: formal device durability/crash model | **Not implemented; outside current scope** |
| S1: store operations preserve the logical map | **Not fully proved; Apply sortedness and Put/Delete/Get ghost-model obligations remain** |

The store's `Put`, `Delete`, and `Get` have model-based contracts. `Open`
promises an open, ordered recovered prefix and a count no greater than the
number of replayed records. Its postcondition does not state equality with a
formal replay model, so it is not a complete S1 specification. The current
all-mode summary has 2 unproved run-time checks, 12 assertions, 5 functional
contracts, and 1 termination check (20 total). Rerun locally for detailed
diagnostics in `tests/proof_obj/gnatprove/gnatprove.out`.

## Reproduce in Windows PowerShell

Use the full path if `alr` is not on `PATH`:

```powershell
& 'C:\ALIRE\bin\alr.exe' --version
& 'C:\ALIRE\bin\alr.exe' -n build
Set-Location tests
& 'C:\ALIRE\bin\alr.exe' -n build
.\bin\tests.exe
Set-Location ..
& 'C:\ALIRE\bin\alr.exe' -n gnatprove --mode=flow --checks-as-errors=on
& 'C:\ALIRE\bin\alr.exe' -n exec -- gnatprove -P legder.gpr --mode=all --checks-as-errors=on
& 'C:\ALIRE\bin\alr.exe' -n exec -- gnatprove -P tests/record_proof_harness.gpr --mode=all --checks-as-errors=on
& 'C:\ALIRE\bin\alr.exe' -n exec -- gnatprove -P tests/proof_harness.gpr --mode=all --checks-as-errors=on
```

The instantiated proof command may leave checks unproved. Keep its full
GNATprove output and report every remaining check. Do not infer a proof from
tests, successful flow analysis, or a proof attempt that did not complete.

## GitHub Actions

The latest recorded successful run in the repository notes is for an older
commit, `f9c178c` ([run](https://github.com/hassan36501/project/actions/runs/46195668226)).
The current branch's latest Actions result was not accessible during this
review, so no current branch CI status is claimed. The workflow makes the
instantiated and record proof attempts non-blocking; build, tests, file-device
checks, and flow analysis remain blocking.

The file device uses OS synchronization (`fsync` on POSIX and `_commit` on
Windows). Its tests cover invalid file size, interrupted initialization,
out-of-range access, persistence, short reads, and sync failure. A process
kill is not a power cut; neither the RAM tear simulation nor the file-process
harness proves physical-device durability. SD-card and flash hardware
support is not implemented.
