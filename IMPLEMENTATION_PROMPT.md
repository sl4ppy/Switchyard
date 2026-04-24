# Switchyard: Implementation Prompt for Claude Code

You are implementing **Switchyard**, a plan-then-execute spatial puzzle game built in Godot 4.x with GDScript. Work through this prompt methodically, phase by phase. Do not skip phases. Do not improvise architecture. The Game Design Document is your authoritative source of truth for every decision; this prompt tells you the order and safety rails.

---

## 0. Before you write a single line of code

### 0.1 Read the GDD

Open and fully read `docs/switchyard_gdd.md` before anything else. The entire design, architecture, data schemas, and acceptance criteria are defined there. If you find yourself making up a behavior that the GDD does not specify, stop and ask me. Do not fill in gaps with "reasonable defaults."

Key sections you will reference constantly:
- **Section 4**: the seven primitives (mechanics)
- **Section 6**: systems architecture
- **Section 7**: simulation model (tick order is load-bearing)
- **Section 8.3**: level JSON schema (note: `max_ticks` field is required for stranded detection)
- **Section 9.14**: design tokens (use these; no raw hex values in UI code)
- **Section 10.3 and 10.4**: running-phase input lock and overlay click-through defense
- **Section 12.0**: coordinate system reference (axes, directions, pivot convention). READ THIS FIRST before any tile scene work.
- **Section 12**: project structure, scene tree, Godot specifics
- **Section 12.3**: asset discovery protocol (note: material approach legend determines your color-swap strategy)
- **Section 13**: save and persistence

### 0.2 Ground rules

1. **Simulation is pure.** The `Simulation` class is `RefCounted`, not a `Node`. It never references the scene tree, never loads resources, never emits Godot signals that the view layer is the only consumer of. Signals come from the simulation as data events, received by the view layer. If you find yourself importing `preload()` in simulation code, you are doing it wrong.
2. **Determinism is non-negotiable.** No `randi()`, no `randf()`, no `Time.get_ticks_msec()` in simulation logic. Animation timings are the only place wall-clock time is allowed.
3. **Use DesignTokens everywhere.** Every color reference in UI or scene code pulls from `scripts/systems/design_tokens.gd`. Zero raw hex values in consuming code. If DesignTokens is missing a semantic you need, add it to DesignTokens first, then use it.
4. **Follow the tick order of operations exactly.** Section 7.1 defines six steps in strict order. If paint tiles fire after triggers, or if destination arrival is checked before tile effects resolve, puzzles will silently produce wrong results. This is the most common source of bugs in this kind of engine. Do not helpfully re-run the signal-hold check after tile effects within the same tick; doing so collapses the T+1 rule and breaks puzzle determinism.
5. **Coordinate system is authoritative.** GDD Section 12.0 defines axes, directions, grid-to-world mapping, and pivot conventions. Every tile scene and every simulation path calculation must conform. Directional math uses the `Directions` helper class and per-tile lookup tables, never runtime trigonometry.
6. **Pivot normalization is mandatory and measured.** Every tile scene uses the three-node structure from Section 12.0 (TileRoot, MeshOffset, MeshInstance3D). Compute the offset from the mesh's AABB; do not eyeball it. The Phase 2 dev test scene must include visible debug markers against which pivot correctness is verified. A mis-aligned rail is a ship-blocker.
7. **Running-phase input lock is driven by phase transitions, not buttons.** Per GDD Section 10.3, there is exactly one `_apply_phase(new_phase)` method on the ViewController. Every return to `planning` phase routes through this method. Do not scatter `input_ray_pickable` assignments across button handlers; you will forget one.
8. **Overlays block clicks.** Every overlay scene needs a full-screen `ColorRect` with `MOUSE_FILTER_STOP` as its first child, per GDD Section 10.4. This is not optional.
9. **Stranded detection uses `max_ticks` with hard fallbacks.** Per GDD Sections 7.6 and 8.3: if the level JSON omits `par_ticks`, default to 50. If it omits `max_ticks`, default to `max(par_ticks * 3, 100)`. Always emit a console warning when a fallback is applied. A malformed level must never cause an infinite simulation.
10. **Tween duration locks to tick duration exactly.** Never compute tween timing from frame delta or real time. Per Section 12.5, tick duration is the only input. Curves use two-stage tweens to prevent corner-cutting visual artifacts.
11. **No em dashes, no double hyphens, no single hyphens used as dashes** in any markdown, code comment, or docstring. Use sentences, semicolons, parentheses, or split into two sentences.
12. **When in doubt, stop and ask.** Do not guess at asset layouts, do not invent primitives, do not add features not in the GDD.

