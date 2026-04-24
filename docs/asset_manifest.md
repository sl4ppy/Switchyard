# Asset Manifest

Phase 0 deliverable. Inventories the voxel glTF assets in `Assets/vehicles/`
and `Assets/terrain/`, classifies materials, records measured AABBs, and
maps each game primitive to an asset strategy.

## Source scale discovery

The GDD (Section 3.1) specifies a 1 meter cubed tile footprint and maps
grid `(x, y)` to world `Vector3(x, 0, y)`. The asset library does not
conform: full tile track pieces are authored with a 3.2m per tile unit
(every `track-*` asset that spans a complete tile measures 3.2m on at
least one axis; see the evidence table in the Dimensions section below).

**Resolution.** Redefine the world tile step to 3.2m instead of 1m. Grid
`(x, y)` maps to world `Vector3((x + 0.5) * 3.2, 0, (y + 0.5) * 3.2)`.
This keeps the assets at their authored scale and avoids per-scene
uniform scaling. The Phase 2 debug marker boxes will be 3.2m cubed to
match. The GDD reference to "1 meter cubed footprint" should be read
as "one tile cubed footprint" for engineering purposes; the abstract
grid semantics are unchanged.

This is logged as a Phase 0 design decision in the implementation log.

## Material approach legend

Every asset in the relevant folders uses the same approach.

- **palette texture**: material `palette` (or `palette.001`) has a
  `baseColorTexture` sampling a per-folder `texture.png` palette image.
  This applies to every file surveyed below.

Color-swap implication: a simple `albedo_color` override is not reliable
for palette-texture materials because the albedo multiplies with the
texture sample. The safe strategies per GDD Section 12.6 are Option B
(material override that fully replaces the material resource) or
Option C (pre-load color variants and toggle visibility). The strategy
chosen below is Option C, because every target train color exists as a
real mesh file and Option C is deterministic with no shader work.

## Vehicles

### Trains (`Assets/vehicles/Trains/`)

18 files: 3 body variants (v1, v2, v3) in 6 colors (blue, green, grey,
orange, red, yellow). All share the following structure:

| Property | Value |
|---|---|
| Nodes | `model`, `wheels` (separate wheel group: spinnable on motion) |
| Materials | `palette`, `palette.001` (both palette texture) |
| Vertex count | roughly 600 to 1000 across the two meshes |
| AABB (v1-blue reference) | min `(-1.30, 0.00, -0.30)`, max `(1.40, 0.80, 0.30)` |
| Size | approximately 2.7m x 0.8m x 0.6m |
| Pivot | X-centered near origin (slight asymmetry, handled by MeshOffset); Y bottom at 0; Z centered |
| Material approach | palette texture |

Notes:
- Blender-exported glTFs; consistent authoring across variants.
- The `wheels` node is a separate mesh and can be rotated on the X axis
  each frame during motion (see GDD Section 12.5).
- Trains are about 2.7m long, so they fit comfortably inside a 3.2m tile
  with room at both ends.

### Train trailers (`Assets/vehicles/TrainTrailers/`)

54 files: 9 trailer variants (v1 through v9) in 6 colors. Same structure
as trains (`model` + `wheels`, palette texture). Sizes range from
2.6m x 0.3m x 0.6m (flat trailers) to 3.0m x 0.8m x 0.6m (boxcars).

Not required for MVP primitives; logged here as an available resource
for later polish (decorative cargo cars, parked-train stacking variety).

## Terrain

### Tracks (`Assets/terrain/Tracks/`)

20 files. All use the palette texture approach. Key assets:

| File | Size (x, y, z) | Logical role | Notes |
|---|---|---|---|
| `track-straight.gltf` | 3.2, 0.1, 0.8 | `track_straight` | Rails occupy Z-strip -1.0 to -0.2; asymmetric on Z |
| `track-straight-double.gltf` | 3.2, 0.1, 2.0 | (unused) | Two-lane variant, reserve for later |
| `track-curve.gltf` | 2.6, 0.1, 2.6 | `track_curve` | Quarter circle in footprint (-1.0, -1.0) to (1.6, 1.6); off-center |
| `track-curve-large.gltf` | 5.8, 0.1, 5.8 | (unused) | Spans multiple tiles |
| `track-curve-large-inner.gltf` | 4.6, 0.1, 4.6 | (unused) | Double-track curve inner rail |
| `track-curve-large-outer.gltf` | 5.8, 0.1, 5.8 | (unused) | Double-track curve outer rail |
| `track-lane-switch-1.gltf` | 3.2, 0.1, 2.0 | (alt for `switch`) | Single tile footprint, Z spans 2m (two parallel lanes) |
| `track-lane-switch-2.gltf` | 3.2, 0.1, 2.0 | (alt for `switch`, mirror) | Mirror variant |
| `track-switch-1.gltf` | 3.2, 0.1, 2.0 | `switch` LEFT candidate | Identical footprint to switch-2 through switch-6 |
| `track-switch-2.gltf` | 3.2, 0.1, 2.0 | `switch` RIGHT candidate | Presumed L/R mirror of switch-1; visually verify in Phase 4 |
| `track-switch-3.gltf` | 3.2, 0.1, 2.0 | alt switch pair | Different junction angle |
| `track-switch-4.gltf` | 3.2, 0.1, 2.0 | alt switch pair (mirror) | |
| `track-switch-5.gltf` | 3.2, 0.1, 2.6 | alt switch pair (wider) | |
| `track-switch-6.gltf` | 3.2, 0.1, 2.6 | alt switch pair (wider mirror) | |
| `track-switch-large-1.gltf` | 6.4, 0.1, 2.8 | (unused) | Two-tile-wide switch |
| `track-switch-large-2.gltf` | 6.4, 0.1, 2.8 | (unused) | Two-tile-wide switch |
| `track-road-intersection-1.gltf` | 3.2, 0.1, 3.2 | (reserve) | Road-and-rail intersection |
| `track-road-intersection-2.gltf` | 3.2, 0.1, 3.2 | (reserve) | |
| `track-road-intersection-double-1.gltf` | 3.2, 0.1, 3.2 | (reserve) | |
| `track-road-intersection-double-2.gltf` | 3.2, 0.1, 3.2 | (reserve) | |

Selected switch pair for the `switch` primitive: `track-switch-1` (LEFT
state) and `track-switch-2` (RIGHT state). Visual swap between the two
scene nodes on toggle; animate a 100ms scale pulse to sell the change
per GDD Section 9.13. Confirm visually in Phase 4.

### TrackEquip (`Assets/terrain/TrackEquip/`)

| File | Size (x, y, z) | Logical role | Notes |
|---|---|---|---|
| `track-equip-barrier-bar.gltf` | 0.1, 1.5, 0.1 | (signal composite) | Vertical post for signal mast |
| `track-equip-barrier-bracket.gltf` | 0.3, 0.4, 0.2 | (signal composite) | Fixture bracket |
| `track-equip-dead-end.gltf` | 0.4, 0.3, 0.8 | destination buffer | Voxel buffer stop, usable as destination visual anchor |

## Dimensions evidence for the 3.2m tile unit

Measured sizes (x axis) for every full-tile terrain asset:

- track-straight: 3.2
- track-straight-double: 3.2
- track-lane-switch-1/2: 3.2
- track-switch-1 through 6: 3.2 (width in X axis)
- track-road-intersection-1/2: 3.2 (on both axes)
- track-road-intersection-double-1/2: 3.2 (on both axes)

The curve is 2.6m, which indicates the curve's authored extent starts
at -1.0 and ends at +1.6 (asymmetric relative to the tile center). Its
MeshOffset will need a corrective translation of roughly +0.3m on X
and -0.3m on Z to align its center with the 3.2m tile center. The exact
offset is computed by the Phase 2 pivot normalization procedure.

## Primitive coverage

