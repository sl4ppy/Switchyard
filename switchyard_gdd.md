# Switchyard

## Game Design Document

**Version:** 1.5
**Document owner:** Creative Direction / Lead Architecture
**Status:** Pre-production, scope locked for 1-day build
**Target session:** 10 to 20 minutes per sitting, full pack completable in roughly 4 to 6 hours total play
**Engine:** Godot 4.x (4.3 or later)
**Language:** GDScript
**Asset pipeline:** Voxel glTF models (MagicaVoxel or similar, Blender-exported)

---

## 1. Executive summary

Switchyard is a short-form, plan-then-execute spatial puzzle game built around a single strong fantasy: staring at a tangle of railway track, tracing colored trains to their destinations in your head, committing to a configuration, and hitting a big satisfying "GO" button to watch your plan unfold. Every puzzle is deterministic, fully visible, and solvable by reasoning alone. There is no hidden information, no story arc, no randomness, no reflexes, and no memorization beyond understanding seven primitives.

The player experience arc in a single session: sit down, see a board, grok it in under thirty seconds, spend two to five minutes planning and iterating on a solution, hit go, watch the resolution with some anxiety, feel smart when it works or understand instantly why it didn't when it doesn't, move to the next puzzle, play for three or four levels, close the game feeling clearer-headed than when you opened it.

Direct reference points: Opus Magnum (plan-then-execute, mechanical clarity), Baba Is You (legible grammar of primitives), Mini Metro (clean visual language for a complex system), Shogun Showdown (small runs, instant grok, deep tactical reads).

The design hard-commits to the following non-negotiables:

- **Plan-then-execute.** No live interaction during a run.
- **Uniform train speed.** One tile per tick, for all trains, always.
- **No path preview.** The player must mentally trace solutions before hitting go.
- **No story, no characters, no narrative scaffolding.** The puzzle is the product.
- **Seven primitives, no more.** Every primitive does cognitively distinct work.
- **Hand-authored puzzle pack.** Not procedural. Not endless. A finite, curated set of levels that escalate deliberately.

---

## 2. Design goals and non-goals

### 2.1 Goals

- Deliver a puzzle that is graspable in under thirty seconds with zero tutorial text.
- Give the player a meaningful choice to make within the first minute of each level.
- Make failure informative, never punishing.
- Create a vocabulary of primitives small enough to hold in working memory and deep enough to support 25 to 30 escalating puzzles.
- Ship a polished, bug-free, fully playable game in a single-day jam window.

### 2.2 Non-goals

- No narrative content, cutscenes, lore, or character work.
- No procedural level generation.
- No real-time mode, no speed variations, no physics.
- No multiplayer, no online features, no accounts.
- No progression meta-layer beyond "levels completed."
- No monetization layer. This is a free single-day build.
- No audio-critical mechanics. Audio is additive polish, not load-bearing.

### 2.3 Explicitly rejected alternatives

These were considered and killed during design, and should remain killed absent a strong reason to revisit:

- Endless shift mode (killed: incompatible with no-preview plan-then-execute pacing).
- Live path preview (killed: collapses the puzzle into fiddle-and-check).
- Turntables (killed: mechanically identical to switches under plan-then-execute rules).
- Speed variations (killed: turns spatial timing into arithmetic).
- Story framing (killed: explicit player preference, and unearned for a mechanical puzzle).

---

## 3. Core mechanics

### 3.1 The grid

The play field is a 2D rectangular grid of square tiles. Typical level dimensions range from 8x6 (early tutorial levels) to 14x10 (capstone levels). The grid is always fully visible; there is no camera movement, no scrolling, no zoom.

Each tile contains at most one track piece. Empty tiles are purely visual background. In the 3D scene, the grid lies on the XZ plane with Y as up. Each tile occupies a 1 meter cubed footprint. A grid coordinate `(x, y)` in level data maps to world position `Vector3(x, 0, y)`.

### 3.2 Trains

A train is a single-tile entity with the following properties:

- **Color.** Drawn from the palette available in the asset library (see Section 12.3). Early levels use two or three colors; capstone levels may use four or five.
- **Starting position.** A specific tile at the start of a run, always on a track piece flagged as a start tile.
- **Starting queue index.** If multiple trains share the same starting track, they are queued in a defined order with a gap of N ticks between departures (N is a per-level constant, typically 1 to 3).
- **Direction of travel.** Determined by the orientation of the start tile.

Trains do not have length. They occupy exactly one tile. They do not have fuel, weight, or cargo (those were considered and cut).

**Queued train visualization.** Queued trains do not exist in the simulation until their `departure_tick`. They occupy no grid position, participate in no collision checks, and cannot be interacted with. The view layer, however, renders them as translucent "parked" meshes stacked in a shallow arc behind their start tile, each with a small queue-order label (1, 2, 3). When a train's `departure_tick` arrives, the view pops it from the parked arc to full opacity on the start tile on the same frame. This keeps the player mentally aware that more trains are coming without introducing a phantom collision surface.

The parked position is purely decorative. It is not a valid simulation coordinate, and no gameplay effect can occur there.

### 3.3 The tick

Time in a run advances in discrete ticks. On each tick, every train that has departed advances exactly one tile along its current path. All trains move simultaneously. A tick is the atomic unit of the simulation.

Tick duration in real time is a constant, tuned for watchability: **500 milliseconds per tick** is the baseline. A fast-forward toggle halves it to 250ms for replays.

### 3.4 Plan-then-execute loop

The canonical gameplay loop per level:

1. **Level loads.** Board is displayed in its initial configuration. No trains are moving. Player sees all track, all primitives, all starting positions, all destinations.
2. **Player plans.** Player clicks interactive primitives to configure the network. Nothing animates during this phase except the primitives responding to clicks.
3. **Player hits GO.** The run begins. The player cannot modify anything during the run.
4. **Run resolves.** Trains execute tick by tick. Either all trains reach their matching destinations, or a failure occurs (collision, wrong destination, dead end).
5. **Outcome shown.** On success, a completion state displays. On failure, the run freezes at the failure point with clear visual indication of what went wrong. The player can then click RESET RUN to return to their planning phase with their configuration intact, or RESET LEVEL to return to the initial configuration.
6. **Player iterates** until the level is solved or they quit.

The loop is completely deterministic. The same configuration will always produce the same result.

### 3.5 Win and lose conditions per level

**Win:** Every train arrives at a destination tile whose color matches the train's current color at the moment of arrival.

**Lose (fail conditions, each freezes the run and displays a specific failure state):**

- **Collision.** Two or more trains occupy the same tile on the same tick.
- **Wrong destination.** A train enters a destination tile whose color does not match the train's color.
- **Dead end.** A train enters a track piece with no valid exit in its direction of travel.
- **Stranded.** The simulation exceeds the level's `max_ticks` limit (typically `par_ticks * 3`) without all trains reaching destinations. See Section 7.6 for implementation details.

Failures are not scored and not tracked. There is no "3 strikes." The player simply resets and tries again.

### 3.6 Complete player flow (state machine)

The game is a state machine with the following states and transitions. Every transition is labeled with the player action or system event that triggers it.

```
[BOOT]
  │ (auto, ~1s)
  ▼
[SPLASH]
  │ (auto, ~2s)
  ▼
[TITLE] ─────────────────► [CREDITS]
  │   ▲                       │
  │   └───────────────────────┘
  │ (Play)
  ▼
[LEVEL_SELECT] ◄──────────── [OPTIONS]
  │   ▲                         ▲
  │   │                         │
  │ (tile click)                │ (from any screen)
  ▼                             │
[LOADING]                       │
  │ (level loaded)              │
  ▼                             │
[PLAY_PLANNING] ◄───── [PAUSE] ─┤
  │       ▲ ▲                   │
  │ (GO)  │ └── [LEVEL_FAILED]  │
  ▼       │        ▲            │
[PLAY_RUNNING]     │            │
  │ │              │            │
  │ └── (fail) ────┘            │
  ▼                             │
[LEVEL_COMPLETE] ───────────────┘
  │   │
  │   └── (Next level) ──► [LOADING]
  │
  └── (Level select) ──► [LEVEL_SELECT]
```

Every state except BOOT and SPLASH is reachable from OPTIONS, and OPTIONS returns to the state it was invoked from. The ESC key on any in-game screen opens the PAUSE overlay. The back button on any menu returns to the previous state in the flow.

---

## 4. The seven primitives

This is the complete mechanical vocabulary. Nothing else exists in the game. Every level is assembled from these pieces.

### 4.1 Track segment

**What it does.** Carries a train from one edge to another. Comes in two base shapes: straight and curved (90-degree bend). Orientation is set at level-authoring time and cannot be changed by the player.

**Visual language.** Voxel model from the terrain asset library. Straight segments align to tile edges. Curves arc smoothly from one edge to an adjacent edge.

**Player interaction.** None. Track segments are the passive skeleton of every level.

**Implementation.** Pure view asset with no scripted behavior beyond positioning and rotation. The tile scene (`scenes/tiles/track_straight.tscn`, `scenes/tiles/track_curve.tscn`) wraps the glTF mesh and exposes an `entry_direction` and `exit_direction` pair derived from the tile's orientation.

**Design notes.** Track segments also include **start tiles** (where trains originate) and **destination tiles** (colored platforms where trains terminate). These are visually distinct from plain track: start tiles have a directional indicator and a queued train decal, destination tiles use a colored platform mesh matching the train palette.

### 4.2 Switch

**What it does.** A tile with one entry edge and two possible exit edges. Its current state (LEFT or RIGHT) determines which exit any train entering it will take. All trains entering the switch take the same exit regardless of color.

**Visual language.** A Y-shaped junction built from voxel track pieces, with a visible switch lever or indicator arrow showing current state.

**Player interaction.** Click to toggle state between LEFT and RIGHT during the planning phase. Switches cannot be toggled during a run.

**Implementation.** The switch tile scene has a `state` property (`"left"` or `"right"`), a clickable `Area3D` covering the tile footprint, and a visible indicator (either an arrow mesh rotated to match state, or two child meshes with one hidden). On click, it emits a `switch_toggled(id, new_state)` signal that the simulation layer listens for.

**Design notes.** The most fundamental interactive primitive. Appears in every level from Level 1 onward.

### 4.3 Color switch

**What it does.** Identical structure to a standard switch (one entry, two exits, toggleable L/R). The difference: a color switch has a **designated color.** Trains matching that color take the state-dictated exit; trains of any other color take the opposite exit.

In practice this means: a color switch set to LEFT with designated color RED routes red trains LEFT and all other trains RIGHT. Toggling to RIGHT inverts: red trains RIGHT, others LEFT.

**Visual language.** Same Y-junction as standard switches, but with a prominent color chip, decal, or colored light on the junction indicating the designated color.

**Player interaction.** Click to toggle state between LEFT and RIGHT.

**Implementation.** The color switch scene has both a `state` property and a `color` property (set at level authoring time, immutable at runtime). Routing logic is handled in the simulation layer: on train entry, compare train color to switch color, apply state or inverted state accordingly.

**Design notes.** Introduces sorting. The first primitive that makes multi-color puzzles interesting beyond simple parallel routing. Introduced at Level 7 or 8.

### 4.4 One-way tile

**What it does.** A straight track segment with a directional arrow. Trains may only traverse it in the indicated direction. A train attempting to enter from the wrong edge is treated as a dead-end failure.

**Visual language.** Standard straight track with a bold chevron or arrow decal overlaid. Color-neutral (does not use the train palette to avoid confusion with color switches).

**Player interaction.** None. One-ways are fixed at authoring time.

**Implementation.** The one-way tile scene has an `allowed_direction` property. The simulation's path resolver checks incoming train direction against this property and fails the run if they disagree.

**Design notes.** A constraint primitive. Its job is to prevent solutions that the designer has deemed too easy or trivially symmetric. Introduced at Level 5 or 6.

### 4.5 Paint tile

**What it does.** A track segment that changes the color of any train passing over it. Each paint tile has a designated output color. A train of any color entering the tile exits the tile with the tile's designated color.

**Visual language.** A tile with a clearly visible paint splash or color wash in the designated color, overlaid on a track segment. Distinct enough from color switches that the player cannot confuse them (paint tiles have no junction; they are one-in, one-out).

**Player interaction.** None. Paint tiles are fixed at authoring time.

