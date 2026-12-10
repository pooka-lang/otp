# Module guide

## Processes and messages

Use `pooka/otp` for typed mailboxes and process lifecycle operations. A `Subject(m)` accepts messages of type `m`. Any process holding the subject can send to it, and the owner reads from it with `receive` or `receive_forever`.

```pooka
module main

import pooka/otp

main() {
  let inbox: otp.Subject(String) = otp.new_subject()
  let _ = otp.spawn(fn() { otp.send(inbox, "hello") })
  assert otp.receive(inbox, 1000) == Some("hello")
}
```

- Use `call` when you need a reply. Its request builder receives a reply subject, and the caller gets a typed timeout or process-down error if the request fails. Late replies after a timeout are dropped.
- Use `schedule` when you need a timer handle to cancel a delayed message. Use `send_after` when you can leave the message scheduled.
- Use `stop` to end a process with reason `shutdown`, or `shutdown` to end the calling one. Supervisors use this reason for an orderly stop, so linked processes stop with it and nothing logs a crash report. `kill` cannot be trapped and reaches linked processes as `killed`.
- Use `monitor` and `wait_down` when you need to observe another process exiting. A monitor reports the exit without linking the lifetimes of the two processes.
- Create each typed `Name` or `Key` once and retain it across worker restarts. Making another with the same label creates a fresh identity. Values stored under a key are reclaimed when the key's creator exits.

[Processes and messages API](module-pooka@otp.html)

## Servers

Use `pooka/otp/server` for a process that handles one typed protocol and keeps state between messages. The `spec` initializer sets up that state, and each handler returns `next`, `stop`, or `fail`. A class that implements `server.Handler` can supply the callbacks through `from_handler`.

```pooka
module main

import pooka/otp.{Subject}
import pooka/otp/server

main() {
  let spec = server.spec(fn(_) { Ok(0) }, fn(count: Int, reply: Subject(Int)) {
    otp.send(reply, count)
    server.next(count + 1)
  })
  let assert Ok(counter) = server.start(spec)
  assert server.call(counter, fn(reply) { reply }, 1000) == Ok(0)
  assert server.call(counter, fn(reply) { reply }, 1000) == Ok(1)
  server.shutdown(counter)
}
```

Use `continue_with` for work that should run before the next mailbox message, and `next_with_timeout` with an idle handler for work after a quiet period. Give a supervised server a `Name` with `with_name` and call `server.named` when clients should keep reaching it after a restart.

[Server API](module-pooka@otp@server.html)

## State machines

Use `pooka/otp/statem` when the same message means different things in different phases. Keep the phase separate from the data. `stay` updates data within a phase, and `transition` changes the phase. OTP retries postponed messages after the phase changes.

For example, a connection might postpone a write during its handshake and handle it after entering the ready phase. A transition can also queue an `internal` message for immediate follow-up work. Supply these actions with `with_actions`.

| Timer | When it fires |
| --- | --- |
| `event_timeout` | When no other event arrives before the deadline. |
| `state_timeout` | When the deadline passes without a phase change. |
| `named_timeout` | When its deadline passes, even if the phase changes. Scheduling the same name replaces the previous timer. |

Use `send` or `call` to interact with a machine, and `supervisor.statem` to run it as a supervised child. A spec can register a typed name or install an `on_stop` hook.

[State machine API](module-pooka@otp@statem.html)

## Supervisors

Use `pooka/otp/supervisor` to manage worker lifetimes. A supervisor starts children in the order listed in its spec. Use `server`, `statem`, `actor_child`, or `nested` for the corresponding child type. Use `worker` when you already have a function that starts a linked process and returns its PID.

| Strategy | What restarts |
| --- | --- |
| `OneForOne` | The failed child. |
| `OneForAll` | All children. |
| `RestForOne` | The failed child and those listed after it. |

Use `with_restart` on each child to choose when it restarts. A permanent child always restarts, a transient child restarts after an abnormal exit, and a temporary child never restarts. Use `with_intensity` on the supervisor spec to cap restarts in a given period. For a running tree, `children` and `counts` show what is running, and `add`, `terminate`, `restart_child`, and `delete` manage individual children.

[Supervisor API](module-pooka@otp@supervisor.html)

## Applications

Use `pooka/otp/application` when a whole supervision tree should have a name and start or stop as a unit. Pass `application.start` a function that starts the top supervisor. OTP registers the application at runtime, and `application.stop` shuts down its tree.

```pooka
module main

import pooka/otp/application
import pooka/otp/supervisor.{Strategy}

main() {
  let assert Ok(_) = application.start("bakery", "Bread, on time", fn() {
    supervisor.start(supervisor.spec(Strategy.OneForOne, []))
  })
  application.stop("bakery")
}
```

Use `application.running` to list the applications running on the node, including Erlang's own applications.

[Application API](module-pooka@otp@application.html)

## ETS tables

Use `pooka/otp/ets` for typed, in-memory tables shared by processes on one BEAM node. A set keeps one value per key, an ordered set sorts keys, and bags can hold several values per key. A duplicate bag can also store the same row more than once.

```pooka
module main

import pooka/otp/ets

main() {
  let assert Ok(table) = ets.create(ets.Kind.Set, ets.Access.Private)
  assert ets.insert(table, "chapter", 1) == Ok(Nil)
  assert ets.increment(table, "chapter", 1, 0) == Ok(2)
  assert ets.take(table, "chapter") == Ok([2])
  assert ets.drop(table) == Ok(Nil)
}
```

