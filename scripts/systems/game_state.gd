extends Node

signal phase_changed(new_phase: String)

const PHASE_PLANNING := "planning"
const PHASE_RUNNING := "running"
const PHASE_SUCCESS := "success"
const PHASE_FAILURE := "failure"

var phase: String = PHASE_PLANNING

# TODO: current_level_id, progress dictionary, unlocked_movements list
# (Phase 9 adds persistence-backed fields here.)

func set_phase(new_phase: String) -> void:
	if new_phase == phase:
		return
	phase = new_phase
	phase_changed.emit(new_phase)
