# File-device process-crash checks

`devices/file/crash_test.sh` runs the file-backed driver at two controlled
points, kills the process, and opens the file in a fresh process.

1. In the before-sync case, the driver pauses after the record write reaches
   the file device and before `Sync` runs. Recovery must preserve the
   previously synchronized baseline. The pending record may or may not be
   present: killing a process does not clear the operating system's file
   cache.
2. In the after-sync case, the file device's `Sync` has completed and the
   driver pauses before `Put` returns. Recovery must find both the baseline
   and the pending record.

The driver creates a marker at each pause so the script can kill the exact
process at the selected point. It creates a fresh test file for each case
and removes its temporary directory at the end.

The harness passed in the review branch's GitHub Actions run. It demonstrates
process termination and recovery on the host file system.
It does not simulate removal of power, loss of the operating system's cache,
controller behavior, or the durability of an SD card or flash device. It is
not a formal proof. The script has not been run locally because Alire and
the Ada compiler are unavailable here.