**Implementation.** The paint tile scene has an immutable `output_color` property. The simulation's tile effect resolver, upon a train entering this tile, mutates the train's `color` field to the tile's output color. The view layer observes the color change and swaps the train's mesh or material accordingly (see Section 12.6 for how train color swapping is implemented given voxel assets).

**Design notes.** The transformation primitive. Opens the game up significantly because it decouples a train's starting color from its destination color. Introduced around Level 14.

### 4.6 Trigger

**What it does.** A trigger is a **pair** of elements: a **trigger pad** (placed on a track segment) and a **linked switch**, **linked color switch**, or **linked signal** elsewhere on the board. When any train passes over the trigger pad, the linked element toggles its state.

**Visual language.** The trigger pad is a circular plate embedded in the track, with a unique symbol (a numbered icon, for example "T1"). The linked element shows a matching symbol ("T1") so the player can see the pairing at a glance.

**Player interaction.** None directly. The player affects triggers only by routing trains over them.

**Implementation.** The trigger pad scene has a `linked_element_id` string referencing another tile's ID. On train entry, the simulation resolves the linked element and toggles its state. The view layer plays a pulse animation on both the pad and the target to visualize the causal relationship.

Triggers execute **on tile entry.** The linked element's state changes at the moment the train enters the trigger pad, not when it leaves. This matters for same-tick ordering edge cases (see Section 7.3).

**Design notes.** The single most powerful primitive in the game. Triggers make the network dynamic: the first train to pass reconfigures the network for the second. Introduced around Level 18.

### 4.7 Signal

**What it does.** A signal is a tile placed on a track segment that can be either OPEN or CLOSED. When CLOSED, any train attempting to enter the signal tile is held stationary on the preceding tile. The train waits until the signal opens. When OPEN, trains pass through normally.

Signals have an initial state set at authoring time and can be toggled by triggers (see 4.6). Signals cannot be toggled by the player directly.

**Visual language.** A traditional railway semaphore or a clear colored light icon (red for CLOSED, green for OPEN) placed beside the track. The state change animates smoothly.

**Player interaction.** None directly. The player affects signals only indirectly through triggers.

**Implementation.** The signal tile scene has a `state` property (`"open"` or `"closed"`) and an `initial_state` property (used on reset). The simulation's pre-advance check (step 2 of the tick, see Section 7.1) reads signal states to determine train holds. The view layer animates between red and green materials.

**Design notes.** The sequencing primitive. Makes the temporal dimension of the game explicit. Introduced around Level 21.

### 4.8 Primitive implementation reference

Each primitive is implemented as a Godot scene under `scenes/tiles/` with a consistent interface. All tile scenes extend a common base class `Tile` (`scripts/tiles/tile.gd`) that exposes:

```gdscript
class_name Tile
extends Node3D

@export var tile_id: String            # unique within level
@export var grid_position: Vector2i    # set by level loader
@export var orientation: int           # 0, 90, 180, 270 degrees

signal tile_clicked(tile_id: String)
signal state_changed(tile_id: String, new_state: Variant)

func get_exit_direction(entry_direction: int, train_color: String) -> int:
    # Override in subclasses. Returns -1 for dead end.
    push_error("get_exit_direction not implemented")
    return -1

func on_train_entered(train: Dictionary) -> void:
    # Override in subclasses that have entry-time effects (paint, trigger).
    pass

func apply_state(state: Variant) -> void:
    # Override in stateful tiles. Called by simulation to set tile state
    # without triggering change signals.
    pass

func reset_to_initial() -> void:
    # Override. Restore to level-loaded initial state.
    pass
```

Subclasses override only the methods relevant to their behavior. This keeps the tile API small and the simulation layer's dispatch logic uniform.

---

## 5. Primitive interaction matrix

A complete grammar requires that every primitive combine legally and meaningfully with every other. The following matrix documents how each primitive interacts with trains, and where relevant, with other primitives.

| Primitive | Affects trains by | Interacts with |
|---|---|---|
| Track segment | Carrying them | Nothing; purely structural |
| Switch | Routing all trains to one of two exits based on state | Can be linked to a trigger |
| Color switch | Routing trains to one of two exits based on color match | Can be linked to a trigger |
| One-way | Enforcing a direction constraint; failing trains traveling the wrong way | Nothing |
| Paint tile | Changing train color on traversal | Affects how downstream color switches route the train |
| Trigger | Indirectly, by toggling a linked switch/color switch/signal when a train passes | Linked to exactly one switch, color switch, or signal |
| Signal | Holding trains stationary when CLOSED | Can be linked to a trigger |

**Explicit legal combinations:**

- A color switch can be linked to a trigger. When triggered, its state toggles just like a standard switch. Its color designation does not change; only its L/R state flips.
- A paint tile can be placed on a track segment leading into a trigger. The train's color at the moment of passing over the trigger pad is post-paint (since paint is resolved at tile entry and trigger also fires at tile entry; see Section 7.3 for tick resolution order).
- Multiple triggers can be linked to the same switch. Each trigger event toggles it. So two trains passing over two triggers linked to the same switch result in the switch ending in its original state (toggle twice).
- A trigger can be placed on a one-way tile, with the triggering event occurring regardless of the direction constraint (but the direction constraint still applies for traversal).

**Explicit illegal combinations:**

- A trigger cannot be linked to another trigger. Triggers affect switches and signals only.
- A trigger cannot be linked to a paint tile. Paint tiles are not stateful and cannot be toggled.
- Paint tiles cannot change a train's color to a color not present in the current level's palette (authoring constraint, not runtime).
- A tile cannot be both a paint tile and a trigger pad. A tile cannot be both a signal and any other interactive primitive.

---

## 6. Systems architecture

### 6.1 Subsystem overview

The game is composed of seven subsystems, each with a clearly defined responsibility and a small API exposed to its peers:

1. **GameState.** Autoload singleton. Owns global state: player progress, settings, the current level. All other subsystems read from GameState; only the appropriate owners write to it.
2. **SceneManager.** Autoload singleton. Handles transitions between screens (title, level select, play, etc.). Wraps Godot's `get_tree().change_scene_to_file()` with fade transitions.
3. **AudioManager.** Autoload singleton. Wraps SFX and music playback with volume bus management. Exposes `play_sfx(name)` and `play_music(track)`.
4. **LevelLoader.** Parses level JSON into an in-memory level definition, instantiates tile scenes, populates the Board node.
5. **Simulation.** Pure-logic GDScript class. Given a configuration and tick, produces the next tick's state. No Node references.
6. **ViewController.** Subscribes to Simulation signals, drives Tweens to animate trains, updates tile visuals when states change.
7. **InputController.** Translates mouse clicks and keyboard input into state mutations or control commands.

### 6.2 Autoload singletons

These autoloads are configured in `project.godot` under `[autoload]`:

```
GameState="*res://scripts/systems/game_state.gd"
SceneManager="*res://scripts/systems/scene_manager.gd"
AudioManager="*res://scripts/systems/audio_manager.gd"
```

The leading asterisk makes them globally accessible by name. No other autoloads are used; per-screen logic lives in the screen's root script.

### 6.3 Signal/event architecture

Signals flow through the system in one direction: input to simulation to view. The simulation never directly touches the scene tree, and the view never mutates simulation state.

Key signals:

```gdscript
# Emitted by tile scenes on click (InputController listens)
signal tile_clicked(tile_id: String)

# Emitted by InputController when planning-phase click is valid
signal plan_action_requested(tile_id: String, action: String)

# Emitted by Simulation when a tick resolves
signal tick_resolved(tick: int, state: Dictionary)

# Emitted by Simulation on run outcomes
signal run_succeeded()
signal run_failed(failure: Dictionary)

# Emitted by Simulation on single-train state changes within a tick
signal train_moved(train_id: String, from: Vector2i, to: Vector2i, tick: int)
signal train_color_changed(train_id: String, old_color: String, new_color: String)
signal tile_state_changed(tile_id: String, new_state: Variant)

# Emitted by ViewController when all animations for a tick complete
signal tick_animations_complete(tick: int)
```

The ViewController uses `tick_resolved` and `tick_animations_complete` to drive the run pacing: it does not advance the simulation to the next tick until its own animations have finished, keeping visuals and logic in lockstep.

### 6.4 Data flow during a run

1. Player clicks GO. InputController emits `plan_action_requested("", "start_run")`.
2. GameState transitions phase from `planning` to `running`.
3. Simulation computes tick 0 (departures) and emits `tick_resolved(0, state)`.
4. ViewController receives tick 0 state, creates Tweens for train departures, animates over 500ms.
5. When Tweens complete, ViewController emits `tick_animations_complete(0)`.
6. Simulation receives this signal, computes tick 1, emits `tick_resolved(1, state)`.
7. Repeat until Simulation emits `run_succeeded` or `run_failed`.
8. GameState transitions phase accordingly. ViewController displays the appropriate overlay.

This design decouples simulation speed from animation speed. If the player fast-forwards, only the Tween durations change; the simulation logic is identical.

---

## 7. The simulation model

This section defines the runtime behavior with the precision required to implement it without ambiguity.

### 7.1 Tick order of operations

On each tick, in strict order:

1. **Resolve train departures.** Any train whose departure time equals the current tick count leaves its start tile and enters the first tile of its path.
2. **Resolve signal holds.** For every train currently in transit, check whether its next tile is a CLOSED signal. If so, flag the train as HELD; it will not advance this tick.
3. **Advance trains.** All non-held trains advance one tile simultaneously.
4. **Resolve tile effects.** For each train that advanced this tick, resolve the effect of the tile it entered, in this sub-order:
   - a. Paint tile effects (color change).
   - b. Trigger pad effects (linked switch/signal toggles).
   - c. Destination arrival check.
5. **Resolve failures.** Check for collisions (two trains on the same tile), wrong-color destination arrivals, and dead ends.
6. **Increment tick counter.**

This order matters for edge cases and must be implemented exactly.

### 7.2 Simulation API

The Simulation class exposes a minimal API:

```gdscript
class_name Simulation
extends RefCounted

var level: LevelDefinition
var state: Dictionary

func _init(level_def: LevelDefinition) -> void:
    level = level_def
    state = build_initial_state(level_def)

func set_tile_state(tile_id: String, new_state: Variant) -> void:
    # Called during planning phase in response to player clicks.
    assert(state.phase == "planning")
    state.configuration[tile_id] = new_state

func start_run() -> void:
    # Transitions phase to "running" and prepares tick 0.
    state.phase = "running"
    state.tick = 0

func advance_tick() -> Dictionary:
    # Executes one tick per Section 7.1. Returns the post-tick state.
    # Emits signals for each sub-step.
    ...

func reset_run() -> void:
    # Reverts to pre-run state, keeping player's configuration.
    ...

func reset_level() -> void:
    # Reverts to level-loaded initial state.
    ...
```

The Simulation is a `RefCounted`, not a `Node`. It does not live in the scene tree. This enforces the rule that simulation logic cannot reach into the view layer.

### 7.3 Starting queue behavior

If multiple trains share a start tile, they depart in queue order with a fixed gap (level authoring determines the gap, typically 1 to 3 ticks). The first train departs on tick 0. The second departs on tick G. The third on tick 2G. And so on.

If a queued train's departure tick arrives but the first tile of the track is occupied by another train (for example, an earlier train was held by a signal), the queued train is delayed by one tick and retries on the next tick. This does not count as a failure.

### 7.4 Conflict resolution edge cases

**Two trains arriving at the same tile on the same tick.** Collision. Failure.

**Two trains crossing each other on adjacent tiles (A moves from X to Y, B moves from Y to X on the same tick).** This is a swap and is treated as a collision. Failure. Rationale: physical trains on shared track would pass through each other's space.

**Trigger and paint on the same tile.** Not allowed at authoring time. A tile cannot be both a paint tile and a trigger pad. This keeps the model simple.

**Trigger fires on the same tick its linked switch is about to route a different train.** The trigger fires first (step 4b), then the next tick's step 3 (advance trains) uses the new switch state. A train crossing a trigger on tick T affects routing decisions on tick T+1 and later, never on tick T itself.

**Two trains crossing two different triggers linked to the same switch on the same tick.** Both triggers fire in step 4b. The switch toggles twice, returning to its original state. This is a legal and sometimes intentional puzzle feature.

