# Switchyard Implementation Log

**Phase Status**

| Phase | Status | Started | Completed | Notes |
|---|---|---|---|---|
| 0 | Complete | 2026-04-24 | 2026-04-24 | Asset discovery and manifest; Go recommendation |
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

- Session started: 2026-04-24
- Currently working on: Phase 0 complete, awaiting user Go/No-Go green light before starting Phase 1
- Last successful step: Wrote docs/asset_manifest.md with full inventory and Go recommendation
- Next planned step: On green light, start Phase 1 (project scaffolding, folder structure, autoloads, DesignTokens, Directions helper)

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
