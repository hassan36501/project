# Project Requirements Ledger

Status reviewed: 2026-11-29

This ledger maps the supplied requirements to the repository evidence. The
submitted list omits item 7; numbering is preserved below. "Complete" means
the requested repository implementation or local check is present. It does
not imply physical hardware behavior that has not been tested.

| # | Requirement | Status | Evidence / remaining work |
|---|---|---|---|
| 1 | Set up Ada/SPARK, GNAT, and Alire | **Complete** | Alire 2.1.1 and GNAT toolchain are available; the library builds locally. |
| 2 | Build, run existing tests, showcase, and GNATprove | **Complete** | Library and tests build; tests and showcase pass; root and instantiated flow checks pass. Deductive proof targets are tracked separately in `proof-status.md`. |
| 3 | Add invalid-record, sequence, deletion, and crash tests | **Complete** | Unit tests cover malformed records, stale sequence numbers, absent/deleted keys, torn/unsynced writes, and recovery. |
| 4 | Verify record encode/decode, buffer safety, and recovery with GNATprove | **Partial** | Record harness all-mode proof passes (198 checks). Log/Store all-mode proof remains incomplete: the last completed run reported 20 unproved checks of 456. |
| 5 | Implement file storage with Read, Write, and Sync | **Complete** | File device and local integration tests cover persistence, invalid sizing, short reads, and sync failures. |
| 6 | Recover consistently after unexpected shutdowns | **Partial** | RAM fault injection and file-process termination/recovery checks pass. No physical power-loss test has been run; no SD/flash board is available. |
| 7 | Not present in supplied list | **Omitted** | No criterion was provided for this number. |
| 8 | Replace linear search with binary search over a sorted array | **Complete** | Sorted-array lookup and first/middle/last/update/delete/replay behavior are implemented and tested. |
| 9 | Insert, delete, and update while preserving sorted order | **Complete (tested)** | Operations and recovery maintain sorted order in unit tests. The corresponding formal sortedness obligation in the generic Store proof is still unproved; see item 11. |
| 10 | Compare the database with a reference key-value model | **Complete** | Tests compare 512 operations and the reopened state against the reference model. |
| 11 | Add Pre/Post/Global contracts and ghost-model verification for Put, Delete, and Open | **Partial** | Store contracts and ghost model exist, and flow analysis passes. Deductive Store proof is incomplete; `Open` does not yet specify exact equality with a formal replay model. |
| 12 | Write a 1-2 page two-region compaction design with failure scenarios | **Complete** | `compaction-design.md` documents the two-region protocol and failures before, during, and after switching. Compaction implementation was not requested. |
| 13 | Maintain passing CI | **Partial / remote status unknown** | CI workflow includes blocking build, tests, device checks, and flow analysis. Deductive proof attempts are non-blocking. Current GitHub Actions status was not available during this review. |

## Local verification on this review

- Library build: passed.
- Unit suite: passed, including all 512 reference-model operations.
- RAM showcase: passed.
- File-device integration and process-crash checks: passed. These test process
  termination, not loss of physical power.
- Root SPARK flow: 29 checks passed.
- Instantiated Log/Store SPARK flow: 100 checks passed.
- Record-format all-mode proof: 198 checks passed.
- Instantiated Log/Store all-mode proof: not completed during this review; the
  last completed recorded run reports 20 unproved checks out of 456. See
  `proof-status.md` for the prior run details and reproducible commands.

## Summary

Of the 12 numbered requirements actually supplied, 8 are complete and 4 are
partial. Physical power-loss validation requires access to the intended board
and storage medium. Full Log/Store deductive proof and a verified current
GitHub Actions result remain outstanding.