**Can a train trigger the signal that is holding it?** No. If train A is held at signal S, and the trigger linked to S sits on the tile A is currently occupying, A does not advance this tick (held in step 2 before movement in step 3). Because A does not re-enter its current tile, the trigger does not fire. The signal remains closed, and A remains held. This is not a deadlock per se (some other train or trigger may open S later), but it is worth understanding. Authored levels that accidentally create an unresolvable self-hold will terminate via the `max_ticks` stranded check (see Section 7.6).

**Trigger opens a signal with a train already waiting on it.** Walked example: train A enters a trigger pad on tick T that is linked to signal S. Train B is held at signal S on tick T. On which tick does B move?

Answer: **B moves on tick T+1.** The resolution chain:

- Tick T, step 2 (signal holds): S is still CLOSED (triggers have not fired this tick yet). B is flagged HELD.
- Tick T, step 3 (advance): B does not advance because it is held.
- Tick T, step 4 (tile effects): A's trigger fires. S toggles to OPEN.
- Tick T+1, step 2 (signal holds): S is now OPEN. B is not held.
- Tick T+1, step 3 (advance): B advances.

This is a direct consequence of the fixed tick order. Triggers fire after the signal-hold check within the same tick, so their effect is never observable until the next tick's signal-hold check. Do not reorder these steps. Do not try to "helpfully" re-run the signal-hold check after tile effects; doing so collapses the T+1 rule and breaks puzzle determinism.

### 7.5 Pathfinding and routing algorithm

Train path resolution is not precomputed; it is resolved per-tick from the train's current position and direction, consulting the tile's `get_exit_direction()` method.

On tick advance:

```gdscript
func compute_next_position(train: Dictionary) -> Dictionary:
    var current_tile = level.tile_at(train.position)
    var exit_dir = current_tile.get_exit_direction(
        train.direction,
        train.color
    )
    if exit_dir == -1:
        return { "failure": "dead_end", "tile": train.position }
    var next_pos = train.position + direction_to_offset(exit_dir)
    var next_tile = level.tile_at(next_pos)
    if next_tile == null:
        return { "failure": "dead_end", "tile": next_pos }
    # Signal check happens separately in tick step 2
    return { "position": next_pos, "direction": exit_dir }
```

Dead ends are caught here. Collisions are caught after all trains have resolved their next positions, by comparing positions pairwise. Signal holds are caught in a prior step by inspecting the `next_tile`'s state.

### 7.6 Failure visualization

Each failure type has a distinct visual treatment:

- **Collision:** The two trains freeze on the conflicting tile, which flashes red. A brief shake animation on both trains. The tick counter stops.
- **Wrong destination:** The train freezes on the destination tile, which flashes red. The train's color and the destination's color are both visible.
- **Dead end:** The train freezes at the edge where it would have left the grid or entered an invalid tile. A red "X" appears on the offending tile.
- **Stranded:** If the simulation exceeds the level's `max_ticks` limit without all trains reaching destinations, the run halts. All trains still in transit are highlighted yellow. Implementation: a simple counter in the simulation incremented each tick; when `state.tick >= level.max_ticks` and not all trains have status `"arrived"`, emit `run_failed` with type `"stranded"`. This replaces any attempt at "steady state" detection, which would be disproportionately expensive to implement for equivalent gameplay value.

In every failure case, the run animation stops. The player can click a replay button to watch the entire run again from tick 0 at normal or slow speed, which is often how they diagnose what went wrong.

---

## 8. Level design

### 8.1 Difficulty progression

The puzzle pack consists of **25 hand-authored levels** grouped into five movements. Each movement introduces one new primitive (after the first, which teaches the fundamentals) and then exercises it in combination with everything learned before.

**Movement 1: Fundamentals (Levels 1 to 5)**
- Primitives available: track, switch, start, destination.
- Teaches: the loop (plan, go, resolve), the switch as a toggle, multi-train shared infrastructure.
- Level 1: Single train, single switch, two possible destinations. Trivial.
- Level 3: Two trains from the same start, single switch. Teaches that the switch routes both identically.
- Level 5: Introduces the one-way tile. First "constraint forces a detour" puzzle.

**Movement 2: Sorting (Levels 6 to 10)**
- New primitive: color switch.
- Teaches: routing by color, first real multi-color puzzles.
- Level 6: Two trains of different colors, one color switch, each must reach a matching destination.
- Level 8: Color switches combined with standard switches. First puzzle where the player must reason about which switch is which type.
- Level 10: First collision-avoidance puzzle. Trains must take paths that do not intersect on the same tick. The solution involves routing one train the long way around.

**Movement 3: Timing (Levels 11 to 15)**
- No new primitive. Exercises collision avoidance and path-length-based timing.
- Level 11 to 13: Pure timing puzzles with 2 to 3 trains and shared track. Player learns to count tiles.
- Level 14: Introduces the paint tile. First transformation puzzle.
- Level 15: Paint tiles combined with color switches. Teaches that the downstream color switch reads the post-paint color.

**Movement 4: Transformation (Levels 16 to 20)**
- New primitive concept: paint tile in complex contexts.
- Level 16 to 18: Paint tiles as the key to routing. Deliberate puzzles where the only way a train reaches its destination is through one or more paint transformations.
- Level 18: First trigger. A single trigger linked to a single switch.
- Level 19: Triggers combined with color switches. First "the first train reconfigures the network for the second train" puzzle.
- Level 20: Multiple triggers. Introduces the idea that a train's route sets up subsequent trains' routes.

**Movement 5: Sequencing (Levels 21 to 25)**
- New primitive: signal.
- Capstone puzzles combining all seven primitives.
- Level 21: First signal puzzle. A signal holds a train while another crosses a shared tile.
- Level 22 to 23: Complex trigger-signal combinations. The player is effectively writing a small program in the network's topology.
- Level 24: A challenging capstone puzzle that requires careful use of five or six primitives.
- Level 25: The final puzzle. A full expression of the vocabulary. Should take a skilled player 10 to 20 minutes to solve and should feel like a genuine accomplishment.

### 8.2 Authoring principles

Every level should honor the following rules, which are non-negotiable:

1. **Every level is solvable.** Verified by the designer actually solving it before inclusion.
2. **Every level has a clear hook** that makes it memorable. One distinctive element, one clever trick, one shape.
3. **Every level introduces or exercises a specific primitive or combination.** No filler.
4. **No level requires visual tracing of a path longer than roughly fifteen tiles** without a mental rest point. Complexity comes from interactions, not from pathfinding endurance.
5. **Red herrings are legitimate design tools.** A primitive that looks necessary but isn't, a switch that seems to need flipping but doesn't.
6. **Multiple valid solutions are welcome.** The designer must verify one canonical solution exists; if others exist, they are features.
7. **No level should punish the player for exploration.** Resetting and trying again is part of the loop, not a consequence of failure.

### 8.3 Level file complete schema

Levels are stored as JSON under `levels/level_NN.json`. Complete schema:

```json
{
  "id": "level_12",
  "name": "Crossroads",
  "movement": 3,
  "difficulty_rank": 12,
  "grid": { "width": 10, "height": 8 },
  "queue_gap": 2,
  "tiles": [
    {
      "id": "start_a",
      "type": "start",
      "x": 0, "y": 3,
      "orientation": 0,
      "trains": [
        { "color": "red", "queue_index": 0 },
        { "color": "blue", "queue_index": 1 }
      ]
    },
    {
      "id": "track_1",
      "type": "track_straight",
      "x": 1, "y": 3,
      "orientation": 0
    },
    {
      "id": "switch_a",
      "type": "switch",
      "x": 2, "y": 3,
      "orientation": 0,
      "initial_state": "left"
    },
    {
      "id": "color_switch_a",
      "type": "color_switch",
      "x": 5, "y": 3,
      "orientation": 0,
      "initial_state": "right",
      "color": "red"
    },
    {
      "id": "one_way_a",
      "type": "one_way",
      "x": 4, "y": 2,
      "orientation": 90,
      "allowed_direction": 90
    },
    {
      "id": "paint_a",
      "type": "paint",
      "x": 6, "y": 4,
      "orientation": 0,
      "output_color": "blue"
    },
    {
      "id": "trigger_a",
      "type": "trigger",
      "x": 3, "y": 3,
      "orientation": 0,
      "linked_element_id": "signal_a",
      "symbol": "T1"
    },
    {
      "id": "signal_a",
      "type": "signal",
      "x": 7, "y": 3,
      "orientation": 0,
      "initial_state": "closed"
    },
    {
      "id": "dest_red",
      "type": "destination",
      "x": 9, "y": 1,
      "orientation": 180,
      "color": "red"
    },
    {
      "id": "dest_blue",
      "type": "destination",
      "x": 9, "y": 5,
      "orientation": 180,
      "color": "blue"
    }
  ],
  "par_ticks": 24,
  "max_ticks": 72,
  "canonical_solution": {
    "comment": "For designer verification, not shown to player.",
    "switch_a": "right",
    "color_switch_a": "left"
  }
}
```

**Field reference:**
- `id`: unique string identifier, used in filenames and progression tracking.
- `name`: display name shown to the player.
- `movement`: 1 to 5, grouping for level select UI.
- `difficulty_rank`: sort order within the pack.
- `grid.width / grid.height`: board dimensions in tiles.
- `queue_gap`: default ticks between train departures on a shared start tile.
- `tiles[]`: every tile on the board, each with a `type` matching a scene in `scenes/tiles/`.
- `par_ticks`: expected number of ticks for the canonical solution. Used for optional scoring. If omitted by the level author, the loader defaults to 50.
- `max_ticks`: hard tick ceiling before stranded failure fires. Typically `par_ticks * 3`. If omitted, the loader computes `max(par_ticks * 3, 100)`. The floor of 100 prevents a malformed level with `par_ticks = 0` from stranding instantly. The loader MUST emit a warning to the Godot console if it has to apply either fallback; do not silently accept malformed JSON.
- `canonical_solution`: designer-facing verification data, never shown to the player.

### 8.4 Level authoring workflow

1. Designer sketches the level on paper or a grid tool.
2. Designer creates a new level JSON file, starting from a template.
3. Designer hand-solves the level to confirm it has a solution.
4. Designer plays the level in the engine using the "jump to level" debug shortcut.
5. Designer marks the level production-ready and commits.

No in-engine level editor is built for the jam. JSON editing in a text editor is sufficient for 25 levels.

---

## 9. User experience and interface

### 9.1 Complete screen inventory

The game has the following screens, each implemented as a separate Godot scene under `scenes/screens/`:

1. **BootSplash** (`boot_splash.tscn`). Engine logo, ~1 second.
2. **TitleScreen** (`title_screen.tscn`). Main menu.
3. **LevelSelect** (`level_select.tscn`). Grid of levels.
4. **Loading** (`loading.tscn`). Brief transition screen between level select and play.
5. **PuzzleBoard** (`puzzle_board.tscn`). The play screen itself.
6. **PauseOverlay** (`pause_overlay.tscn`). Transparent overlay over PuzzleBoard.
7. **LevelCompleteOverlay** (`level_complete_overlay.tscn`). Transparent overlay over PuzzleBoard.
8. **LevelFailedOverlay** (`level_failed_overlay.tscn`). Transparent overlay over PuzzleBoard.
9. **OptionsScreen** (`options_screen.tscn`). Settings, can be invoked from any menu context.
10. **CreditsScreen** (`credits_screen.tscn`). One screen of attribution.

Overlays (Pause, LevelComplete, LevelFailed) are instanced as children of PuzzleBoard and do not require scene changes. All other screens are full scene transitions handled by SceneManager.

### 9.2 BootSplash screen

**Purpose.** Show engine or studio logo while autoloads finish initializing.

**Visual.** Single centered logo image (studio/team mark). Black background. Fade in over 300ms, hold for 700ms, fade out over 300ms. Total: ~1.3 seconds.

**Input.** Any input skips to the next screen immediately.

**Transition out.** Fade to TitleScreen.

**Implementation.** A `Timer` node with a 1.3-second duration triggers the scene transition. An `InputEventKey` or `InputEventMouseButton` on the root node also triggers it early.

### 9.3 TitleScreen

**Purpose.** Welcome the player. Provide entry points into the game.

**Layout.**
- Top third: large "SWITCHYARD" wordmark, optionally with subtle animated background (a looping idle animation of a single train running a small track circuit in the background, low opacity).
- Middle third: vertical menu of three buttons:
  - **PLAY** (primary, largest, colored)
  - **OPTIONS**
  - **CREDITS**
  - **QUIT** (skipped on web export)
