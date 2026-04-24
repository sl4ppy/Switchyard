class_name Directions

# Cardinal directions as integer degrees measured clockwise from north.
# Every piece of directional math in the simulation and view layers must
# go through this file. Do NOT compute rotations with runtime trig;
# declare the lookup, reference it, trust it (GDD Section 12.0).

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

static func world_vector(direction: int) -> Vector3:
	match direction:
		NORTH: return Vector3(0, 0, -1)
		EAST:  return Vector3(1, 0, 0)
		SOUTH: return Vector3(0, 0, 1)
		WEST:  return Vector3(-1, 0, 0)
	return Vector3.ZERO

# Converts a direction to a Y-axis rotation in radians for a mesh whose
# forward axis is +X at rotation 0 (matches the track-straight asset's
# native orientation: length runs along X).
static func to_y_rotation(direction: int) -> float:
	match direction:
		NORTH: return PI * 0.5
		EAST:  return 0.0
		SOUTH: return -PI * 0.5
		WEST:  return PI
	return 0.0