| Primitive | Asset strategy |
|---|---|
| track_straight | `track-straight.gltf` directly; MeshOffset centers rails on tile Z axis |
| track_curve | `track-curve.gltf` directly; MeshOffset corrects asymmetric footprint |
| switch | `track-switch-1` (LEFT) and `track-switch-2` (RIGHT), pre-loaded as two child MeshInstance3Ds with visibility toggled on state change |
| color_switch | Same as `switch` plus a procedural color chip: 0.4m cube at tile center, `albedo_color` = designated train color, no texture, emissive enabled for palette-match visibility |
| one_way | `track-straight` plus a procedural arrow decal (Label3D with a Unicode arrow, or a small triangular MeshInstance3D with BoxMesh flattened) placed above the rail, rotated to match orientation |
| paint | `track-straight` plus a procedural paint splash: a flat colored disk MeshInstance3D (`CylinderMesh` with low height) whose `albedo_color` matches the designated output color |
| trigger | `track-straight` plus a procedural trigger plate: a short cylinder mesh tinted gold (`DesignTokens.ACTION_GOLD`), with a Label3D child carrying the trigger symbol (for example `T1`) |
| signal | `track-straight` plus a composited signal: `track-equip-barrier-bracket.gltf` as the mast fixture, `track-equip-barrier-bar.gltf` as the post, and a small procedural colored sphere (red for closed, green for open, using `FEEDBACK_DANGER` and `ACTION_PRIMARY`) as the indicator |
| start | `track-straight` plus a directional platform: a 3.0m x 0.1m x 1.0m box MeshInstance3D in `SURFACE_INVERSE` with the start arrow drawn as a Label3D |
| destination | `track-straight` plus a colored platform: a 3.0m x 0.2m x 3.0m box MeshInstance3D whose top face uses the destination's train color directly. Optionally include `track-equip-dead-end.gltf` at the far edge as a buffer stop |
| train | `train-v1-<color>.gltf` (model + wheels). Option C color swapping: on construction, instantiate all five color variants (blue, green, yellow=gold, orange, red=rust) as children, mark four hidden; on paint effect toggle visibility |
| train (parked decoration) | Same mesh as active train, `modulate` alpha 0.6; no Area3D |

Every primitive is covered by either a native mesh or a composite of
native mesh plus procedural geometry. No primitive is blocked.

## Train color palette reconciliation

| GDD target (Section 9.14.5) | Hex | Nearest mesh color | Strategy |
|---|---|---|---|
| Blue | `#2F87C6` | `train-v?-blue` | Use mesh as-is; baked palette reads close enough |
| Green | `#00962F` | `train-v?-green` | Use mesh as-is |
| Gold | `#C29327` | `train-v?-yellow` | Mesh is a brighter yellow; acceptable for MVP. Post-jam tuning can adjust the texture.png palette if needed |
| Orange | `#A96E34` | `train-v?-orange` | Use mesh as-is |
| Rust | `#A15A3A` | `train-v?-red` | Mesh is a muted red-brown that reads close to the target rust. Use as-is |

All five colors are covered by existing meshes. No runtime albedo
override required. Color swap at paint tiles uses Option C (pre-loaded
variants with visibility toggling).

Note: `grey` trains are available but not used in the canonical palette.
Reserve for a future "uncolored" state if one is ever needed.

## Fallbacks and open questions

- **Switch visual state mapping** (LEFT = `track-switch-1`, RIGHT =
  `track-switch-2`). The pairing is a plausibility inference from naming
  and identical AABBs; visually confirm in Phase 4 by rendering both
  side by side. If they are not mirror images, switch to `switch-3`/`4`
  or `switch-5`/`6` pairs and retry. If none of the pairs are mirror
  images, fall back to `track-lane-switch-1`/`2`.
- **Curve orientation.** `track-curve.gltf` footprint extends from
  (-1.0, -1.0) to (+1.6, +1.6), which arcs from the south tile edge to
  the east tile edge in native orientation. The `LOCAL_CONNECTIONS`
  lookup table in the Phase 2 TrackCurveTile script will document this
  as orientation 0 = SOUTH-EAST pair. Other orientations derived by
  rotation.

## Go / No-Go recommendation

**GO.**

Coverage assessment:

- All 7 GDD primitives are implementable with the available library.
- All 5 target train colors are backed by existing meshes, enabling the
  simplest color-swap strategy (Option C).
- Track straight, track curve, and real switch geometry are all native,
  satisfying the hard floor in Section 0.2 of the implementation prompt.
- The one required deviation from the GDD (world tile step of 3.2m
  rather than 1m) is a single-constant change that the engineering
  team can apply at the grid-to-world math layer.

No assets are missing that would force cutting primitives. The build
can proceed to Phase 1.