- Bottom: version number in small text, bottom-right.

**Input.**
- Mouse: hover highlights buttons. Click selects.
- Keyboard: arrow keys or W/S navigate. Enter/Space selects. Esc quits (with confirmation if current screen is TitleScreen).

**Transitions.**
- PLAY: fade to LevelSelect.
- OPTIONS: slide in OptionsScreen (overlay style; returning drops back to TitleScreen).
- CREDITS: fade to CreditsScreen.
- QUIT: fade to black, call `get_tree().quit()`.

**Implementation notes.** The idle background animation uses a dedicated SubViewport rendering a simple 3D scene with one looping train. This is cosmetic only; if performance is a concern, fall back to a static image.

### 9.4 LevelSelect screen

**Purpose.** Let the player choose which level to play. Show progress at a glance.

**Layout.**
- Top bar: "SELECT LEVEL" header, BACK button (returns to TitleScreen).
- Main area: five horizontal rows corresponding to the five movements. Each row contains 5 tile buttons (one per level), totaling 25 tiles.
- Each tile button shows:
  - Level number (1 to 25).
  - Level name (small text below).
  - Completion indicator: unplayed (empty), started (half-filled), completed (full checkmark or solid color).
  - Locked overlay if progression-gated (see 9.4.1).

**Progression model.** Levels 1 to 5 are unlocked from first launch. Completing any level in a movement unlocks the next movement (for example, completing Level 3 unlocks Levels 6 through 10). This is generous intentionally; the point is to let players skip ahead if one level frustrates them, not to gate content aggressively.

**Input.**
- Mouse: click a tile to load that level.
- Keyboard: arrow keys navigate the grid. Enter loads.
- Esc: returns to TitleScreen.

**Transitions.**
- Tile click (unlocked): fade to Loading, then to PuzzleBoard for that level.
- Tile click (locked): brief shake animation, no transition.
- BACK: fade to TitleScreen.

**Implementation.** The level grid is generated from a static list of the 25 level IDs, cross-referenced with GameState's progress dictionary. Completed levels pull a small checkmark icon from `assets/ui/`.

### 9.4.1 Locked level visualization

Locked levels show a padlock icon and reduced opacity. Hovering shows a tooltip: "Complete any level in Movement N-1 to unlock."

### 9.5 Loading screen

**Purpose.** Mask the time required to instantiate tile scenes for a level.

**Layout.** Minimal. Centered "Loading..." text with a subtle animated spinner (a rotating track piece, in keeping with the theme).

**Duration.** Typically under 500ms. If level load completes faster than 300ms, the screen is skipped entirely (fade directly from LevelSelect to PuzzleBoard).

**Implementation.** LevelLoader runs asynchronously. The Loading screen listens for a `level_loaded` signal and transitions to PuzzleBoard on receipt. A minimum 300ms display prevents jarring flicker.

### 9.6 PuzzleBoard screen

This is the play screen. See Section 10 for detailed layout and interaction.

### 9.7 PauseOverlay

**Invoked by.** ESC key during PuzzleBoard's `planning` or `running` phase. If invoked during `running`, the simulation pauses; animations freeze mid-Tween.

**Layout.** Semi-transparent dark overlay covering the full screen. Centered panel containing:
- "PAUSED" header.
- **RESUME** button.
- **RESET LEVEL** button.
- **OPTIONS** button (invokes OptionsScreen over the pause overlay).
- **LEVEL SELECT** button (confirmation dialog if run is in progress).
- **QUIT TO TITLE** button (confirmation dialog if run is in progress).

**Input.**
- ESC or RESUME click: dismiss overlay, resume phase.
- Other buttons: as labeled.

**Transitions out.**
- RESUME: dismiss overlay. Simulation and Tweens resume from where they were.
- RESET LEVEL: dismiss overlay, reset the level.
- LEVEL SELECT: confirmation dialog ("Abandon current run?"), then fade to LevelSelect.
- QUIT TO TITLE: confirmation dialog, then fade to TitleScreen.

### 9.8 LevelCompleteOverlay

**Invoked by.** Simulation emitting `run_succeeded`.

**Layout.** Celebratory overlay, centered panel containing:
- "SOLVED!" header with a subtle animation (confetti, simple particle effect, or just a scale-in pulse; keep it tasteful).
- Level name.
- Optional statistics line (ticks taken vs par, if par is defined).
- **NEXT LEVEL** button (primary, largest).
- **REPLAY** button (replays the run).
- **LEVEL SELECT** button.

**Input.**
- Enter or NEXT LEVEL click: load the next level.
- R or REPLAY click: replay the current run from tick 0.
- ESC or LEVEL SELECT click: return to LevelSelect.

**Transitions.**
- NEXT LEVEL: fade to Loading for the next level in the pack. If the current level is the last (Level 25), fade to LevelComplete with no "Next" button and a special message.
- REPLAY: dismiss overlay, reset to the player's post-run configuration, re-run the simulation from tick 0 at normal speed.
- LEVEL SELECT: fade to LevelSelect.

**Side effects on display.** GameState's progress is updated to mark the level as completed. If this unlocks the next movement, flag that for celebration on the LevelSelect screen (a brief glow or animation on newly-unlocked tiles).

### 9.9 LevelFailedOverlay

**Invoked by.** Simulation emitting `run_failed`.

**Layout.** Failure overlay, less celebratory, more informative. The board remains visible behind the overlay with the failure tile highlighted. Panel contains:
- Failure type ("Collision on tile (5, 3) at tick 7", "Wrong destination: blue train arrived at red platform", etc.).
- Small diagnostic icon matching the failure type.
- **TRY AGAIN** button (primary).
- **REPLAY** button (watch the failed run from tick 0).
- **RESET LEVEL** button.
- **LEVEL SELECT** button.

**Input.**
- Enter or TRY AGAIN: dismiss overlay, return to planning phase with the player's configuration intact.
- R: replay the failed run.
- Other buttons: as labeled.

**Design note.** The failure overlay must never feel punitive. No red "FAILED" banner, no harsh sound. The tone is informational: here's what happened, here's how to try again. The player should feel diagnostic engagement, not defeat.

### 9.10 OptionsScreen

**Purpose.** Player-adjustable settings.

**Invokable from.** TitleScreen, PauseOverlay, LevelSelect (via a small gear icon). Always returns to the invoking screen.

**Layout.** Scrollable panel with the following sections:

**Audio**
- Master volume (slider, 0 to 100).
- Music volume (slider, 0 to 100).
- SFX volume (slider, 0 to 100).

**Visual**
- Tick speed (toggle: Normal 500ms / Fast 250ms). This is a default; can be overridden per-run via the in-game toggle.
- Camera shake on collision (on/off).
- Reduced motion (on/off). When enabled, disables particle effects, confetti, and shake animations; Tween durations remain.

**Gameplay**
- Show tick counter (on/off). When enabled, displays the current tick number in the corner during a run.
- Confirm before abandoning run (on/off). When enabled, LEVEL SELECT and QUIT from PauseOverlay require a confirmation dialog.

**Controls**
- Display current keyboard bindings (read-only for MVP; rebinding is a post-launch feature).

**Data**
- **RESET PROGRESS** button (with aggressive confirmation). Clears all level completions and returns the player to a first-run state.

**Input.**
- ESC or BACK: return to the invoking screen, persisting any changes.
- Sliders are draggable; buttons are clickable.

**Persistence.** Changes apply immediately but are persisted to disk on BACK (see Section 13.2).

### 9.11 CreditsScreen

**Purpose.** Acknowledge the jam context and contributions.

**Layout.** Single scrolling page of text:
- Game title.
- "Created for [jam name] by [author]".
- Tools used: Godot 4.x, Blender, MagicaVoxel, Claude Code, any others.
- Asset credits if any are third-party.
- Thanks.
- BACK button at the bottom.

**Input.** ESC or BACK returns to TitleScreen. Scroll wheel or arrow keys scroll the text.

### 9.12 In-game UI details

#### 9.12.1 Top bar

Always present during PuzzleBoard.
- **Left:** Level number and name ("12: Crossroads"). On click, opens a small dropdown showing other levels in the same movement for quick jumping.
- **Right:** Small gear icon (opens OptionsScreen). Small menu icon (opens PauseOverlay).

#### 9.12.2 Control strip (bottom)

Always present during PuzzleBoard.
- **Left:** RESET LEVEL button (small).
- **Center:** GO button (large, primary color, dominant on the strip). Transforms to STOP during running phase, and to NEXT LEVEL or TRY AGAIN when an overlay is shown.
- **Right:** Tick speed toggle (1x / 2x), RESET RUN button (small, only enabled after at least one run attempt).

#### 9.12.3 HUD elements during a run

- Tick counter (optional, per user setting), corner display.
- Train status indicators near the GO button: small colored dots, one per train, each transitioning from "queued" gray to "moving" animated to "arrived" solid when the corresponding train completes its journey. Quick visual reference for which trains are still in play.

### 9.13 Visual language

The aesthetic is voxel tabletop: a tiny model-railway-on-a-desk look, rendered in 3D with an orthographic camera tilted to suggest depth without sacrificing grid legibility.

**Camera.** Orthographic projection, fixed angle of roughly 30 degrees off vertical, rotated 45 degrees around the vertical axis for a classic tabletop-isometric feel. No user control over camera. Framed to fit the entire board with a small margin.

**Lighting.** One key directional light (soft warm sun), one fill light at lower intensity, ambient tint matching the background color. Soft shadows enabled at low resolution for performance. The goal is readable voxel geometry with enough shadow to give trains and track a sense of weight.

**Asset source.** All visual assets are voxel glTF models sourced from the project's `assets/vehicles/` and `assets/terrain/` folders (see Section 12.3 for the asset discovery protocol). The engineering team does not author new 3D content for this jam; everything comes from the existing asset library.

**Color palette.** Defined by the voxel palettes baked into the source assets, not by a separate art direction pass. Train colors in the simulation map to pre-colored train meshes in the vehicles folder. Destination platforms and color-switch indicators use matching palette colors. The simulation's color identity must correspond to available mesh variants; if a color is unavailable in the asset library, it is dropped from the palette.

**Typography.** A single clean sans-serif, used sparingly. Level names, button labels, and failure messages only. Godot's default UI theme is acceptable for the jam; theming polish is a stretch goal.

**Animation.** Minimal but deliberate, implemented via Godot's `Tween` nodes.
- Switches: a crisp 100ms rotation of the switch model when toggled.
- Color switches: same.
- Trigger: a brief scale pulse on both the trigger pad and its linked element when fired.
- Signals: a smooth 150ms transition between red and green indicator states.
- Trains: position interpolated between tile centers over the tick duration. Wheels (separate mesh node on train models) rotated continuously while moving.
- Paint tiles: train color swap at the tile's center, optionally with a brief particle puff.

### 9.14 Color palette and design tokens

The game ships with a single, project-wide color palette derived from the voxel asset library's baked palette. This palette is authoritative for every color used in the game (3D environment, UI, menu accents, overlays, text). It must not be deviated from without Creative Direction sign-off.

The palette reference image is `docs/switchyard_palette.png`. Hex values are authoritative; named labels are for human reference only.

#### 9.14.1 Complete palette

**Greyscale ramp** (7 steps, warm-neutral):

| Hex | Name | Typical use |
|---|---|---|
| `#BEBCC1` | Light | Page and panel backgrounds |
| `#8E8D8B` | Mid-light | Secondary panels, card backgrounds |
| `#797A75` | Mid | Borders, dividers, disabled elements |
| `#5E6460` | Mid-dark | Secondary text, inactive UI chrome |
| `#4D534F` | Dark | Deeper borders, dark panels |
| `#3D3B3E` | Charcoal | Primary text (softer than pure black) |
| `#030002` | Near-black | High-contrast text, darkest shadows |

**Greens** (5 steps, natural):

| Hex | Name | Typical use |
|---|---|---|
| `#00962F` | Bright | Primary CTA (GO button), successful trains, open signals |
| `#218731` | Vivid | Success state indicator, completed level markers |
| `#008024` | Mid | Ground/terrain fill, secondary greens |
| `#116C26` | Deep | Forest/terrain shadow tones |
| `#102D19` | Shadow | Deepest terrain shadow, void-adjacent fills |

