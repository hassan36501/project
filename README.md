# legder

A crash-safe transactional storage engine you can prove correct.
Fixed block device underneath, write-ahead log in the middle, a
bounded key-value store on top. Ada/SPARK, no heap, no access types.

GNAT Academic Program capstone project. Proposal title: *Legder:
Embedded Transactional Storage Engine*.

## What it is

Every embedded product that keeps settings, counters or logs across
power cycles has one of these, usually hand-rolled and usually wrong
the first three times. The failure is always the same: power goes at
the wrong moment and the device comes back with half a record.

Legder commits one operation at a time. After recovery, every operation
whose `Put` or `Delete` returned success is present in log order. An
operation interrupted before it returned may be absent or may appear if
its complete record reached storage; recovery never accepts a torn or
out-of-sequence record as part of the prefix.

The mechanism:

- One record per device block. A block write is atomic or torn; a
  torn block fails its CRC.
- Every record carries the next sequence number. Recovery reads
  blocks in order and stops at the first block that is not a valid
  record with sequence = previous + 1.
- Put and Delete write the record and sync *before* touching the
  in-memory table. The table is always a replay of the log.

## Implemented components and current limits

```
src/legder.ads                Byte, Block, Key, Value, Sequence, CRC          done
src/legder-record_format.ads  the on-disk record, Encode/Decode with CRC     done
src/legder-log.ads            generic WAL: Open (recover), Append, Scan      done
src/legder-store.ads          generic KV store on the log                    implemented; sorted-array index
src/legder-ram_device.ads     in-memory device with crash injection          done
devices/file/                 file-backed block device and test/showcase     implemented
showcase/                     RAM-device write, crash, and recovery demo      implemented
tests/                        record, log, store, index, and model tests       implemented
```

The store uses a sorted fixed-size array with binary-search lookup. The
log is append-only and has no compaction: once its device is full, an
append fails. The file device is a desktop implementation. SD-card and
flash hardware support is not implemented. The RAM crash simulator and
file-device tests cover different scenarios and should not be treated as
proof of physical-device durability.

The CI workflow builds the library, runs tests and showcases, checks the
file device, and runs SPARK flow analysis. It also makes non-blocking
all-mode proof attempts for the record format and instantiated log/store.
Passing flow analysis or tests does not establish a deductive proof. See
[`docs/proof-status.md`](docs/proof-status.md) for the recorded results.

Read `ARCHITECTURE.md` before touching anything.

## Development goals

1. **Complete the instantiated Log/Store proof.** Discharge recovery-prefix
   obligations and prove `Put`, `Delete`, and `Open` against the ghost map.
2. **Compaction.** The design is documented in
   [`docs/compaction-design.md`](docs/compaction-design.md), but the
   implementation is future work and is not part of the current scope.
3. **Hardware durability.** Validate the device `Sync` contract on the
   intended embedded storage hardware; desktop process-crash tests do not
   establish behavior during physical power loss.

## Build

Three [Alire](https://alire.ada.dev) crates; showcase and tests pin
the library by path.

```
alr build
Set-Location showcase
alr build
alr run
Set-Location ..\tests
alr build
.\bin\tests.exe
Set-Location ..
alr gnatprove --mode=flow --checks-as-errors=on
alr exec -- gnatprove -P legder.gpr --mode=all --checks-as-errors=on
alr exec -- gnatprove -P tests/record_proof_harness.gpr --mode=all --checks-as-errors=on
alr exec -- gnatprove -P tests/proof_harness.gpr --mode=all --checks-as-errors=on
```

The record and instantiated proof commands are proof attempts. Check their
GNATprove summaries before treating R1, L1, or S1 as discharged. The
instantiated harness exercises both the log and the store; see
[`docs/proof-status.md`](docs/proof-status.md) for the latest recorded local
results and limitations.

For the desktop file-device checks, see the `File device tests` step in
`.github/workflows/ci.yml` for the commands and temporary working
directory setup.

## Fall 2026 showcase

The team's poster, slides, scripts, and submission records are maintained
outside this source repository. The repository contains the software,
technical documentation, and reproducible checks; it does not confirm
that showcase files were uploaded or that external presentation tasks
were completed.

Contracts are checked at runtime in every build (`-gnata`).

## Rules of the road

- Warnings are errors, style checks on, CI on every push.
- `src/` is SPARK. Devices other than RAM live in `devices/<name>/`
  and are the only place `SPARK_Mode => Off` is allowed.
- Never write to the table before the log has synced. That is the
  invariant. A change that breaks it is wrong however fast it is.
- The fault model is: one block may be torn, writes before the last
  Sync are durable, writes after it may vanish. A device that cannot
  promise that is not a legder device; put a translation layer under it.

See `CONTRIBUTING.md` for the fork workflow.

## Contact

Olivier Henley, GAP Coordinator, AdaCore. Weekly meeting, plus the
project Discord.

## License

Apache-2.0. See `LICENSE`.