### 0.3 Scope awareness

The goal is to complete **Phases 0 through 11** of this prompt in one working session. Phase 12 (level authoring) is intentionally human work and is explicitly not your responsibility beyond producing seed/test levels.

If you hit a blocker in any phase, stop at the next natural stop point and surface the blocker with enough context for me to decide. Do not work around blockers silently.

### 0.4 Progress documentation and resumability

This is a multi-hour, multi-phase build that may span multiple sessions. Claude Code context runs out, network drops happen, real life interrupts. You MUST maintain a progress log so we can pause and resume without losing state. The log lives at `docs/implementation_log.md` and is authoritative: when resuming, you read it first, before touching any code.

#### Why this matters

Resuming without a log means asking me what was last done, which I will not always remember accurately. Asking git is better than asking me, but git commits alone lose the intent behind decisions (why Option B was chosen over Option C, what the asset manifest told us, what is currently blocked). The log holds the narrative; git holds the artifacts.

#### Log structure

Create `docs/implementation_log.md` as the very first artifact of Phase 0, before the asset manifest. Use this structure:

```markdown
# Switchyard Implementation Log

**Phase Status**

| Phase | Status | Started | Completed | Notes |
|---|---|---|---|---|
| 0 | In Progress | YYYY-MM-DD HH:MM | | |
| 1 | Not Started | | | |
| 2 | Not Started | | | |
| 3 | Not Started | | | |
| 4 | Not Started | | | |
| 5 | Not Started | | | |
| 6 | Not Started | | | |
| 7 | Not Started | | | |
| 8 | Not Started | | | |
| 9 | Not Started | | | |
| 10 | Not Started | | | |
| 11 | Not Started | | | |
| 12 | Not Started | | | |

Status values: Not Started, In Progress, Blocked, Complete, Skipped.

**Current Session**

- Session started: YYYY-MM-DD HH:MM
- Currently working on: Phase N, task N.M (brief description)
- Last successful step: what you just finished
- Next planned step: what you were about to do when the session ended

**Open Blockers**

(Dedicated section. Empty if nothing is blocked. Each blocker is dated, references the phase/task, and states the question clearly with all context I need to answer.)

**Decision Log**

(Architectural or implementation choices not explicitly specified by the GDD. Each entry is dated, references the phase/task, states the decision made, and explains why. Example: "2026-04-24 Phase 0: Chose Option C visibility toggling for train color swap. Manifest revealed all train meshes use baked palette textures, so Option B albedo override would require shader work that exceeds jam scope.")

**Phase Detail**

(Running narrative per phase, written as phases are completed. Each phase gets a subsection with: final deliverables list, any deviations from the GDD or prompt, notable implementation notes for anyone reading the code later, any TODOs left behind.)
```

#### Update cadence

Update the log at these specific moments. Do not update on a time schedule.

1. **Start of session.** Timestamp the "Session started" field. If this is a resume, read the entire log first to understand state.
2. **Start of a phase.** Flip the phase table row to "In Progress" with start timestamp. In the Current Session section, name the phase and its first task.
3. **End of each task within a phase.** Update "Last successful step" and "Next planned step." If a commit was made, note its hash briefly.
4. **End of a phase.** Flip the phase table row to "Complete" with completion timestamp. Write the phase's subsection under "Phase Detail" listing deliverables, deviations, and notes.
5. **On hitting a stop-and-ask gate.** Append to "Open Blockers" with full context: what you tried, what you are asking, what options you see. Flip the phase status to "Blocked."
6. **When making a non-trivial decision.** Append to "Decision Log." Non-trivial means any choice not explicitly dictated by the GDD or prompt.
7. **End of session (including when context is running low).** Update "Current Session" so the log reflects exactly where you stopped. Assume the next session starts from whoever reads this cold.

#### Commit discipline

Every phase completion is a commit. Every blocker is a commit. Every non-trivial decision that changes project state is a commit. Prefer more small commits over fewer large ones; an interrupted session with ten small commits is trivial to resume, while one with two giant commits is not.