**Golds** (5 steps, warm metallic):

| Hex | Name | Typical use |
|---|---|---|
| `#C29327` | Bright | Achievement highlights, par-beat indicators, gold trains |
| `#BC9747` | Warm | Warm metal accents |
| `#B18B20` | Mid | Rail/metal mid-tones |
| `#A37925` | Deep | Shadow on metal surfaces |
| `#655F2D` | Olive | Muted organic tones |

**Oranges/Browns** (4 steps, earthy):

| Hex | Name | Typical use |
|---|---|---|
| `#A96E34` | Orange | Orange trains, wood structures, warm accents |
| `#A15A3A` | Rust | Failure/warning accents, rust-colored trains, closed signals |
| `#8D5031` | Brown | Wooden ties, dirt, structural accents |
| `#574B31` | Dark brown | Deep wood shadow, ground detail |

**Blues** (5 steps, cool):

| Hex | Name | Typical use |
|---|---|---|
| `#2F87C6` | Bright | Secondary CTA, blue trains, info callouts |
| `#346E9C` | Mid | Blue mid-tones |
| `#304E66` | Deep | Deeper blue shadow |
| `#355061` | Steel | Industrial accents |
| `#444F53` | Slate | Cool neutral for tech/UI chrome |

**Reds** (2 steps, muted):

| Hex | Name | Typical use |
|---|---|---|
| `#6D363B` | Wine | Severe warnings, critical failures, closed-signal indicators |
| `#564845` | Ash-red | Muted warm backgrounds, subtle warning tones |

#### 9.14.2 UI design tokens

Assign semantic tokens to specific hex values. Any UI code references tokens, not raw hex, so global palette tweaks are a single-point change.

```gdscript
# scripts/systems/design_tokens.gd
class_name DesignTokens

# Surfaces
const SURFACE_PRIMARY   := Color("#BEBCC1")  # page/background
const SURFACE_SECONDARY := Color("#8E8D8B")  # card/panel
const SURFACE_TERTIARY  := Color("#797A75")  # dividers, disabled
const SURFACE_INVERSE   := Color("#3D3B3E")  # dark panels, tooltips

# Text
const TEXT_PRIMARY      := Color("#030002")  # headings, key text
const TEXT_BODY         := Color("#3D3B3E")  # body text (softer)
const TEXT_SECONDARY    := Color("#5E6460")  # captions, hints
const TEXT_DISABLED     := Color("#797A75")
const TEXT_ON_DARK      := Color("#BEBCC1")  # text on dark surfaces

# Actions
const ACTION_PRIMARY    := Color("#00962F")  # GO, Play, Next Level
const ACTION_SECONDARY  := Color("#2F87C6")  # Options, alternate CTA
const ACTION_GOLD       := Color("#C29327")  # celebratory, achievement

# Feedback
const FEEDBACK_SUCCESS  := Color("#218731")  # completion states
const FEEDBACK_WARNING  := Color("#A15A3A")  # wrong destination, dead end
const FEEDBACK_DANGER   := Color("#6D363B")  # collision, critical

# Borders
const BORDER_LIGHT      := Color("#797A75")
const BORDER_DARK       := Color("#4D534F")
```

The `DesignTokens` class is a namespace of constants, not an autoload. Scripts reference `DesignTokens.ACTION_PRIMARY` directly.

#### 9.14.3 UI application rules

**Title screen.**
- Background: `SURFACE_PRIMARY` with the wordmark in `TEXT_PRIMARY`.
- PLAY button: `ACTION_PRIMARY` fill, `TEXT_ON_DARK` label.
- OPTIONS and CREDITS: `SURFACE_SECONDARY` fill, `TEXT_BODY` label.
- QUIT: same as OPTIONS.

**Level select.**
- Background: `SURFACE_PRIMARY`.
- Completed tile: `FEEDBACK_SUCCESS` fill with `TEXT_ON_DARK` level number.
- In-progress tile: `SURFACE_SECONDARY` with `ACTION_GOLD` accent on the number.
- Unplayed (unlocked) tile: `SURFACE_SECONDARY`, `TEXT_BODY`.
- Locked tile: `SURFACE_TERTIARY` with 60% opacity, padlock icon in `TEXT_DISABLED`.
- Movement divider: thin `BORDER_LIGHT` line.

**PuzzleBoard screen.**
- World background (3D environment floor): `SURFACE_PRIMARY`.
- Top bar: `SURFACE_SECONDARY` with `TEXT_PRIMARY` for level name.
- Control strip: `SURFACE_SECONDARY`.
- GO button: `ACTION_PRIMARY` when enabled, desaturated when disabled.
- STOP button (GO in running phase): `FEEDBACK_WARNING`.
- RESET buttons: `SURFACE_TERTIARY` with `TEXT_BODY`.
- Tick counter (optional): `TEXT_SECONDARY` on `SURFACE_SECONDARY`.

**Overlays.**
- Pause overlay background: `SURFACE_INVERSE` at 70% alpha.
- Pause panel: `SURFACE_PRIMARY`, `TEXT_PRIMARY` header.
- Level complete panel: `SURFACE_PRIMARY` with `FEEDBACK_SUCCESS` "SOLVED!" header; NEXT LEVEL button in `ACTION_PRIMARY`.
- Level failed panel: `SURFACE_PRIMARY` with `FEEDBACK_WARNING` failure type; TRY AGAIN button in `ACTION_PRIMARY` (not warning color, because trying again is the forward action).

**Options screen.**
- Section headers: `TEXT_PRIMARY` on `SURFACE_PRIMARY`.
- Slider tracks: `BORDER_LIGHT`. Slider fills: `ACTION_SECONDARY`. Slider thumbs: `ACTION_PRIMARY`.
- Toggle active: `ACTION_PRIMARY`. Toggle inactive: `SURFACE_TERTIARY`.
- RESET PROGRESS button: `FEEDBACK_DANGER` fill with `TEXT_ON_DARK`, because it's destructive.

#### 9.14.4 In-game (3D scene) application

**Environment.**
- Ground plane under the grid: `SURFACE_PRIMARY` with a very subtle grid pattern in `SURFACE_TERTIARY`.
- Tile bases: `SURFACE_SECONDARY`.
- Rails on track: `SURFACE_TERTIARY` or `BORDER_DARK` (from the baked asset material).
- Track ties (sleepers): `#8D5031` (Brown) from the baked asset material.

**Destination platforms.** Colored to match their target train color (see 9.14.5). Platform base is `SURFACE_INVERSE`; the colored portion uses the train-color hex directly.

**Signals.**
- Closed state indicator: `FEEDBACK_WARNING` (`#A15A3A`) or `FEEDBACK_DANGER` (`#6D363B`) for higher-contrast closed state.
- Open state indicator: `ACTION_PRIMARY` (`#00962F`).

**Trigger pads and symbols.** Pad base in `SURFACE_TERTIARY`, symbol glyphs in `TEXT_PRIMARY`. On activation flash, pulse to `ACTION_GOLD`.

**Color switch indicators.** The color chip on each switch uses the designated train color directly, at full saturation.

#### 9.14.5 Train color palette (reconciled)

The aspirational six-color train palette (red, blue, yellow, green, purple, orange) is rejected because the asset palette does not contain purple and the available reds are muted rather than saturated.

**Final train palette** is a subset of five colors chosen for maximum mutual distinguishability within the available palette:

| Train color name | Hex | Source palette group |
|---|---|---|
| Blue | `#2F87C6` | Blues / Bright |
| Green | `#00962F` | Greens / Bright |
| Gold | `#C29327` | Golds / Bright |
| Orange | `#A96E34` | Oranges-Browns / Orange |
| Rust | `#A15A3A` | Oranges-Browns / Rust |

**Color usage constraints by level difficulty:**
- Movements 1 and 2 (Levels 1 to 10): maximum two colors per level, drawn from {Blue, Green, Gold}. These three are maximally distinct and safe for all viewers.
- Movement 3 (Levels 11 to 15): up to three colors per level, drawn from {Blue, Green, Gold}.
- Movements 4 and 5 (Levels 16 to 25): up to four colors per level. Orange may be introduced. Rust should appear only in capstone levels where its similarity to Orange is part of the intentional challenge.

**Rust/Orange proximity caveat.** Rust (`#A15A3A`) and Orange (`#A96E34`) are warm neighbors and can be difficult to distinguish for some viewers. If both appear in the same level:
- Ensure at least one additional unambiguous visual differentiator (shape decal on the train roof, distinct headlight color, different wheel assembly from the asset library).
- Never place Rust and Orange destinations adjacent on the board.
- Document this constraint explicitly in level comments.

#### 9.14.6 Accessibility and palette substitution

No runtime palette substitution is planned for the jam. Colorblind-friendly defaults are engineered by the level authoring constraints above (limit palette in early levels, require secondary visual differentiators when warm neighbors coexist).

Post-launch, a colorblind-mode toggle could remap:
- Orange → Blue-green (`#346E9C` mix with green).
- Rust → Purple (outside current palette; would require asset work).

This is a post-launch consideration, not MVP.

---

## 10. PuzzleBoard screen in detail

### 10.1 Scene tree

```
PuzzleBoard (Node3D)
├── Environment
│   ├── Camera3D (orthographic, fixed angle)
│   ├── DirectionalLight3D (key)
│   ├── DirectionalLight3D (fill)
│   └── WorldEnvironment
├── Board (Node3D, container for tile instances)
│   └── [tiles instantiated by LevelLoader]
├── Trains (Node3D, container for train instances)
│   └── [trains instantiated by LevelLoader]
├── Effects (Node3D, container for particle/pulse effects)
└── UI (CanvasLayer)
    ├── TopBar (Control)
    ├── ControlStrip (Control)
    ├── TrainStatusIndicators (Control)
    └── OverlayContainer (Control, holds pause/complete/failed overlays)
```

### 10.2 Phase visualization

The PuzzleBoard visually communicates its current phase.

**Planning phase.**
- Interactive primitives (switches, color switches) have a subtle pulse or glow.
- GO button is primary-colored and active.
- Trains are visible at their start positions, stationary.
- No tick counter shown.

**Running phase.**
- Interactive primitives are dimmed (roughly 60% opacity).
- GO button transforms to STOP (secondary color).
- Trains animate.
- Tick counter visible if enabled in settings.

**Success / failure phase.**
- Appropriate overlay is shown.
- Board remains visible behind the overlay with relevant tile(s) highlighted.

### 10.3 Interaction model

**Planning phase.**
- Hover over an interactive primitive: cursor changes to a pointer, tile emits a subtle outline glow.
- Click an interactive primitive: its state toggles. Audio click plays. State indicator updates with a 100ms tween.
- Click a non-interactive primitive: no effect, no feedback (avoid "you can't click that" frustration).
- Click GO: transition to running phase.

**Running phase.**
- All interactive primitives are visually dimmed.
- All Tile `Area3D` nodes have their `input_ray_pickable` property set to `false`, disabling click detection at the physics layer. Visual dimming is a UX signal; the pickable flag is the actual lock. Both must be applied.
- Trains animate tile-by-tile at the configured tick rate.
- Click STOP: halt simulation immediately; freeze all Tweens; return to planning with configuration intact. Trains snap back to their pre-run start positions.
- Clicks on interactive primitives during running: physically impossible (not merely ignored). This is critical to prevent state desync if a player rapid-clicks during the phase transition moment.

**Input-lock management: single point of control.** The input lock must be driven by phase transitions, not by individual buttons. Implement exactly one method on the ViewController:

```gdscript
func _apply_phase(new_phase: String) -> void:
    var interactive = (new_phase == "planning")
    for tile in _tiles.values():
        var area := tile.get_node_or_null("Area3D") as Area3D
        if area == null:
            continue
        # Only switches and color switches are ever clickable, regardless of phase.
        # Non-interactive tiles stay non-pickable always.
        if tile is SwitchTile or tile is ColorSwitchTile:
            area.input_ray_pickable = interactive
        else:
            area.input_ray_pickable = false
    _update_tile_dimming(new_phase)
```

`_apply_phase` is called once from a single signal handler wired to `GameState.phase_changed`. Every path back to `planning` (STOP, RESET RUN, RESET LEVEL, TRY AGAIN on failure, REPLAY from success) must route through this handler by setting `GameState.phase`. There is no other code that touches `input_ray_pickable`. This is the only way to guarantee the lock is always correctly restored.

