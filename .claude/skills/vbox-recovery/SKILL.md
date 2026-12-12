---
name: vbox-recovery
description: Restore an assigned disposable VM or coordinate recovery after a suspected shared VirtualBox/VBoxSVC failure.
---

# VBox recovery

Agents may freely change, power off, restore, and experiment inside
their assigned disposable test VM. Do not add task-board, evidence, role, or
approval gates to routine operations on that VM. Agent A owns `target-desktop`,
agent B owns `target-desktop-2`; `oem-test` needs an explicit task assignment.
Use the full VM name.

## Restart: cold cycle

A restart of `target-desktop` or `target-desktop-2`, the "natural boot" of a
target verification included, is a cold cycle (C's rule, 2026-10-08):

1. `sudo systemctl poweroff` over ssh, or `guest_shutdown_ssh`.
2. `wait_for_state` poweroff.
3. `start_vm`, headless (the default). Never pass `mode="gui"`.

Do not restart with `systemctl reboot` inside the guest: both Guru
Meditations (2026-10-02, 2026-10-08) followed a guest reboot. Their cause is
not known, and the guest reboot has not been tried again since.

Exception: a task whose subject is the reboot path itself may reboot the
guest, on C's word recorded in the task card. A reboot request that a logind
block inhibitor stops before the machine resets needs no exception.

Since the server update of 2026-10-09 the vbox server waits before every
mutating call until the machine is off and its session is released, and
refuses, starting nothing, when it is not. No manual wait or sleep between
the calls is needed. On that refusal or a LockMachine error, run
`diagnose_vm` once; do not retry in a loop.

If the VM shows `aborted` or a Guru Meditation: record the time, stop, and
tell C. Do not start or restore it. The next start rotates `VBox.log`, and
May copies the log first.

Cold-cycle a target that sat for days before measuring on it, and check its
clock: on 2026-11-29 `target-desktop-2` was 40 days behind.

## Planned restore

1. Shut down the guest cleanly with its SSH session or `guest_shutdown_ssh`.
2. Wait until VirtualBox reports the VM powered off; check that the VBox server
   still responds.
3. Issue one `restore_snapshot` call and wait for it to finish. Do not repeat
   an ambiguous or failed restore.
4. Boot the VM and verify a fresh boot, expected package versions, and (for a
   clean rollback) that `~/.dirty` is absent. A `current_snapshot` value alone
   does not prove the restore completed.

## The server is missing in one session

A `vbox` server marked failed at session start may be only this session's
lost connection, not a dead server. Probe it from builder:
`curl -s -m 5 -o /dev/null -w '%{http_code}' http://192.168.56.1:8765/mcp`.
`400` to this bare GET means the server is alive. Then this is not a shared
backend failure: tell C that the server is up and this session lost its
connection; C asks May for `/mcp` -> reconnect. A session does not retry by
itself.

## Suspected shared backend failure

Treat VBoxSVC hangs, a backend crash, `list_vms` failures, or an ambiguous
restore timeout as a shared-host incident, not a guest-only problem:

- Stop VBox calls from all sessions, including calls for other VMs.
- Do not retry the restore, kill or restart VBoxSVC/VirtualBox, or reboot the
  builder. The builder runs inside the same VirtualBox host.
- Notify the coordinator, May, and the other VM operator with the exact failed
  call and observed error.
- Once the backend responds again, inspect `server_status`, `list_vms`, and the
  affected VM's state before deciding on one recovery action.

This protocol coordinates access to shared host infrastructure. It is not an
ACL on an agent's disposable VM. See `docs/TWO-AGENTS.md` for machine ownership
and coordination details.