Commit messages reference the phase: `[Phase 3] Implement tick engine`, `[Phase 3] Add deterministic smoke test`, `[Phase 6] Resolve pivot offset on curve tiles`. This makes `git log` readable as a progress trace.

Also commit the log itself after every meaningful update: `[Log] End Phase 2`, `[Log] Record blocker on trigger wiring`.

#### Resume protocol

When you open a session that is NOT the first one (i.e., `docs/implementation_log.md` already exists), these are your very first actions, before anything else:

1. Read `docs/implementation_log.md` completely.
2. Read `docs/asset_manifest.md` if it exists.
3. Run `git log --oneline -20` to see recent commit history.
4. Run `git status` to see if there is uncommitted work in progress.
5. Summarize back to me what you understand the current state to be, and confirm with me before proceeding, in case the log is stale or git diverged from it.

Do not start coding on a resume until I have confirmed the state. This takes two minutes and prevents hours of unraveling mistakes.

#### Context-exhaustion protocol

If you notice your available context running low mid-phase, do NOT try to push through to phase completion. Instead:

1. Stop at the next task boundary (not mid-function, not mid-scene).
2. Commit whatever is in a working state with a clear `[WIP] Phase N: <what's done>` message.
3. Update "Current Session" in the log with precise resume instructions.
4. Tell me the session is ending and summarize state.

An interrupted phase with a clean handoff resumes in minutes. An interrupted phase with half-broken code and no log update takes hours to untangle.

#### Handoff integration

Phase 12's `docs/handoff.md` pulls heavily from this log. By Phase 12, the log should be rich enough that the handoff doc is mostly reorganization rather than a from-scratch write. Keep the log clean enough that you (or a human) could produce the handoff by copy-editing it.

---

## Phase 0: Asset inventory and manifest

**Goal.** Produce `docs/asset_manifest.md` before touching Godot.

**Tasks.**
1. Recursively enumerate `assets/vehicles/` and `assets/terrain/`.
2. For each `.gltf` file, parse the JSON and report: node names, mesh vertex counts, materials (names, whether they have baseColorTexture, whether they have vertex colors), and any relevant sub-node structure (for example, a "wheels" node on trains).
3. **Classify each asset's material approach** per GDD Section 12.3.1 legend: "palette texture", "vertex colors", or "albedo only." This classification determines the color-swap strategy you will implement in Phase 6.
4. For each mesh, extract the bounding box from the accessor min/max fields and note: is the pivot at origin? Is scale roughly 1.0 per tile? Is the footprint 1m cubed or something else?
5. Fill in the manifest template per GDD Section 12.3.1 with every file catalogued. Include the Material Approach column; do not skip it.
6. Assess coverage against the seven primitives (Section 4) and produce the coverage list per GDD Section 12.3.1.
7. Resolve the color palette per GDD Section 9.14.5 and Section 12.3.3. Identify which train colors have meshes and which will require material override. State the color-swap approach you intend to use in Phase 6 based on the material classifications.

**Stop condition.** If fewer than three of the primitives (track_straight, track_curve, any train) have usable assets, stop and surface this to me before proceeding. The game cannot ship without at least those three.

**Deliverable.** `docs/asset_manifest.md` committed, with a written "Go / No-Go" recommendation at the bottom.

---

## Phase 1: Project scaffolding

**Goal.** A Godot 4.x project that opens cleanly, with full folder structure and configured autoloads.

**Tasks.**
1. Create `project.godot` at the repo root. Set application name to "Switchyard", main scene to `res://scenes/main.tscn` (you will create this stub shortly).
2. Create the complete folder structure from GDD Section 12.2. Include every folder, even if empty.
3. Create stub autoload scripts:
   - `scripts/systems/game_state.gd`: minimal `Node` class with a `phase: String` property (values: "planning", "running", "success", "failure"), a `phase_changed(new_phase: String)` signal, and a `set_phase(new_phase)` setter that updates the property and emits the signal. This signal is what the ViewController subscribes to for `_apply_phase` per GDD Section 10.3. Per-level data (current level ID, progress) can be stubbed with TODO comments.
   - `scripts/systems/scene_manager.gd` (full implementation per GDD Section 12.8)
   - `scripts/systems/audio_manager.gd` (stub `Node` class for now)