**Post-outcome.**
- Overlay consumes clicks outside itself.
- Board behind overlay is interactable only through the overlay buttons.

### 10.4 Click handling

Mouse clicks are routed as follows:

1. Player clicks somewhere on the screen.
2. InputController's `_unhandled_input` catches the event.
3. If it's a UI click (button, etc.), CanvasLayer consumes it first; InputController does not fire.
4. Otherwise, InputController casts a ray from the camera through the click position.
5. If the ray hits an `Area3D` belonging to a Tile, the Tile's `tile_clicked` signal fires.
6. InputController receives `tile_clicked` and dispatches to Simulation if the current phase allows.

This keeps 3D board clicks and 2D UI clicks cleanly separated.

**Overlay click blocking.** Every overlay scene (pause, complete, failed) must include a full-screen `ColorRect` as the first child of its root `Control`. This ColorRect has:
- `anchor_right = 1.0`, `anchor_bottom = 1.0` (full screen).
- `mouse_filter = MOUSE_FILTER_STOP`.
- Optional tint: `SURFACE_INVERSE` at 70% alpha for pause, transparent for overlays that don't dim the board.

This ColorRect swallows any click that doesn't land on an overlay button, preventing the classic bug where clicking an overlay button "passes through" and also toggles a switch underneath. A fully transparent ColorRect with `MOUSE_FILTER_STOP` works identically to an opaque one for click-blocking; pick based on whether the overlay should dim the board.

**Phase-gated 3D input.** During `running`, `success`, and `failure` phases, Tile `Area3D` click detection must be disabled outright, not merely visually dimmed. The simplest implementation: the PuzzleBoard root holds a reference to a `Board` node (the Node3D container for all tiles), and its `process_mode` or a boolean flag on the InputController gates whether 3D raycasts run at all. This is belt and suspenders with the overlay ColorRect, which is appropriate.

---

## 11. Accessibility

### 11.1 Input

The game must be playable entirely with a mouse. Keyboard shortcuts are provided as a nice-to-have (see Section 12.9). Touch support is a stretch goal.

### 11.2 Color accessibility

The game relies heavily on color distinctions (train colors, color switch designations, destinations). The palette is fixed by the asset library (see Section 9.14) and cannot be swapped at runtime for MVP.

Mitigations built into the design:

- **Small distinct palette.** The final train palette (Section 9.14.5) is five colors, not six. Three of those five (Blue, Green, Gold) are maximally distinct and cover Movements 1 to 3. The warm-neighbor pair (Orange, Rust) only appears in later Movements where players have had time to calibrate.
- **Level-authoring constraints.** Early levels use only two colors per puzzle and only from the safe subset. This gives colorblind players a long on-ramp before warm neighbors enter the vocabulary.
- **Shape backing.** Every train color is redundantly encoded with a shape symbol decal on the train roof or destination platform. Color switches carry both a color chip and the matching shape symbol. Destinations do the same.
- **Secondary visual differentiators in hard cases.** If a level must include both Orange and Rust, the level authoring rule in Section 9.14.5 requires an additional visual differentiator (shape, headlight, wheel variant).

A runtime high-contrast mode and an alternate colorblind palette toggle are both stretch goals, not MVP. Substituting colors at runtime would require recoloring baked voxel palettes, which is more engineering effort than the jam has room for.

### 11.3 Motion and comfort

- **Reduced motion setting** (see 9.10). Disables camera shake, particle effects, and celebratory animations. Functional animations (train movement, Tween transitions) remain.
- **No flashing content.** No strobes, no rapid color cycling.
- **No time pressure.** The game has no timer. Players may take as long as they need on any puzzle.

### 11.4 Text and legibility

- Minimum 14pt body text.
- Minimum 16pt button labels.
- High-contrast text against UI backgrounds.
- Failure messages always include text, never communicated by color alone.

---

## 12. Technical architecture

### 12.0 Coordinate system reference

This section is authoritative. Every scene, script, and asset in the project must conform to these conventions. Any deviation is a bug.

**World axes.**
- `+X` is east. `-X` is west.
- `+Y` is up. `-Y` is down.
- `+Z` is south (into the screen from the default camera angle). `-Z` is north.

**Grid coordinates.** Level JSON uses integer `(x, y)` where:
- `x` maps to world `+X`.
- `y` maps to world `+Z` (south-positive).
- A grid cell at `(gx, gy)` has its center at world `Vector3(gx + 0.5, 0, gy + 0.5)`. Tile models are placed at this center.

**Directions.** Four cardinal directions, represented as integer degrees measured clockwise from north:

| Direction | Degrees | Unit vector (grid) | Unit vector (world) |
|---|---|---|---|
| North | 0 | `Vector2i(0, -1)` | `Vector3(0, 0, -1)` |
| East | 90 | `Vector2i(1, 0)` | `Vector3(1, 0, 0)` |
| South | 180 | `Vector2i(0, 1)` | `Vector3(0, 0, 1)` |
| West | 270 | `Vector2i(-1, 0)` | `Vector3(-1, 0, 0)` |

Helper functions in `scripts/simulation/directions.gd`:

```gdscript
class_name Directions

const NORTH := 0
const EAST  := 90
const SOUTH := 180
const WEST  := 270

const OFFSETS := {
    NORTH: Vector2i(0, -1),
    EAST:  Vector2i(1, 0),
    SOUTH: Vector2i(0, 1),
    WEST:  Vector2i(-1, 0),
}

static func offset(direction: int) -> Vector2i:
    return OFFSETS[direction]

static func opposite(direction: int) -> int:
    return (direction + 180) % 360

static func rotate_cw(direction: int, steps: int = 1) -> int:
    return (direction + 90 * steps) % 360
```

**Tile orientation.** Each tile has an `orientation` property (0, 90, 180, or 270 degrees). The orientation rotates the tile's local entry/exit relationships clockwise. For example, a curved track with local `(entry=SOUTH, exit=EAST)` at orientation 0 becomes `(entry=WEST, exit=SOUTH)` at orientation 90.

**Required lookup tables.** Every tile type with directional behavior must define a class-level constant mapping orientation to entry/exit edges:

```gdscript
# In TrackCurveTile.gd
const LOCAL_CONNECTIONS = {
    # orientation: [edge_a, edge_b] (the two edges connected by this curve)
    0:   [Directions.SOUTH, Directions.EAST],
    90:  [Directions.WEST,  Directions.SOUTH],
    180: [Directions.NORTH, Directions.WEST],
    270: [Directions.EAST,  Directions.NORTH],
}
```

This is non-negotiable. Do not compute rotations at runtime with trig. Declare the lookup, reference it, trust it.

**Pivot convention and normalization procedure.** All tile scenes must render their mesh such that the visual bottom sits on the Y=0 plane and the mesh is centered on the XZ footprint of its 1m tile. Source glTF assets are not trusted to conform; every tile scene enforces this itself.

**Required tile scene structure.** Every tile scene uses a three-node structure:

```
TileRoot (Node3D with Tile.gd script)
├── MeshOffset (Node3D with corrective translation)
│   └── MeshInstance3D (loads the glTF)
└── Area3D (with CollisionShape3D for click detection)
```

The TileRoot sits at the tile's grid position (`Vector3(gx + 0.5, 0, gy + 0.5)`). The MeshOffset holds any corrective translation needed to make the source mesh sit correctly on the tile. The Area3D is a child of TileRoot (not MeshOffset) with its own 1m cubed CollisionShape3D positioned at local `Vector3(0, 0.5, 0)`.

**Normalization procedure for each new tile scene:**

1. Import the glTF as a child of MeshOffset with MeshOffset at local `Vector3(0, 0, 0)`.
2. In the Godot editor, inspect the MeshInstance3D's `get_aabb()` (visible in the inspector as the mesh's bounding box).
3. Compute the required offset:
   - `offset.x = -aabb.position.x - aabb.size.x / 2` (center on X)
   - `offset.y = -aabb.position.y` (bottom on Y=0)
   - `offset.z = -aabb.position.z - aabb.size.z / 2` (center on Z)
4. Apply this offset as MeshOffset's `position`. Do NOT modify the MeshInstance3D directly, do NOT modify the source glTF.
5. Save the scene. The offset is now baked into the tile scene and never needs to be computed again for this tile type.

**Why MeshOffset rather than editing the mesh directly?** Three reasons: the glTF remains untouched and re-importable, the offset is visible in the scene tree for debugging, and any future tile that reuses the same mesh can share the offset by inheriting the scene.

**Pivot verification test.** The Phase 2 dev test scene must include axis-aligned debug markers (1m cubes at Y=0 placed at each tile position) that the tile meshes visually sit on top of. If any tile clips into a marker or floats above it, its MeshOffset is wrong. Fix before proceeding.

**Camera reference.** The orthographic camera looks at the grid from `(+X, +Y, -Z)` direction, tilted ~30 degrees off vertical and rotated ~45 degrees around Y. From the player's perspective, this means grid `+x` goes toward the lower-right of the screen and grid `+y` goes toward the lower-left. This is the standard tabletop-isometric convention.



### 12.1 Platform and stack

**Engine:** Godot 4.x (4.3 or later recommended for stable glTF import behavior).

**Language:** GDScript for simulation, view, and input layers. C# is acceptable if the developer prefers it.

**Rendering:** Godot's built-in 3D renderer, forward-plus or mobile rendering mode. Scope is small enough that renderer choice is not performance-critical.

**Deployment target:** Native Windows executable as primary target. HTML5 export is a stretch goal.

### 12.2 Project structure

```
switchyard/
├── project.godot
├── export_presets.cfg
├── assets/
│   ├── vehicles/          (voxel glTF: trains)
│   ├── terrain/           (voxel glTF: track, env, props)
│   ├── audio/
│   │   ├── sfx/
│   │   └── music/
│   └── ui/
│       ├── icons/
│       └── fonts/
├── scenes/
│   ├── main.tscn
│   ├── screens/
│   │   ├── boot_splash.tscn
│   │   ├── title_screen.tscn
│   │   ├── level_select.tscn
│   │   ├── loading.tscn
│   │   ├── puzzle_board.tscn
│   │   ├── options_screen.tscn
│   │   └── credits_screen.tscn
│   ├── overlays/
│   │   ├── pause_overlay.tscn
│   │   ├── level_complete_overlay.tscn
│   │   └── level_failed_overlay.tscn
│   └── tiles/
│       ├── track_straight.tscn
│       ├── track_curve.tscn
│       ├── switch.tscn
│       ├── color_switch.tscn
│       ├── one_way.tscn
│       ├── paint_tile.tscn
│       ├── trigger_pad.tscn
│       ├── signal.tscn
│       ├── start_tile.tscn
│       ├── destination.tscn
│       └── train.tscn
├── scripts/
│   ├── systems/
│   │   ├── game_state.gd
│   │   ├── scene_manager.gd
│   │   ├── audio_manager.gd
│   │   └── save_system.gd
│   ├── simulation/
│   │   ├── simulation.gd
│   │   ├── level_definition.gd
│   │   ├── tick_engine.gd
│   │   └── path_resolver.gd
│   ├── tiles/
│   │   ├── tile.gd                (base class)
│   │   ├── switch_tile.gd
│   │   ├── color_switch_tile.gd
│   │   └── ...
│   ├── view/
│   │   ├── view_controller.gd
│   │   ├── train_view.gd
│   │   └── tile_view.gd
│   ├── input/
│   │   └── input_controller.gd
│   └── ui/
│       ├── button.gd
│       └── overlay.gd
├── levels/
│   ├── level_01.json
│   ├── ...
│   └── level_25.json
└── docs/
    ├── asset_manifest.md
    └── design_notes.md
```

### 12.3 Asset discovery protocol

**This section is non-negotiable and must be executed before any level authoring or view-layer work begins.**

The `assets/vehicles/` and `assets/terrain/` folders contain a pre-existing voxel asset library. The quantity, naming, and coverage of these assets is not assumed; discovery is the engineering team's first task on Hour 1 of the jam.

#### 12.3.1 Discovery deliverable

Produce an `asset_manifest.md` file in `docs/` that inventories every asset and maps it to a logical role in the game. The manifest has the following structure:

```markdown
# Asset Manifest

**Vehicles (assets/vehicles/)**

| File | Logical role | Color | Material approach | Notes |
|---|---|---|---|---|
| train-v1-blue.gltf | train | blue | palette texture | separate wheels node |
| train-v1-red.gltf | train | red | palette texture | |

**Terrain (assets/terrain/)**

| File | Logical role | Orientation | Material approach | Notes |
|---|---|---|---|---|
| track-straight.gltf | track_straight | n/a | palette texture | 1m tile footprint |
| track-curve.gltf | track_curve | 90deg | palette texture | curves +X to +Z |

**Material Approach Legend**

Every asset must be categorized by how its voxel colors are encoded. This determines the color-swap strategy available:

- **palette texture**: material has a `baseColorTexture` sampling a small palette image. Color swap requires shader or texture replacement. Not compatible with simple `albedo_color` override.
- **vertex colors**: mesh has per-vertex color data baked in. `albedo_color` on the material will MULTIPLY with vertex color, producing muddy results. Color swap requires either a custom shader (replace vertex color channel) or stripping vertex colors on import.
- **albedo only**: material has a single `albedo_color` with no texture or vertex colors. Safe for simple albedo override. This is the ideal case for runtime recoloring.

**Resolution strategy per approach:**

- Assets using "albedo only": Option B (material override) from GDD Section 12.6. Cleanest.
- Assets using "palette texture": Option C (pre-load visibility toggling) from GDD Section 12.6. Brute force but foolproof.
- Assets using "vertex colors": Either write a custom shader OR enable Godot's import-time "Discard Vertex Colors" flag, then treat as "albedo only." Decide at Phase 0 time.

**Coverage Assessment**

- Track (straight): available
- Track (curve): available, one variant, rotate in engine
- Switch: no dedicated asset, composite from track pieces + indicator
- Color switch: as above, plus color chip decal
- One-way: straight track + arrow decal overlay
- Paint tile: no asset, use track + procedural paint splash
- Trigger: no asset, use small decal ring
- Signal: pending check
- Destination platform: pending check

**Color Palette Availability**

Available train mesh colors: blue
Target palette (per GDD 9.14.5): Blue, Green, Gold, Orange, Rust
Gaps: Green, Gold, Orange, Rust meshes not present
Resolution: use material override (GDD 12.6 Option B) to produce all five train colors from the blue mesh at runtime, substituting the material's albedo with the target hex from 9.14.5.
```

#### 12.3.2 Handling asset gaps

For every logical primitive not covered by an existing asset, choose one of three responses in priority order:

1. **Composite from existing assets.** If the primitive can be faked by combining existing meshes, do that. Note the composite in the manifest.
2. **Procedural Godot primitives.** Use Godot's built-in `MeshInstance3D` with procedural geometry (boxes, cylinders) styled to roughly match the voxel aesthetic. Acceptable for indicators, effects, and simple missing pieces.
3. **Drop the primitive.** If a primitive has no asset and cannot be faked cleanly, escalate to Creative Direction. The fallback is cutting that primitive from the vocabulary, which cascades into level design.

Never block on waiting for new asset authoring during the jam.

#### 12.3.3 Color palette reconciliation

The canonical train palette is defined in Section 9.14.5: **Blue (`#2F87C6`), Green (`#00962F`), Gold (`#C29327`), Orange (`#A96E34`), Rust (`#A15A3A`)**. These five colors are the reconciled intersection of the simulation's needs and the voxel asset library's available hues.

Asset manifest reality check: verify during Hour 1 of the jam that mesh variants exist for at least three of these train colors (Blue, Green, Gold are highest priority). If fewer than three exist in the asset library, escalate immediately. Three colors is the absolute floor for a meaningful Movement 2 onward, and anything less forces cutting puzzle types.

If only Blue is available as a train mesh (for example, only `train-v1-blue.gltf` exists in `assets/vehicles/`), apply the train color swapping approach from Section 12.6 (material override) to produce the remaining four colors at runtime from the single mesh. This keeps the palette intact without asset-authoring work.

### 12.4 Architecture layers

See Section 6 for the full architectural overview. Summary:

- **Data layer.** Level JSON, asset manifest.
- **Simulation layer.** Pure GDScript, no Node references, deterministic.
- **View layer.** Godot scenes, Tween animations, signal subscribers.
- **Input layer.** Click routing, keyboard handling.

Unidirectional data flow: input to simulation to view. Godot signals are the glue.

### 12.5 Train-on-track movement model

Trains move tile-to-tile on each tick, with visual interpolation handled by Godot's `Tween` system between ticks.

**Tween duration locks to tick duration.** Each train's Tween duration equals the current tick duration exactly (500ms at 1x speed, 250ms at 2x). Never compute tween timing from real time, frame delta, or any other source. If the simulation waits for `tick_animations_complete` before advancing (it does, per Section 6.4), this ensures visual and simulation state never drift, even on slow hardware.

**Two-stage tween through curves.** A naive implementation that tweens from current tile center directly to next tile center will visibly "cut the corner" on curved tiles, producing a diagonal motion that violates the on-rails visual fantasy and can make two trains on adjacent curves appear to overlap when the simulation has them separated. To prevent this, the view layer inspects the destination tile's type each tick:

- If the destination tile is a **straight, one-way, paint, or trigger tile**, use a single-segment tween from current center to destination center. Duration is the full tick duration.
- If the destination tile is a **curve**, split the tween into two segments:
  1. First half of the tick duration: tween from current center to the shared edge point between current and destination tiles.
  2. Second half: tween from that edge point to the destination center, with train rotation smoothly interpolating to the curve's exit direction during this leg.

This keeps the visible train strictly on the track geometry at the cost of a slightly more complex view controller. The implementation is a `parallel` Tween with two chained `tween_property` calls on `position` and `rotation:y`.

```gdscript
# In TrainView node, attached to each train instance.

@onready var model: Node3D = $Model
@onready var wheels: Node3D = $Model/Wheels

var current_tween: Tween = null
var wheels_rotating: bool = false

func animate_to(target_position: Vector3, target_rotation: float, duration: float, via_curve: bool = false, edge_point: Vector3 = Vector3.ZERO) -> void:
    if current_tween:
        current_tween.kill()
    current_tween = create_tween()
    wheels_rotating = true

    if via_curve:
        # Two-stage: current -> edge -> destination
        var half = duration * 0.5
        current_tween.tween_property(self, "position", edge_point, half)
        current_tween.tween_property(self, "position", target_position, half)
        # Rotation interpolates across the full duration in parallel
        var rot_tween = current_tween.parallel()
        rot_tween.tween_property(self, "rotation:y", target_rotation, duration)
    else:
        current_tween.set_parallel(true)
        current_tween.tween_property(self, "position", target_position, duration)
        current_tween.tween_property(self, "rotation:y", target_rotation, duration)

    current_tween.finished.connect(func(): wheels_rotating = false)

func _process(delta: float) -> void:
    if wheels_rotating:
        wheels.rotate_x(delta * 10.0)  # arbitrary spin rate
```

The `edge_point` is computed by the ViewController as the midpoint between the current tile's center and the destination tile's center along their shared edge. This is a pure math operation, no raycasting needed.

### 12.6 Train color swapping

Because train assets are per-color glTF files, swapping a train's color at runtime (in response to a paint tile) requires one of the following approaches:

**Option A: Swap mesh instance.** On color change, hide the current train's model and instantiate the new-color train scene as a child. Cheap but causes a one-frame visual pop.

**Option B: Material override.** On color change, iterate the train's MeshInstance3D children and override their albedo colors. Works if the voxel assets use a simple palette material. Smoother visually. Recommended.

**Option C: Pre-load all variants, swap visibility.** Each train instance contains all color variants as children; color change shows one and hides the rest. Uses more memory but is the fastest visual swap. Acceptable for this scope.

Choose based on what the asset materials support. Discover this during the asset manifest phase.

### 12.7 State representation

The authoritative simulation state is a GDScript dictionary:

```gdscript
# Simulation.state
{
    "level_id": "level_12",
    "phase": "planning",              # "planning" | "running" | "success" | "failure"
    "tick": 0,
    "configuration": {                # player-mutable during planning
        "switches": {"switch_a": "left", "switch_b": "right"},
        "signals": {"signal_a": "open"}
    },
    "trains": [
        {
            "id": "train_1",
            "color": "red",
            "position": Vector2i(3, 4),
            "direction": 90,           # degrees: 0 = north, 90 = east, etc.
            "status": "moving",        # "queued" | "moving" | "held" | "arrived" | "failed"
            "queue_index": 0,
            "departure_tick": 0
        }
    ],
    "failure": null                    # or { type, tile, tick, train_ids }
}
```

This dictionary is fully serializable (convertible to JSON with minor massaging for Vector2i).

### 12.8 Scene management and transitions

SceneManager implements a standard fade-to-black transition between full scene changes.

```gdscript
# scripts/systems/scene_manager.gd
extends Node

const FADE_DURATION = 0.3

signal transition_complete

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect

func _ready() -> void:
    _fade_layer = CanvasLayer.new()
    _fade_layer.layer = 128
    _fade_rect = ColorRect.new()
    _fade_rect.color = Color.BLACK
    _fade_rect.anchor_right = 1.0
    _fade_rect.anchor_bottom = 1.0
    _fade_rect.modulate.a = 0.0
    _fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _fade_layer.add_child(_fade_rect)
    add_child(_fade_layer)

func change_scene(path: String) -> void:
    await _fade_out()
    get_tree().change_scene_to_file(path)
    await _fade_in()
    transition_complete.emit()

func _fade_out() -> void:
    _fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
    var t = create_tween()
    t.tween_property(_fade_rect, "modulate:a", 1.0, FADE_DURATION)
    await t.finished

func _fade_in() -> void:
    var t = create_tween()
    t.tween_property(_fade_rect, "modulate:a", 0.0, FADE_DURATION)
    await t.finished
    _fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
```

Overlays (pause, complete, failed) do not use SceneManager; they are added as children of the current scene and animated in with their own Tween.

### 12.9 Input action map

Defined in `project.godot` under `[input]`. Standard actions for the game:

| Action | Default binding |
|---|---|
| `ui_accept` | Enter, Space |
| `ui_cancel` | Escape |
| `ui_up`, `ui_down`, `ui_left`, `ui_right` | Arrow keys, WASD |
| `game_go` | G, Space (play screen only) |
| `game_reset_run` | R |
| `game_reset_level` | Shift+R |
| `game_pause` | Escape (play screen only) |
| `game_speed_toggle` | T |
| `debug_skip_level` | F9 (debug builds only) |
| `debug_complete_level` | F10 (debug builds only) |

`ui_cancel` context-dependent: on TitleScreen it quits, on LevelSelect it returns to TitleScreen, on PuzzleBoard it opens PauseOverlay.

### 12.10 Determinism guarantee

The simulation must be fully deterministic. Given the same initial configuration and the same player-configured states, the run produces identical results every time. No random number generation. No time-based behaviors beyond the animation tick rate, which is purely cosmetic.

This is load-bearing for puzzle design and for the replay feature.

### 12.11 Performance budget

Target 60fps on a mid-range gaming laptop. The scope (at most 140 tiles, at most 6 trains, voxel geometry with low polygon counts, fixed camera) makes this trivial. No optimization work is expected beyond avoiding obvious mistakes:

- Do not reinstantiate the entire tile hierarchy every tick.
- Do not load assets from disk at runtime outside of initial level load.
- Reuse Tween instances where possible.
- Pool effect particles rather than instancing new nodes per event.

---

## 13. Save, persistence, and settings

### 13.1 Player progress

Progress is stored as a single file: `user://progress.save`.

**Format.** JSON.

**Schema:**

```json
{
  "version": 1,
  "created": "2026-04-24T12:00:00Z",
  "last_played": "2026-04-24T15:30:00Z",
  "levels": {
    "level_01": { "completed": true, "best_ticks": 4, "attempts": 1 },
    "level_02": { "completed": true, "best_ticks": 7, "attempts": 3 },
    "level_03": { "completed": false, "attempts": 5 }
  },
  "unlocked_movements": [1, 2, 3]
}
```

**SaveSystem API:**

