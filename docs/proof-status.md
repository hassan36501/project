# Verification and proof status

Last reviewed: 2026-11-29

## GitHub Actions evidence

GitHub Actions run [CI for commit `f990c72`](https://github.com/hassan36501/project/actions/runs/46191713054)
completed successfully on the repository's `main` branch. Its single
`build-test-prove` job passed. This run predates the changes on the current
working branch.

The updated code on the review branch also passed
[CI for commit `f9c178c`](https://github.com/hassan36501/project/actions/runs/46195668226).
The build, tests, RAM showcase, file-device tests, process-crash checks, and
SPARK flow analysis all completed successfully in that run.

The workflow at that commit ran the build, tests, showcase, file-device
checks, and SPARK flow analysis. Flow analysis is not deductive proof.

## Local GNATprove attempt

Requested command:

```sh
alr exec -- gnatprove -P legder.gpr --mode=all
```

The command could not start because `alr` is not installed or available on
the current environment's `PATH`. No GNATprove output or proof obligations
were produced. The invocation result is recorded in
[`gnatprove-mode-all-output.txt`](gnatprove-mode-all-output.txt). The Ada
compiler and GNATprove are also unavailable, so the modified code and test
suite have not been built or run here.

| Goal | Meaning | Status |
|---|---|---|
| R2 | Record encode/decode buffer index safety | **Not established; not attempted in this environment.** |
| R1 | Meaningful-field record round trip | **Not established; not attempted in this environment.** |
| L1 | Recovery accepts only a valid consecutive log prefix | **Not established; not attempted in this environment.** |
| L2/L3 | Model and prove device durability/crash behavior | **Not established; outside the stated Fall 2026 scope.** |
| S1 | Store operations preserve their logical map | **Not established; not attempted in this environment.** |

No unit-level proof check can be classified as proved or failed because
GNATprove did not start. The requested checks are therefore:

| Unit | Checks | Status |
|---|---|---|
| `Legder.Record_Format` | Encode/decode index safety; meaningful-field encode/decode round trip; helper `Get_U32`, `Put_U32`, `Get_U64`, and `Put_U64` contracts | **Unattempted** |
| `Legder.Log` | `Open` accepted-prefix invariant; `Append` head/sequence postcondition; `Scan` valid consecutive prefix | **Unattempted** |
| `Legder.Store` | `Put` and `Delete` model postconditions; new `Get` model postcondition; new `Open` count/order postcondition | **Unattempted** |

The current branch adds model-based postconditions for `Get` and a
well-formedness/count postcondition for `Open`. The ordered model
comparison used by `Put` and `Delete` now takes linear time; the snapshot
functions still return a fixed-size array and their runtime cost under
`-gnata` has not been measured. These contracts have not been proved. The
`Open` postcondition does not yet express that its model equals a formal
replay of the device log; that relationship remains an open proof task.

## Tests and implementation checks

The branch adds coverage for absent-key deletion, reserved record bytes,
sorted lookup after replay, an independent table-capacity boundary, and a
long reference-model sequence with reopen and log-full refusal. It also
adds a file-device process-crash harness. The current code passed the
GitHub Actions run above. It has not been built or executed locally because
GNAT and Alire are unavailable in this environment.

The RAM crash simulator and the proposed file-process harness are tests,
not a hardware power-loss demonstration or a durability proof. The
append-only log has no compaction implementation. There is no board-specific
SD or flash device.

## Reproduce after GNAT/Alire is available

```sh
alr build
cd tests && alr build && ./bin/tests
cd ../devices/file
alr exec -- gprbuild -P legder_file_device.gpr
alr exec -- gprbuild -P file_device_test.gpr
```

Run the full file-device workflow from a clean temporary working directory
as configured in `.github/workflows/ci.yml`. For proof work, run the
requested `--mode=all` command above and record the unit-level results.
Do not infer a proved property from tests, a successful build, or flow
analysis.