4. Register the three autoloads in `project.godot` per GDD Section 6.2.
5. Configure the input action map per GDD Section 12.9. All actions, all bindings. Debug actions included.
6. Create `scripts/systems/design_tokens.gd` in full per GDD Section 9.14.2. All constants defined.
7. Create `scripts/simulation/directions.gd` in full per GDD Section 12.0. The `Directions` class with constants, OFFSETS dictionary, and helper methods. This is referenced by every tile script from Phase 2 forward.
8. Create a minimal `scenes/main.tscn` containing a single `Node` root that will be replaced when the game starts. This is just so the project opens without errors.
9. Create an empty `.gitignore` with Godot-appropriate exclusions (`.godot/`, `*.import` is debatable; default to keeping `.import` out of VCS in this case since assets are already in repo).

**Verification.** Open the project in Godot. It should load without errors. The autoloads panel should show all three. The input map should show all configured actions.

**Deliverable.** A project that opens in Godot 4.x with zero errors and zero warnings (or, warnings only about empty autoload stubs).

---

## Phase 2: Tile base class and one reference tile

**Goal.** Prove out the tile-scene pattern with a single primitive before building all seven.

**Tasks.**
1. Implement `scripts/tiles/tile.gd` exactly per GDD Section 4.8. Base class extending `Node3D`, with `tile_id`, `grid_position`, `orientation`, signals, and virtual methods.
2. Build `scenes/tiles/track_straight.tscn` using the three-node structure from GDD Section 12.0 (TileRoot / MeshOffset / MeshInstance3D, plus Area3D). Follow the pivot normalization procedure exactly: measure the glTF AABB, compute the MeshOffset translation, apply once at scene-creation time.
3. Implement `track_tile.gd` with a `LOCAL_CONNECTIONS` constant per GDD Section 12.0 (lookup table mapping orientation to the pair of connected edges). `get_exit_direction()` consults this table. Do NOT compute rotations at runtime with trigonometry.
4. Build `scenes/tiles/track_curve.tscn` similarly, with its own `LOCAL_CONNECTIONS` lookup table for the curve geometry and its own MeshOffset based on its measured AABB.
5. Write a throwaway test scene `scenes/dev/tile_test.tscn` with a 3x3 grid of track pieces arranged in a small loop. Use all four orientations for both straight and curve pieces to exercise the lookup tables. **Include 1m cubed debug markers at each tile position at Y=0** (procedural `MeshInstance3D` with `BoxMesh`, in `SURFACE_TERTIARY` color at 40% alpha). These are the pivot verification fixtures per GDD Section 12.0. A correctly-normalized tile mesh sits on top of its marker without clipping or floating.

**Pivot verification.** Per the Phase 0 manifest, confirm tile pivots are at the tile center at ground level. If pivots are anywhere else (corner, top, offset), adjust by wrapping the MeshInstance3D in a parent `Node3D` that offsets the mesh into position relative to the Tile root. Do this consistently for every tile scene from here on.

**Stop condition.** Before proceeding to Phase 3, surface a screenshot (or written description if you cannot screenshot) of the test scene showing track pieces sitting correctly on top of the debug markers. Explicitly confirm that pivot normalization is visually correct. I want to verify the visual feel and pivot behavior before we invest in the rest.

**Deliverable.** Tile base class, two track scenes, one test scene.

---

## Phase 3: Simulation core

**Goal.** A pure-logic simulation that can run a tick-by-tick resolution of a level without any Godot nodes.

**Tasks.**
1. Implement `scripts/simulation/level_definition.gd`. A `RefCounted` class holding parsed level JSON data: grid dimensions, tile list, train list, queue gap, trigger links, `max_ticks`. **Apply the fallbacks from GDD Section 8.3** at parse time: default `par_ticks` to 50 if missing, default `max_ticks` to `max(par_ticks * 3, 100)` if missing, emit a console warning in either case.
2. Implement `scripts/simulation/simulation.gd` per GDD Section 7.2. `RefCounted`. Full API: `_init`, `set_tile_state`, `start_run`, `advance_tick`, `reset_run`, `reset_level`.
3. Implement `scripts/simulation/path_resolver.gd` per GDD Section 7.5. Pure function `compute_next_position(train, level)` returning next position or a failure dict.
4. Implement the tick engine inside `simulation.gd` per GDD Section 7.1 in exact order:
   1. Resolve departures.
   2. Resolve signal holds (reads state at START of tick, before any effects fire this tick).
   3. Advance trains.
   4. Resolve tile effects (paint, then trigger, then destination).
   5. Resolve failures (collision, wrong destination, dead end).
   6. Increment tick. If `tick >= max_ticks` and not all trains have arrived, emit `run_failed` with type `"stranded"`.

   Read the worked trigger-to-signal example in GDD Section 7.4 before writing this. Trigger-opens-signal-with-train-waiting is a scenario you WILL get wrong if you are not careful about step ordering.
