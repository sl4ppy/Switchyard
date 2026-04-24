# Switchyard Implementation Log

**Phase Status**

| Phase | Status | Started | Completed | Notes |
|---|---|---|---|---|
| 0 | Complete | 2026-04-24 | 2026-04-24 | Asset discovery and manifest; Go recommendation |
| 1 | Complete | 2026-04-24 | 2026-04-24 | Scaffold project, autoloads, DesignTokens, Directions, WorldConstants |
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

- Session started: 2026-04-24
- Currently working on: Phase 1 complete; ready for Phase 2
- Last successful step: Wrote project.godot, three autoloads, DesignTokens, Directions, WorldConstants, and main.tscn stub. Source looks clean; awaiting editor verification from user to confirm zero errors on open before Phase 2.
- Next planned step: Phase 2 (tile base class, track_straight and track_curve scenes, pivot verification test scene with 3.2m debug markers)

**Open Blockers**

(None yet.)

**Decision Log**

- 2026-04-24 Pre-Phase 0: Chose to keep the GDD at its existing location (`switchyard_gdd.md` at project root) rather than move it under `docs/`. The prompt references `docs/switchyard_gdd.md`, but the file predates the prompt. Moving it would cause a confusing rename. Log references it at its actual path.
- 2026-04-24 Pre-Phase 0: Chose to keep the existing capitalized `Assets/` folder as `Assets/` for now. Windows filesystems are case-insensitive, and renaming before any scene references exist avoids an unnecessary early churn. Will revisit at Phase 1 if it becomes a cross-platform export concern. Godot `res://` paths will use `res://Assets/...` as written on disk.
- 2026-04-24 Pre-Phase 0: Initialized git on the project root. The prompt's commit discipline requires a repository and this matches the standard workflow assumed by Section 0.4. Used `main` as the initial branch.
- 2026-04-24 Phase 0: World tile step set to 3.2m rather than 1m, deviating from GDD Section 3.1. Why: every full-tile terrain asset (`track-straight`, intersections, all `track-switch-*`) is authored at 3.2m per tile unit. Applying a uniform 1/3.2 mesh scale across every tile scene would multiply the number of places to get the normalization wrong, while changing a single world-mapping constant in the level loader and camera framing code is a one-line change that preserves the authored voxel silhouettes. Grid `(x, y)` now maps to world `Vector3((x + 0.5) * 3.2, 0, (y + 0.5) * 3.2)`. The 1m cubed debug markers in the Phase 2 pivot verification scene will likewise be 3.2m cubed. The GDD's abstract grid semantics (integer coordinates, one tile per cell) are unchanged.
- 2026-04-24 Phase 0: Chose Option C (pre-load visibility toggling) for train color swaps, rejecting Options A (mesh swap) and B (material override). Why: every target train color (Blue, Green, Gold via yellow mesh, Orange, Rust via red mesh) has a pre-colored glTF in `Assets/vehicles/Trains/`, and all use the `palette texture` material approach which does not respond cleanly to runtime albedo override. Loading all five variants per train at level load and toggling visibility is deterministic, shader-free, and has negligible memory cost at the scope of 6 active trains max.
- 2026-04-24 Phase 0: Paired `track-switch-1` (LEFT) with `track-switch-2` (RIGHT) as the default switch visual state pair, based on identical AABBs and sequential naming. The pairing is unverified; Phase 4 must render both side by side and fall back to `switch-3/4`, `switch-5/6`, or `lane-switch-1/2` if switch-1/2 are not mirror images.

**Phase Detail**

### Phase 0 complete (2026-04-24)

**Deliverables**

- `.gitignore` with Godot-appropriate exclusions.
- `docs/implementation_log.md` initialized.
- `docs/asset_manifest.md` full inventory with Go/No-Go = **GO**.
- Git initialized with first commit staging design docs and asset library.

**Findings**

- Asset library is richer than expected: 18 train meshes (3 body variants x 6 colors), 54 trailer variants, 20 track pieces (straight, curve, multiple switch variants, intersections, large curves), 3 track-equip fixtures (dead-end, barrier bar, bracket).
- All 5 target train colors (Blue, Green, Gold, Orange, Rust) have native meshes; Gold mapped to yellow and Rust mapped to red with acceptable hex fidelity for MVP.
- Every asset uses the `palette texture` material approach (material named `palette` or `palette.001` with a `baseColorTexture` and no per-instance `baseColorFactor`).
- All `model` + `wheels` split is present on every train glTF, enabling continuous wheel rotation during motion without additional mesh surgery.
- The `track-curve` footprint is asymmetric (extends from -1.0 to +1.6 on X and Z). Phase 2 pivot normalization must apply a corrective translation of roughly +0.3m on X and -0.3m on Z for curves.
- Measured author tile unit is 3.2m, not 1m as the GDD assumes. Addressed via the world-mapping decision logged above.

