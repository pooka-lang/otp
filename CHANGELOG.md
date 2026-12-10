# Changelog

## 1.4.0 - 2026-12-10

- Add `pooka/otp/dictionary`: typed `Entry` values in the calling process's dictionary, found by label, with `get`, `put` and `erase` that answer the replaced value, `restore`, and `scoped`, which puts the previous value back even when the work crashes or the process exits. Labels never become atoms and never meet other dictionary keys.
- Add `persistent.named`, a slot found by its label from any process on the node, and `Slot.once`, which returns the stored value or makes and stores it under a node-local lock, so concurrent first callers run `make` once. A crashing `make` leaves the slot empty and unlocked.
- Add `otp.stop`, which ends a process with reason `shutdown`, and `otp.shutdown`, which ends the calling process with it. Linked processes stop with the same reason and no crash report is logged.

## 1.3.0 - 2026-12-07

- Add `pooka/otp/atomics`: a shared 64-bit `Counter` with `get`, `set`, `add`, `add_get`, `exchange` and `compare_exchange`, safe to update from many processes at once.
- Add `pooka/otp/persistent`: typed `Slot` values in persistent term storage, read without copying by every process on the node.
- Add `pooka/otp/group`: typed process groups across connected nodes, with topics joined by name, one `inbox` subject per group, `broadcast`, and `broadcast_within` to skip members that fell behind.
- Add `pooka/otp/system`: the release, node name, uptime and schedulers, typed `counts`, `memory` and `load`, process listings and `process_info` without state or messages, running applications, and the versions and `priv` directories of installed applications.
- Write every documentation example as a complete program that runs as written. The `otp`, `ets`, `server`, `statem`, `supervisor` and `application` examples gained `module main`, missing imports, and the definitions they used but never showed. The actor example now makes its `Key` once, since each `otp.key` call makes a new one.

## 1.2.0 - 2026-11-22

- Add typed `gen_statem` processes with supervisor integration, postponed events, and OTP timers.
- Add typed ETS tables with access modes, atomic updates, bounded scans, and ownership transfer.

## 1.1.0 - 2026-11-20

### Fixed

- Allow typed calls to remote subjects and server handles. Resolve remote process addresses without a local-only liveness check; monitors report process exits and node disconnections.

- Store typed keys in owner-scoped ETS slots rather than persistent terms. Keys remain shareable across processes, and storage is reclaimed when their creating process exits (#1).

## 1.0.0 - 2026-11-15

- Initial release.