- Use `Private` for owner-only access, `Protected` for shared reads with owner-only writes, and `Public` when multiple processes need to write. `create_with` lets you configure concurrency and compression.
- Use `insert_new` to claim an absent key, `compare_exchange` to replace a matching value, and `take` to remove a key and read its values in one operation. An empty lookup returns `Ok([])`; an unavailable table or denied operation returns `Error`.
- Use `scan` and `resume` to read one batch at a time, or `fold` to reduce rows. These traverse the live table, so concurrent writes can affect what you see.
- The creating process owns the table. When it exits, ETS deletes the table unless a live heir inherits it. Use `set_heir` to arrange inheritance or `give_away` to transfer ownership immediately.

[ETS API](module-pooka@otp@ets.html)

## Atomic counters

Use `pooka/otp/atomics` for an integer that many processes update at once without a server in between. Each operation is one atomic step on a 64-bit signed value, and every process on the node sees it at once.

```pooka
module main

import pooka/otp/atomics

main() {
  let running = atomics.counter()
  let admitted = running.add_get(1) <= 8
  assert admitted
  running.add(-1)
  assert running.compare_exchange(0, 5) == Ok(Nil)
  assert running.exchange(0) == 5
}
```

- Use `add_get` to take a place under a limit: the new value comes back in the same step, so two processes cannot both see the last free place. Give the place back with `add(-1)`.
- Use `exchange` to read and reset a tally, and `compare_exchange` to change a value only when it still holds what you expect.
- Values wrap around past the 64-bit limits. A counter cannot be sent to another node.

[Atomics API](module-pooka@otp@atomics.html)

## Persistent values

Use `pooka/otp/persistent` for a value that every process reads often and almost nothing writes: settings, compiled templates, lookup tables. Reading a slot copies nothing, however large the value. Writing is expensive, because every process on the node must check whether it still uses the old value.

```pooka
module main

import pooka/otp/persistent

main() {
  let limits: persistent.Slot(List(Int)) = persistent.slot("limits")
  limits.put([10, 100, 1000])
  assert limits.get() == Some([10, 100, 1000])
  assert limits.erase()
  assert limits.get() == None
}
```

- Store values at startup or after a reload, not on every request.
- Each slot from `slot` is a fresh identity. Create it once and pass it on; two slots with the same label never share a value.
- When there is no place to pass a slot around, `named` finds a slot by its label instead. Every caller must expect the same type, which the compiler cannot check, so use labels your module owns and never build one from outside input.
- `once` returns the stored value or makes and stores it. Concurrent first callers wait for a single `make` and all get its value.
- A stored value outlives the process that stored it. Erase it when it is no longer needed.

[Persistent API](module-pooka@otp@persistent.html)

## Process dictionary entries

Use `pooka/otp/dictionary` for state about the work one process is doing now, such as the request it is handling, when passing it through every function in between is impractical. Each process sees only its own value.

```pooka
module main

import pooka/otp/dictionary

main() {
  let request: dictionary.Entry(String) = dictionary.entry("my_app/request")
  let seen = request.scoped("GET /", fn() { request.get() })
  assert seen == Some("GET /")
  assert request.get() == None
}
```

- `put` and `erase` answer the value they replaced, and `restore` puts it back.
- `scoped` stores a value while some work runs and puts the previous one back afterwards, also when the work crashes. This matters when a process is reused for more than one piece of work.
- Entries are found by label, like named persistent slots: give each label one type, and prefer arguments or `otp.Key` when you can.

[Dictionary API](module-pooka@otp@dictionary.html)

## Process groups

Use `pooka/otp/group` to send one message to every process that joined a topic, on this node or any connected one. A `Group(m)` is a family of topics carrying messages of type `m`. Make it once with `new` and pass it to publishers and listeners. A member reads every topic of a group from one subject, `inbox`.

```pooka
module main

import pooka/otp
import pooka/otp/group

main() {
  let rooms: group.Group(String) = group.new("rooms")
  group.join(rooms, "lobby")
  assert group.broadcast(rooms, "lobby", "hello") == 1
  assert otp.receive(group.inbox(rooms), 1000) == Some("hello")
  group.leave(rooms, "lobby")
}
```

- A process that exits leaves its topics on its own. Joining twice is the same as joining once.
- Use `broadcast_within` to skip local members whose mailboxes already hold too many messages. The skipped members come back in `Delivery.slow`, so you decide what happens to a client that fell behind.
- Groups use OTP's `pg`. Each node starts the service the first time it uses a group, and members on another node appear once that node has used it too.

[Group API](module-pooka@otp@group.html)

## Runtime information

Use `pooka/otp/system` to read what the running BEAM knows about itself: its release, memory, load, processes and applications. Each call reads the current state once and returns plain values for a dashboard, a health check or a log line.

```pooka
module main

import pooka/otp
import pooka/otp/system

main() {
  let memory = system.memory()
  let counts = system.counts()
  assert memory.total == memory.processes + memory.system
  assert counts.processes <= counts.process_limit
  let assert Some(me) = system.process_info(otp.me())
  echo #(system.release().otp, me.memory, system.load().run_queue)
}
```

- `process_info` gives a process's name, memory, reductions, queue length, status and current function. It never shows the process's state, messages or arguments, and it answers `None` for a process on another node.
- `application_version` and `private_directory` find installed applications by name, started or not. A name becomes an atom only once its `.app` file is found.

[System API](module-pooka@otp@system.html)