**Primitive coverage**

All seven primitives (track, switch, color switch, one-way, paint, trigger, signal) plus start and destination platforms are covered by either native meshes or composites of native mesh plus procedural geometry. No primitive is blocked. Switch visual L/R pair still needs Phase 4 verification.

**Notes for later phases**

- Phase 1 must define the world tile constant (`TILE_SIZE = 3.2`) in a single place. Candidate home: `scripts/systems/design_tokens.gd` alongside visual constants, or a sibling `scripts/systems/world_constants.gd`. Propose the latter to keep DesignTokens exclusively color-oriented.
- Phase 2 pivot verification markers must be 3.2m cubed and placed at the world tile centers, not 1m markers.
- Phase 6 `TrainView.animate_to` edge-point math uses tile centers spaced 3.2m apart; update any literals in the GDD's example snippets.
- Phase 7 camera framing must account for a 14x10 grid being 44.8m x 32m in world space; orthographic camera size grows accordingly.

### Phase 1 complete (2026-04-24)

**Deliverables**

- `project.godot` with application name "Switchyard", main scene `res://scenes/main.tscn`, the three autoloads registered, full input action map (ui_up/down/left/right with arrow keys + WASD, game_go/reset_run/reset_level/pause/speed_toggle, debug_skip_level/debug_complete_level), display size 1600x900, Forward Plus renderer with 2x MSAA.
- `scripts/systems/game_state.gd`: minimal `Node` autoload with `phase` property, `phase_changed` signal, `set_phase` setter. Includes PHASE_* constants for type-safe use from other scripts.
- `scripts/systems/scene_manager.gd`: full implementation per GDD Section 12.8, including fade layer at layer 128, 0.3s fade duration.
- `scripts/systems/audio_manager.gd`: stub no-op Node; Phase 10 fills it in.
- `scripts/systems/design_tokens.gd`: all GDD Section 9.14.2 tokens plus train color constants and a `TRAIN_COLORS` lookup/helper for Simulation-layer color identifiers.
- `scripts/systems/world_constants.gd`: new file, owns `TILE_SIZE = 3.2` and `grid_to_world`/`edge_point` helpers. Kept separate from DesignTokens to preserve DesignTokens' identity as a pure color-token namespace.
- `scripts/simulation/directions.gd`: full `Directions` class with NORTH/EAST/SOUTH/WEST constants, OFFSETS lookup, `offset`/`opposite`/`rotate_cw`/`world_vector`/`to_y_rotation` helpers.
- `scenes/main.tscn`: single `Node` root; replaced when the game starts.
- `.gitkeep` files in every empty subfolder so git tracks the full project structure.

**Deviations**

- Added a `WorldConstants` script that is not present in the GDD's file tree. This owns the 3.2m tile constant and grid-to-world math decided in Phase 0. The alternative would have been to colocate these constants in DesignTokens or invent yet another namespace; a dedicated module keeps concerns separate and makes the single-point-of-truth explicit.
- Kept `Assets/` capitalized rather than renaming to `assets/`. The GDD's file tree uses lowercase. Windows is case-insensitive so it does not matter locally; on export to case-sensitive Linux it could, but the fix is a one-line rename and can be deferred until if/when it bites.

**Notes**

- Could not run Godot in this session to visually confirm the project opens with zero errors. Source was reviewed for syntactic cleanliness (tabs, typed signals, correct autoload path syntax with leading asterisk). User should open the project in Godot 4.3+ and confirm before Phase 2.
- The input map binds `game_go` to both G and Space. This shares Space with ui_accept by design: both actions fire on Space press; handlers check which is relevant by context (play screen uses `game_go`, menus use `ui_accept`). Godot input actions are allowed to overlap on the same key.
- `game_pause` binds to Escape and coexists with Godot's default `ui_cancel` (also Escape). Same rationale: context-dependent handling per GDD Section 12.9.
