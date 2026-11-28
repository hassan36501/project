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

GitHub Actions run [CI for commit `f990c72`](https://github.com/hassan36501/project/actions/runs/46191713054)
passed its `build-test-prove` job. It predates the current working-branch
changes. It is evidence only for the checks in that run; its GNATprove step
was flow analysis, not deductive proof.

The code changes on this review branch also passed [CI for commit
`f9c178c`](https://github.com/hassan36501/project/actions/runs/46195668226),
including unit tests, file-device checks, the process-crash harness, and
SPARK flow analysis.

The repository contains tests for record encoding, CRC checks, log
recovery, RAM fault injection, store operations, binary search, and a
reference model. The current branch adds tests for reserved bytes, absent
deletes, replayed sorted lookup, independent table capacity, and a longer
reference-model run. Those new and existing tests have not been run on this
machine because GNAT, Alire, and GNATprove are unavailable locally.

No formal goal is marked proved. R1, R2, L1, and S1 remain unestablished;
L2/L3 device durability modeling is outside the current project scope. See
[`proof-status.md`](proof-status.md) for the GNATprove attempt and the
current contract limitations.

## Crash behavior and hardware

The RAM device can inject torn and unsynchronized writes. The branch also
adds a repeatable file-device process-crash harness. A process kill is not
a power cut: it leaves the operating system and device powered, and cached
writes may still reach storage. Neither test establishes physical
hardware durability.

There is no board-specific SD or internal-flash device in the repository.
That hardware demonstration remains unfinished and requires a selected
board, storage driver, and a documented `Sync` implementation.

The file device still closes and reopens its data file around `Sync`, which
is simple but costly. Tests for short reads and injected operating-system
I/O failures are still missing. The ghost model's ordered comparisons are
linear now, but copying fixed-size model snapshots under runtime assertions
has not been measured on a small embedded stack.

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
changes, and draft this report. Suggestions were compared with the source
and project plan, but the branch has not been compiled, tested, or proved;
team review remains necessary. The team should add any AI tools used by
members outside this work and confirm the final disclosure before
submission. No unverified AI-generated claim is presented as a test or
proof result here.
