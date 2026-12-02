Run `node tools/physics/run.mjs` from the ree checkout to score the physics scenarios.

Each scenario builds the same scene in the ree emulator and in a playing Roblox client or server. A *take* is one Roblox recording. The checked-in fixtures contain at least two takes, so anyone with Node and a release build of ree can compare poses, velocities and events.

## Commands

| Command | Result |
| --- | --- |
| `node tools/physics/run.mjs` | Scores the corpus and prints the totals and worst case. |
| `node tools/physics/run.mjs capture` | Captures each new or changed scenario twice in one playing Studio session. |
| `node tools/physics/run.mjs capture seed/ball-drop --takes 3` | Replaces that scenario’s truth with three new takes. |
| `node tools/physics/run.mjs explain seed/ball-drop` | Shows ree and each Roblox take side by side at the first difference. |
| `node tools/physics/run.mjs perf` | Scores the corpus, measures tagged scenarios and obtains any missing Roblox timings in one exclusive session. |
| `node tools/physics/run.mjs capture --perf seed/ball-drop` | Refreshes the exclusive Roblox timing measurements for that scenario. |

Build the default executable with `cargo build --release --locked`. The runner looks in `target/release/`. Use `--ree <path>` for another build. Scenario arguments accept a group, a full name or a unique basename. A full run writes `tools/physics/scoreboard.md` and `tools/physics/scoreboard.json`. A selection prints its result. Use `--json <file>` or `--out <directory>` to save a selection.

## Write a scenario

Put a Luau file under `tools/physics/scenarios/<group>/`. The runner supplies `PH` to both engines. In the first comment, give the frame count and context. Optional tags are comma-separated. The optional Studio version accepts `0.747` or the full pinned build. Create the scene in code. The run starts at a Heartbeat, samples the initial state at frame 0, and samples each subsequent frame at PostSimulation.

```luau
-- physics: frames=90 context=server tags=flight studio-version=0.747
local brick = PH.part({ Name = "Brick", Position = Vector3.new(0, 40, 0), CanCollide = false })
PH.trace(brick)
PH.at(10, function() brick.AssemblyLinearVelocity = Vector3.new(12, 0, 0) end)
PH.run()
PH.note("end-height", brick.Position.Y)
```

- `PH.part(properties, parent?)` creates a Part, or the supplied `ClassName`, and sets its parent last. The default parent is Workspace.
- `PH.trace(part, label?)` records position, quaternion, linear velocity and angular velocity. `PH.traceModel` follows a model’s PrimaryPart or HumanoidRootPart. `PH.traceHumanoid` records state, floor material, movement direction and Jump. Give each traced item a unique label.
- `PH.at(frame, fn)` runs an action before that frame’s physics. `PH.watch(signal, label, formatter?)` records each firing and returns its connection. `PH.note(label, value)` records a value at the current frame. The runner flushes final notes when the scenario returns.
- `PH.frame()` gives the frame number. `PH.rng` is a fresh Random seeded with 1 for each run. Call `PH.run()` once. If you pass a count to `PH.run(frames)`, use the header’s count.
- `context=client` runs in a playing client. `server` runs in a playing server with character autoload disabled. `loopback` runs both sides. Use `--- server` and `--- client` on separate lines after any shared setup. Each side calls `PH.run()`. Use a replicated instance or a remote in the scenario to coordinate the two sides when its outcome depends on replication.
- The capture session reuses its worlds. The runner disconnects PH watches, removes the scene’s new roots, and restores gravity, the fallen-parts height and Workspace attributes. A scenario that changes other persistent service settings or creates its own tasks restores them before returning.

## Capture and compare

The reference build is Studio 0.747.0.7471481. The command checks the executable’s file version before launch, then checks the executable path, build and health in the native session result. Trace captures share the machine, even for scenarios tagged `perf`. Client-only scenarios can use up to four clients in one headless session. Server and paired scenarios share the server and run in sequence. Only a performance timing capture takes an exclusive slot. `--workers 1` uses one client for the batch. On another machine, set `REE_PHYSICS_QUEUE`, `REE_PHYSICS_SIM` and `REE_PHYSICS_STUDIO` to the queue script, session CLI and simulator’s Studio executable.

