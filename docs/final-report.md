# Legder capstone report

## Architecture

Legder is a bounded Ada/SPARK key-value store. `Legder.Store` keeps live
entries in a sorted fixed-size array and uses binary search for lookup.
`Legder.Log` appends one operation per 512-byte block. `Record_Format`
encodes records with a sequence number and CRC. A device provides `Read`,
`Write`, and `Sync`; the repository includes a RAM crash simulator and a
desktop file device.

For a successful `Put` or `Delete`, the commit order is encode, write,
synchronize, then update the in-memory table. `Open` accepts a prefix of
valid records with consecutive sequence numbers and replays that prefix.
The current log is append-only and does not compact.

## What is established

The last recorded successful GitHub Actions run is for older commit
[`f9c178c`](https://github.com/hassan36501/project/actions/runs/46195668226).
The current branch's latest Actions result was not accessible during this
review, so this report does not claim current remote CI status.

Alire 2.1.1 and GNAT are available locally through `C:\ALIRE\bin\alr.exe`.
The library built successfully, and the unit suite completed with
`all tests passed` after the latest Store recovery-loop changes. The suite covers
record encoding/invalid records, sequence-gap recovery, RAM crash injection,
sorted lookup and replay, absent-key deletion, capacity refusal, and 512
operations against the reference model.

The RAM showcase, file-device suite, and file-device process-crash checks
passed on the current source. The process-crash harness verifies process
termination and recovery only; it does not model loss of power or
operating-system caches.

Current-source all-mode proof completed for the root project (192 checks)
and the record harness (198 checks). The record harness establishes R1 and
R2. The full instantiated log/store run has 20 unproved checks out of 456;
`Apply` sortedness and `Put`/`Delete`/`Get` model obligations remain. `Open`
checks pass in the instantiated run, but its contract does not specify exact
equality with the replayed log model. Full L1 and S1 are therefore not
claimed. See [`proof-status.md`](proof-status.md) for commands and details.

## Crash behavior and hardware

The RAM device can inject torn and unsynchronized writes. The branch also
adds a repeatable file-device process-crash harness. A process kill is not
a power cut: it leaves the operating system and device powered, and cached
writes may still reach storage. Neither test establishes physical
hardware durability.

SD-card and flash hardware support is not implemented.

The file device uses `fsync` on POSIX and `_commit` on Windows. Its tests
cover short reads and a synchronization failure as well as persistence and
initialization failures. The ghost model's ordered comparisons are linear
now, but copying fixed-size model snapshots under runtime assertions has
not been measured on a small embedded stack.

## Compaction design

The existing [`compaction design`](compaction-design.md) describes two
regions. Keep the old active log intact while writing and synchronizing a
compacted replacement in the inactive region. Mark the new region complete
and switch authority only after its records are durable; recovery selects
the newest completed active region. Failures before the switch use the old
region; failures after the switch use the new region. This is a design
only; compaction is not implemented.

## AI-use disclosure

AI assistance was used to review the repository, suggest code and test
changes, and draft this report. The current library build and unit tests
passed locally. Current-source deductive proof is incomplete; the team
should review the changes and confirm the final disclosure before
submission. No incomplete proof attempt is presented as a proof result.