5. Emit the simulation signals per GDD Section 6.3: `tick_resolved`, `run_succeeded`, `run_failed`, `train_moved`, `train_color_changed`, `tile_state_changed`. Simulation declares these as signals on itself; view layer subscribes.
6. **Queued trains.** Implement per GDD Section 3.2: queued trains do not exist in the simulation state until their `departure_tick`. They are not in the `trains` array at tick 0; they are held in a separate `pending_departures` queue and inserted into `trains` when their departure tick arrives. The visual "parked" rendering is a View-layer concern and is NOT the simulation's responsibility.

**Verification.** Write `scripts/dev/sim_smoke_test.gd` that:
- Constructs a minimal hand-built LevelDefinition (2 colors, 1 switch, 2 destinations).
- Runs the simulation to completion.
- Prints each tick's state.
- Runs the same simulation twice with identical configuration and asserts byte-equal results (determinism check).

**Deliverable.** Simulation that passes the smoke test. Output from two identical runs must be identical.

---

## Phase 4: All remaining tile types

**Goal.** Every primitive from GDD Section 4 implemented as a tile scene.

**Tasks.** For each primitive, produce `scenes/tiles/<name>.tscn` and `scripts/tiles/<name>_tile.gd`:

1. `switch` (standard). Two-state toggle. Click handler emits `state_changed`.
2. `color_switch`. Same as switch, plus a `color` property. Routing is delegated to the simulation, not the scene.
3. `one_way`. Has `allowed_direction`. Not clickable.
4. `paint`. Has `output_color`. Not clickable. Color swap is done in simulation; view layer observes `train_color_changed`.
5. `trigger`. Has `linked_element_id` and `symbol`. Not clickable.
6. `signal`. Has `state` and `initial_state`. Not clickable (player affects it only via triggers).
7. `start`. Has trains list. Not clickable. Train departure queue behavior is handled by simulation.
8. `destination`. Has `color`. Not clickable.

Each scene uses assets from the manifest if available, or a composited fallback (track piece + procedural indicator mesh) if not, per the manifest's "gaps" resolution plan.

For the color chips, trigger symbols, and signal indicators, use Godot's `Label3D` or small `MeshInstance3D` boxes. They do not have to be beautiful; they have to be readable.

**Deliverable.** All nine tile scenes plus scripts. Each scene loadable individually in Godot without errors.

---

## Phase 5: Level loader

**Goal.** Parse level JSON files per GDD Section 8.3 and instantiate a playable board.

**Tasks.**
1. Implement `scripts/simulation/level_loader.gd`. Static methods:
   - `load_level(path: String) -> LevelDefinition`
   - `instantiate_board(level: LevelDefinition, board_root: Node3D) -> Dictionary` (returns a map of tile_id to Tile node for later lookups)
2. Validate level data on load:
   - Every `linked_element_id` refers to an existing tile.
   - Every referenced color exists in the reconciled train palette.
   - No tile position collisions.
   - Every train references an existing destination of its starting color (after accounting for possible paint tiles; this is a soft check that warns but does not fail).
3. Instantiate tiles at world positions `Vector3(x, 0, y)` per GDD Section 3.1.
4. Create an initial test level `levels/level_01.json` per GDD Section 8.1 (single train, single switch, two destinations). This is your loader test fixture.

**Verification.** A test scene that loads level_01.json and displays the board with the orthographic camera per GDD Section 9.13. Verify visually that the board is correctly positioned, tile orientations match the JSON, and the train appears at its start tile.

**Deliverable.** Loader plus level_01.json plus a displayable board.

---

## Phase 6: View integration

**Goal.** Trains animate smoothly through the board when the simulation advances.