The capture worker records simulated and elapsed time for every PostSimulation frame on each side. In a shared session, a frame longer than 1/30 simulated second or 50 ms elapsed discards the whole take. The worker retries up to three times. Exclusive timing keeps the full run, including slow frames. Older fixtures recorded in exclusive sessions can lack the cadence series.

The shared workstation has these tools installed. A package can identify its captures in the queue, for example with `REE_PHYSICS_QUEUE_WHO=phys-scenarios-games`. The runner builds the binary place from the empty XML source before opening Studio.

The runner validates every take before replacing `tools/physics/expected/<group>/<name>.json`. A missing page, incomplete frame sequence, script error or unhealthy shutdown invalidates the capture. Each fixture identifies the Studio build, scenario and prelude. Changing either Luau file makes the fixture stale. Run `capture` to refresh it. Fixtures share repeated columns. Format 2 compresses float32 differences with Brotli and carries the corrections needed to reproduce each recorded decimal. Labels and event payloads remain readable. The combined budget is 20 MB. Set `REE_PHYSICS_TRUTH_CACHE` to a directory to retain raw records and per-frame wall intervals locally.

The scoreboard lists errors and divergences first. Position and velocity errors are Euclidean distances from take 1. Linear velocity is in studs/s and angular velocity in rad/s. Rotation error is the shortest angle between orientations. The JSON includes each label’s first frame past tolerance, maximum and final errors, Roblox’s spread, and matched event offsets in frames. A positive offset means ree fired later. The row’s `missing` array lists the engine members ree reported as missing. You can read it even before the first capture.

| Status | Test |
| --- | --- |
| Exact | Every scored component agrees with every take to one float32 unit in the last place. Quaternion angle uses a rounding allowance of 0.0000137°. |
| Within spread | Each value lies inside its observed range plus rounding. The rotation’s distance from every take fits the largest angle between takes. Categorical values must occur in a take. |
| Diverged | At least one value, event or outcome falls outside those limits. |
| Error | The run failed, the trace was incomplete, or current truth was unavailable. |

Add `chaotic` to the scenario’s header tags to compare each part’s final position, movement and settling. Movement means travel over 0.01 studs or rotation over 0.1°. Settling is the start of the final five or more consecutive frames at or below 0.01 studs/s and 0.01 rad/s. Four quarter-run means of squared linear speed describe how motion changed over time. The score also checks notes, event counts and payloads. The JSON retains trajectory errors and event offsets for diagnosis.

Add `perf` to the header tags to measure wall milliseconds per simulated second. The window starts at frame 1. For a scene with 600 frames of setup, add `perf-from=601` to the header to exclude them. Roblox timing begins after PreSimulation actions and ends before PostSimulation sampling. The raw capture retains each frame’s duration and available physics counters. The fixture records the minimum and maximum moving primitive count across that window.

The runner enables `--physics on` when the executable supports it. For `perf`, it sums the host time spent inside the solver across the declared frames. A skipped step contributes its measured entry cost. On older builds, ree repeats fresh scenes and reads wall milliseconds from the sampled physics zone. The ratio divides the median ree time by the median Roblox time. A ratio of 0.25 means four times as fast. Timing a diverged scene describes the work that build performed.

`node --test tools/physics/test.mjs` tests the trace format and comparison rules. `node tools/physics/run.mjs --ci` checks scenarios that matched on the saved scoreboard or in `tools/physics/known.json`. That file also records measured gaps. When a gap scores exact or within spread, move its name into `matched`. Commit a new scenario with its two measured takes. The next full run records its parity result in the scoreboard. When the executable accepts `--physics on`, CI also checks newly captured traces for errors.
