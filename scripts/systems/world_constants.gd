class_name WorldConstants

# World-space mapping constants. The voxel asset library is authored
# at a 3.2m-per-tile scale rather than the GDD's nominal 1m. Rather
# than uniformly scaling every tile scene, the project adopts the
# asset scale as its world step. Grid `(x, y)` coordinates remain
# abstract integers; the mapping here is the single source of truth
# for their world-space interpretation.
#
# This is a Phase 0 decision logged in docs/implementation_log.md.

const TILE_SIZE := 3.2

static func grid_to_world(gx: int, gy: int) -> Vector3:
	return Vector3((gx + 0.5) * TILE_SIZE, 0.0, (gy + 0.5) * TILE_SIZE)

static func grid_to_world_v2(grid_pos: Vector2i) -> Vector3:
	return grid_to_world(grid_pos.x, grid_pos.y)

# Edge midpoint between two orthogonally adjacent grid cells, used by
# the two-stage curve tween in TrainView (GDD Section 12.5).
static func edge_point(from_grid: Vector2i, to_grid: Vector2i) -> Vector3:
	var a := grid_to_world_v2(from_grid)
	var b := grid_to_world_v2(to_grid)
	return (a + b) * 0.5