```gdscript
# scripts/systems/save_system.gd
class_name SaveSystem
extends RefCounted

const SAVE_PATH = "user://progress.save"
const VERSION = 1

static func load_progress() -> Dictionary:
    if not FileAccess.file_exists(SAVE_PATH):
        return _default_progress()
    var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
    var text = f.get_as_text()
    f.close()
    var data = JSON.parse_string(text)
    if data == null or data.get("version") != VERSION:
        return _default_progress()
    return data

static func save_progress(progress: Dictionary) -> void:
    progress["last_played"] = Time.get_datetime_string_from_system()
    var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    f.store_string(JSON.stringify(progress))
    f.close()

static func _default_progress() -> Dictionary:
    return {
        "version": VERSION,
        "created": Time.get_datetime_string_from_system(),
        "last_played": Time.get_datetime_string_from_system(),
        "levels": {},
        "unlocked_movements": [1]
    }

static func reset_progress() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(SAVE_PATH)
```

Progress is saved at the following moments:
- Immediately after a level is completed successfully.
- On QUIT from any screen.
- On returning to TitleScreen from any screen.
- Every 60 seconds during active play (safety net).

### 13.2 Settings persistence

Settings are stored separately at `user://settings.cfg` using Godot's `ConfigFile` for human readability:

```
[audio]
master_volume=1.0
music_volume=0.7
sfx_volume=1.0

[visual]
default_tick_speed=1
camera_shake=true
reduced_motion=false

[gameplay]
show_tick_counter=false
confirm_abandon_run=true
```

**SettingsManager API:**

```gdscript
# Settings is an autoload that wraps ConfigFile.
func get_value(section: String, key: String, default: Variant) -> Variant:
    ...
func set_value(section: String, key: String, value: Variant) -> void:
    ...
func save() -> void:
    ...
func load() -> void:
    ...
```

Settings are loaded on game startup and saved on exit from OptionsScreen.

### 13.3 Progression rules

Level unlock logic:

```gdscript
func is_level_unlocked(level_id: String, progress: Dictionary) -> bool:
    var level_num = _parse_level_num(level_id)
    var movement = _movement_for_level(level_num)
    return movement in progress.unlocked_movements

func on_level_completed(level_id: String, progress: Dictionary) -> void:
    progress.levels[level_id] = {
        "completed": true,
        "best_ticks": current_run_ticks,
        "attempts": (progress.levels.get(level_id, {}).get("attempts", 0) + 1)
    }
    # Unlock the next movement if any level in the current movement is completed
    var movement = _movement_for_level(_parse_level_num(level_id))
    if movement + 1 not in progress.unlocked_movements and movement < 5:
        progress.unlocked_movements.append(movement + 1)
```

---

## 14. Audio implementation

### 14.1 Audio bus structure

Three buses in `project.godot` (or set up in the Audio dock):

- **Master.** Global output.
- **Music.** Music tracks route here. Controlled by Music volume setting.
- **SFX.** All sound effects route here. Controlled by SFX volume setting.

### 14.2 SFX library

| Name | File | Trigger |
|---|---|---|
| `click` | `assets/audio/sfx/click.ogg` | Switch toggle |
| `go` | `assets/audio/sfx/go_button.ogg` | GO button pressed |
| `tick` | `assets/audio/sfx/tick.ogg` | Each tick during run (subtle) |
| `chug_loop` | `assets/audio/sfx/chug_loop.ogg` | Trains in motion |
| `trigger` | `assets/audio/sfx/trigger_chime.ogg` | Trigger pad activated |
| `signal_open` | `assets/audio/sfx/signal_open.ogg` | Signal changes to open |
| `signal_close` | `assets/audio/sfx/signal_close.ogg` | Signal changes to closed |
| `paint` | `assets/audio/sfx/paint_swap.ogg` | Train color change |
| `arrive` | `assets/audio/sfx/arrive.ogg` | Train reaches correct destination |
| `success` | `assets/audio/sfx/success.ogg` | All trains delivered |
| `collision` | `assets/audio/sfx/collision.ogg` | Collision failure |
| `fail_soft` | `assets/audio/sfx/fail_soft.ogg` | Wrong destination / dead end |
| `ui_hover` | `assets/audio/sfx/ui_hover.ogg` | Menu button hover |
| `ui_click` | `assets/audio/sfx/ui_click.ogg` | Menu button click |

### 14.3 AudioManager API

```gdscript
# scripts/systems/audio_manager.gd
extends Node

var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}

func _ready() -> void:
    # Pre-create a pool of SFX players to allow overlapping sounds
    for i in range(8):
        var p = AudioStreamPlayer.new()
        p.bus = "SFX"
        add_child(p)
        _sfx_players.append(p)
    _music_player = AudioStreamPlayer.new()
    _music_player.bus = "Music"
    add_child(_music_player)

func play_sfx(name: String) -> void:
    var stream = _load_sfx(name)
    if not stream:
        return
    var player = _get_free_sfx_player()
    player.stream = stream
    player.play()

func play_music(name: String, fade_in: float = 1.0) -> void:
    ...

func stop_music(fade_out: float = 1.0) -> void:
    ...

func _get_free_sfx_player() -> AudioStreamPlayer:
    for p in _sfx_players:
        if not p.playing:
            return p
    return _sfx_players[0]  # all busy, steal the oldest

func _load_sfx(name: String) -> AudioStream:
    if name in _sfx_cache:
        return _sfx_cache[name]
    var path = "res://assets/audio/sfx/%s.ogg" % name
    var stream = load(path)
    _sfx_cache[name] = stream
    return stream
```

### 14.4 Music

Music is a stretch goal. If included, a single ambient loop plays throughout menus and gameplay. If cut for time, the game ships silent and is still complete.

---

## 15. Production plan for the 1-day jam

### 15.1 Schedule (assuming a 10-hour working day)

**Hour 1: Asset discovery and foundation.**
- Inventory `assets/vehicles/` and `assets/terrain/`. Produce `docs/asset_manifest.md`.
- Identify coverage gaps and plan fallbacks.
- Reconcile the color palette against available train variants.
- Create the Godot project, set up folder structure, configure autoloads and input actions.
- Import a handful of representative assets to verify the pipeline works end-to-end.

**Hour 2: Scene scaffolding.**
- Build `puzzle_board.tscn` with camera, lighting, empty Board and Trains containers.
- Build one tile scene (straight track) as a template for others.
- Load a hand-authored test level JSON and instantiate tiles at the correct grid positions.
- Verify camera framing and lighting read well on voxel geometry.

**Hour 3: Simulation core (part 1).**
- Implement `Simulation`, `LevelDefinition`, and tick engine per Sections 7.1 and 7.2.
- Implement track segment, switch, and one-way tile primitives.
- Wire up signals between Simulation and a stub ViewController.
- Verify a test level resolves correctly in console output.

**Hour 4: Simulation core (part 2) and view integration.**
- Implement ViewController and TrainView with Tween-based animation.
- Implement click handling and planning-phase state mutations.
- First end-to-end play-through: click switch, hit GO, watch train arrive.

**Hour 5: Remaining primitives.**
- Color switches, paint tiles, triggers, signals.
- Tile-effect resolution order verified with test cases per Section 7.1.

**Hour 6: Screens and flow.**
- TitleScreen, LevelSelect, Loading, CreditsScreen.
- SceneManager with fade transitions.
- Pause, Complete, and Failed overlays.

**Hour 7: Level authoring (part 1).**
- Author levels 1 through 10. Verify each is solvable. Use only primitives backed by the asset manifest.

**Hour 8: Level authoring (part 2).**
- Author levels 11 through 20.

**Hour 9: Level authoring (part 3), audio, polish.**
- Author levels 21 through 25.
- Integrate SFX from the library.
- Polish visual transitions and tween timing.
- Save/load system verified end-to-end.

**Hour 10: Test, fix, ship.**
- Full playthrough from level 1 to 25.
- Fix anything that breaks.
- Export native executable.
- Attempt HTML5 export if time allows.
- Deploy.

### 15.2 Cut scope if behind schedule

Scope cuts, in priority order from least to most painful:

1. **Music.** Ship without background music.
2. **Fancy overlays.** Simplified complete/failed panels without animation.
3. **Credits screen.** Replace with a static image.
4. **Level count.** Cut from 25 to 15 levels.
5. **Signals (primitive 7).** End vocabulary at six primitives.
6. **Triggers (primitive 6).** Much bigger cut; only if simulation is genuinely failing.

Do **not** cut:
- The plan-then-execute loop.
- Determinism.
- Clear failure visualization.
- Save system (players need to resume across sessions).
- Pause functionality.

### 15.3 Claude Code integration strategy

- **Asset discovery (Hour 1)** is a natural Claude Code task. Point it at `assets/vehicles/` and `assets/terrain/`, have it enumerate files, parse glTF metadata, and produce a first draft of the manifest.
- **Simulation layer** is where Claude Code shines. Pure GDScript, well-specified, testable. Delegate aggressively. Review carefully, especially the tick order of operations.
- **Scene scaffolding** is a middle case. Claude Code can produce competent Godot `.tscn` files and scripts, but scene setup benefits from human review in the editor.
- **Level authoring** is where the human designer stays in the loop. Claude Code can generate JSON scaffolding and validate against the asset manifest, but the level design itself is a creative act.
- **Playtesting** is entirely human.

---

## 16. Post-launch considerations

Out of scope for the jam, but worth documenting in case the game earns a future.

- **Level editor.** A built-in editor that uses the same JSON format. Export and share via URL or file.
- **Community levels.** A gallery of player-authored levels.
- **Daily puzzle.** One curated puzzle per day, same for every player.
- **Achievements.** Solve every level without resetting. Solve every level in minimum moves.
- **New primitive: splitter.** A tile where a train exits as two trains.
- **Themes.** Alternate visual skins.
- **Soundtrack.** A full ambient album rather than a single loop.
- **Key rebinding.** Player-configurable input.
- **Localization.** String table extraction for translation.

None of these are necessary. The jam build should be a complete, self-contained product.

---

## 17. Appendix: Design decisions and rejected alternatives

For the record, to prevent re-litigating settled questions:

**Turntables:** Rejected. Mechanically identical to switches under plan-then-execute. Visual variety not worth vocabulary bloat.

**Live path preview:** Rejected. Collapses the puzzle into trial-and-error. The challenge is mental tracing; preview removes the challenge.

**Real-time play:** Rejected. Turns a thinking game into a reflex game. Incompatible with plan-then-execute.

**Story or narrative layer:** Rejected. The puzzle is the product. Narrative is unearned.

**Endless or score-attack mode:** Rejected. Incompatible with the pacing of plan-then-execute puzzles.

**Procedural level generation:** Rejected for MVP. Hand-authored levels are higher quality in the time available.

**Variable train speeds:** Rejected. Turns spatial reasoning into arithmetic. Uniform speed preserves the elegant geometry-is-timing property.

**Fuel or resource budgets:** Rejected. Adds bookkeeping that doesn't improve the core puzzle.

**Train cargo or coupled trains:** Rejected. Interesting mechanics, but they belong in an expansion.

**Aggressive progression gating:** Rejected. Locking out most of the content behind a linear wall creates frustration. The chosen "complete one to unlock the next movement" model is deliberately generous.

**Star ratings / leaderboards:** Rejected for MVP. Tick-count tracking exists silently (best_ticks field) for a future "par" feature but is not surfaced in UI.

**Hover-ghost path preview (any form, including limited 3-tile-ahead):** Rejected. Even a tightly bounded path preview on hover shifts the cognitive load from "trace the path in your head" to "read the path the UI is showing me," which is the exact shift that makes the game lose its identity. The no-preview rule is load-bearing. If playtesting reveals a level is too hard to trace, the fix is level redesign (per Section 8.2's fifteen-tile rule) or a slower replay option for diagnosis, not a UI crutch. Opus Magnum, Baba Is You, and Shogun Showdown all withhold preview information despite equal or greater mechanical complexity, and they work because they respect their players' patience.

---

## 18. Design summary

Switchyard is a puzzle game about tracing lines in your head. Seven primitives, twenty-five hand-authored levels, one big GO button. No story, no clocks, no nonsense. The fun is the thinking, the reward is the watching, and the whole thing fits in an afternoon.

The architecture is clean: pure simulation, signal-driven view, autoload singletons for cross-cutting concerns, voxel assets from a pre-existing library, orthographic 3D camera for a tabletop feel. The player flow is complete: boot, title, select, play, pause, complete, fail, options, credits, quit. Nothing important is missing, and nothing unimportant has been added.

Ship it.