**Tasks.**
1. Build `scenes/tiles/train.tscn`:
   - Root: `Node3D` with `scripts/view/train_view.gd` attached.
   - Child: `Model` node containing the train mesh from the asset manifest.
   - Child: `Model/Wheels` if the asset has a separated wheels node; otherwise, wheels are implicit.
2. Implement `train_view.gd` per GDD Section 12.5, including the **two-stage tween for curves**. When the destination tile is a curve, tween first to the shared edge point between current and destination tile, then to the destination center, each half-tick. This prevents visible corner-cutting.
3. Tween durations must equal tick duration exactly. Do not compute from frame delta, real time, or any other source.
4. **Implement train color swap using the approach determined in Phase 0.** Reference the material approach column in the asset manifest. If "albedo only": use Option B (material override). If "palette texture": use Option C (pre-load visibility toggling). If "vertex colors": either strip vertex colors on import (then treat as albedo only) or write a custom shader. Do not guess; consult the manifest.
5. **Parked train rendering** per GDD Section 3.2. For each queued train that has not yet departed, the ViewController renders a translucent (60% opacity) instance stacked behind its start tile with a queue-order label. When the simulation promotes a train from pending to active, the view pops it to full opacity at the start tile position. The parked instances are decorative only and have no `Area3D` or collision.
6. Implement `scripts/view/view_controller.gd`. This is a `Node` that:
   - Holds a reference to the `Simulation` instance.
   - Subscribes to simulation signals.
   - On `tick_resolved`, creates Tweens for moving trains and tile state changes. Computes edge points for curve destinations.
   - Emits `tick_animations_complete(tick)` when all Tweens finish, which the simulation waits for before resolving the next tick.
   - Manages parked-train visuals (instantiate at level load, remove as trains depart).
   - **Implements `_apply_phase(new_phase)`** per GDD Section 10.3. This is the single point of control for both visual dimming and `input_ray_pickable` on tile Area3Ds. Subscribes to `GameState.phase_changed`.
7. Wire the view controller into the `puzzle_board.tscn` scene.

**Verification.** Click GO (temporarily hotwired to a keyboard press like F5 for this phase). The train animates tile-by-tile, reaches its destination, and a "run_succeeded" message prints to the console.

**Deliverable.** A level_01 that plays end-to-end with visible train animation.

---

## Phase 7: Input and UI basics

**Goal.** The PuzzleBoard screen is fully interactive with proper UI chrome.

**Tasks.**
1. Implement `scripts/input/input_controller.gd`:
   - Raycasts from camera through mouse position on click.
   - Identifies which Tile's Area3D was hit.
   - Emits `plan_action_requested` on hits during planning phase.
   - During running/success/failure phases, the Area3D `input_ray_pickable` flag is already false (managed by ViewController's `_apply_phase`), so ray hits cannot occur. Input controller does not need to phase-gate; it can assume any hit it receives is valid.
2. Build the UI layer of `puzzle_board.tscn` per GDD Section 10.1:
   - TopBar with level name label and menu button (ESC opens pause; this can be stubbed to just print for now).
   - ControlStrip with GO, RESET RUN, RESET LEVEL, and speed toggle buttons.
   - TrainStatusIndicators (small colored dots per train, one per train).
   - OverlayContainer (empty for now).
3. Wire button behaviors per GDD Section 10.3. Every button that returns the game to `planning` phase must do so by calling `GameState.set_phase("planning")`, which fires `phase_changed`, which triggers `_apply_phase` in the ViewController, which restores the input lock correctly. Do not set `input_ray_pickable` directly from any button handler.
4. Implement button styling using DesignTokens: GO uses `ACTION_PRIMARY`, STOP uses `FEEDBACK_WARNING`, RESET buttons use `SURFACE_TERTIARY`, text uses appropriate token.
5. Implement the three outcome overlays:
   - `scenes/overlays/level_complete_overlay.tscn` per GDD Section 9.8.
   - `scenes/overlays/level_failed_overlay.tscn` per GDD Section 9.9. Include specific failure type in the message per GDD Section 7.6.
   - `scenes/overlays/pause_overlay.tscn` per GDD Section 9.7.
6. **Every overlay scene MUST include a full-screen ColorRect with `mouse_filter = MOUSE_FILTER_STOP` as its first child** per GDD Section 10.4. The panel containing buttons sits on top of the ColorRect. Without this, clicks leak through to the 3D board underneath.
7. Overlays are instanced as children of PuzzleBoard, not scene-switched.

**Verification.** Full planning-to-run-to-outcome flow on level_01. Click switch, see state toggle with 100ms tween. Click GO, watch run resolve, see success overlay. Click NEXT LEVEL (which has nothing to go to yet; acceptable for this phase to stub).

**Deliverable.** Fully playable PuzzleBoard screen for a single level.

---

## Phase 8: Screen flow and SceneManager

**Goal.** The full screen state machine from GDD Section 3.6 is navigable.

**Tasks.**
1. Build all screens per GDD Sections 9.2 through 9.11:
   - `scenes/screens/boot_splash.tscn`
   - `scenes/screens/title_screen.tscn`
   - `scenes/screens/level_select.tscn`
   - `scenes/screens/loading.tscn`
   - `scenes/screens/options_screen.tscn`
   - `scenes/screens/credits_screen.tscn`
2. SceneManager (already implemented in Phase 1) handles all transitions.
3. Wire button bindings so every transition from the state machine diagram works.
4. LevelSelect reads progress from GameState and reflects completion states. For now, use GDD Section 13.3 progression rules with placeholder save data (implement real save in Phase 9).
5. Options screen: stub all controls but do not persist yet; the persistence layer comes in Phase 9.
6. Apply DesignTokens uniformly across every screen per GDD Section 9.14.3.

**Verification.** From boot to title to level select to play to complete to back to level select. All screens reachable. All transitions use fade. No broken navigation.

**Deliverable.** Complete screen flow end-to-end.

---

## Phase 9: Save and persistence

**Goal.** Player progress and settings persist across sessions.

**Tasks.**
1. Implement `scripts/systems/save_system.gd` per GDD Section 13.1. Full class with `load_progress`, `save_progress`, `reset_progress`, and `_default_progress`.
2. Implement settings persistence per GDD Section 13.2 using Godot's `ConfigFile`. Add a SettingsManager autoload (or fold into GameState; decide and document).
3. Integrate save points per GDD Section 13.1: on level complete, on quit, on return to title, every 60 seconds during play.
4. Wire the Options screen controls to read and write settings through SettingsManager.
5. Implement the RESET PROGRESS button with confirmation dialog. Confirmation should use DesignTokens.FEEDBACK_DANGER for the destructive button.
6. Implement progression unlocking per GDD Section 13.3.

**Verification.** Complete a level, quit, restart. Progress is preserved. Change a setting, quit, restart. Setting is preserved. Reset progress. All levels relock to Movement 1 only.

**Deliverable.** Full save and settings persistence.

---

## Phase 10: Audio

**Goal.** AudioManager is functional and wired to simulation events.

**Tasks.**
1. Implement `scripts/systems/audio_manager.gd` per GDD Section 14.3 in full. Eight-voice SFX pool, music player, caching.
2. Configure audio buses (Master, Music, SFX) in `project.godot`.
3. Survey `assets/audio/sfx/` for available SFX files. For every file present that matches GDD Section 14.2, wire it. For files that are missing, log a console warning but do not crash.
4. Wire SFX to events:
   - Switch click: on `state_changed` for switches and color switches.
   - GO: on GO button press.
   - Tick: subtle, on each `tick_resolved` during running phase.
   - Trigger: on trigger fired.
   - Signal open/close: on signal state change.
   - Paint: on `train_color_changed`.
   - Arrive: when a train enters a correct destination.
   - Success: on `run_succeeded`.
   - Collision: on `run_failed` with failure type "collision".
   - Fail_soft: on `run_failed` with failure type "wrong_destination" or "dead_end".
   - UI hover/click: on menu buttons.
5. Wire volume settings from SettingsManager to the audio buses.

**Verification.** Play a level with sound on. All configured SFX fire at the correct moments. Volume sliders affect playback in real time.

**Deliverable.** Audio layer fully operational.

---

## Phase 11: Seed levels and smoke test

**Goal.** Enough example levels exist for me to verify the game works, and to serve as templates for full level authoring.

**Tasks.**
1. Author seed levels, one per primitive introduction, to serve as test fixtures:
   - `level_01.json`: trivial switch puzzle (already created in Phase 5).
   - `level_05.json`: introduces one-way.
   - `level_06.json`: introduces color switch.
   - `level_10.json`: first collision-avoidance timing puzzle.
   - `level_14.json`: introduces paint.
   - `level_18.json`: introduces trigger.
   - `level_21.json`: introduces signal.
2. Each seed level must be hand-solved by you (the implementing agent) to confirm solvability. Record the canonical solution in the level's `canonical_solution` field per GDD Section 8.3.
3. Levels 2, 3, 4, 7, 8, 9, 11, 12, 13, 15, 16, 17, 19, 20, 22, 23, 24, 25 are explicitly my responsibility and are out of scope for this implementation phase.
4. In LevelSelect, the empty level tiles (those without JSON files) should display as "Coming Soon" placeholders rather than crashing when clicked.
5. Run a full smoke test:
   - Boot the game.
   - Navigate to each seed level.
   - Solve each one using the recorded canonical solution.
   - Verify: success overlay appears, progress saves, next level becomes reachable.
   - Quit and relaunch; verify progress persists.

**Deliverable.** Seven seed levels, all playable, all solvable, with canonical solutions recorded.

---

## Phase 12: Handoff summary

**Goal.** I pick up from here and author the remaining 18 levels.

**Tasks.**
1. Produce `docs/handoff.md` summarizing:
   - What is complete (every phase above).
   - What is not complete and why (levels 2-4, 7-9, 11-13, 15-17, 19-20, 22-25).
   - Any known bugs, flagged during smoke testing.
   - Any asset manifest gaps that were worked around and what the workaround was.
   - Any TODO comments left in the code, with locations.
2. Ensure the project is in a shippable state at a minimum: no console errors on launch, no obvious visual glitches, all implemented screens reachable and functional.

**Deliverable.** `docs/handoff.md` and a clean project.

---

## General conventions

**GDScript style.**
- Use `class_name` for every top-level class that is instantiable.
- Use `@export` for editor-configurable properties.
- Use typed signals and typed parameters where possible.
- Prefer explicit types on all function signatures.
- Four-space indent, consistent with Godot defaults.

**Naming.**
- Scripts: snake_case.gd.
- Scenes: snake_case.tscn.
- Class names: PascalCase.
- Signals: snake_case.
- Constants: SCREAMING_SNAKE_CASE.

**Git hygiene.**
- Commit after every completed phase, at minimum.
- Commit messages use imperative mood: "Add tile base class" not "Added" or "Adding."
- Small commits are preferred over giant ones.

**Error handling.**
- Use `assert()` liberally in simulation code to catch invalid states early. Asserts are stripped from release builds.
- Use `push_error()` for recoverable runtime errors that indicate a bug.
- Use `push_warning()` for things that are unusual but not necessarily wrong (missing optional SFX file, for example).

**Testing.**
- Any pure-logic simulation code should have a simple smoke test in `scripts/dev/`.
- Determinism checks are required after any change to the tick engine.

---

## What to do when stuck

**If an asset is missing or malformed.** Consult the manifest's gap resolution plan. If the plan doesn't cover it, stop and ask me.

**If the GDD contradicts itself.** Stop and ask me. Do not pick a side silently.

**If a primitive cannot be implemented with available assets.** Escalate per GDD Section 12.3.2. Do not invent a workaround that changes gameplay.

**If determinism fails.** Stop immediately. This is a blocker. Track down the source (usually a `randi`, a timestamp, or a set iteration order) before doing anything else.

**If you are tempted to add a feature not in the GDD.** Don't. The GDD is intentionally complete and intentionally constrained. Scope creep is how jam games die.

---

## Kickoff

### First-session checklist

When you are ready to start, in this order:

1. Acknowledge this prompt.
2. Confirm you have read the GDD (`docs/switchyard_gdd.md`) in full.
3. Summarize your understanding of the goal in two or three sentences.
4. Create `docs/implementation_log.md` using the structure from Section 0.4. Commit it as `[Log] Initialize implementation log`.
5. Begin Phase 0. Do not start Godot yet. Produce the asset manifest, surface the Go / No-Go recommendation, and wait for my green light before proceeding to Phase 1.

### Subsequent sessions

If `docs/implementation_log.md` already exists when you open a session, you are resuming. Follow the Resume Protocol in Section 0.4 before anything else.