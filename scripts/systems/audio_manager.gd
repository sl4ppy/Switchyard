extends Node

# Phase 10 fleshes this out with the eight-voice SFX pool, music player,
# and cache per GDD Section 14.3. For Phase 1 this is a safe no-op so
# other subsystems can reference `AudioManager.play_sfx(name)` without
# breaking before the audio layer is implemented.

func play_sfx(_name: String) -> void:
	pass

func play_music(_name: String, _fade_in: float = 1.0) -> void:
	pass

func stop_music(_fade_out: float = 1.0) -> void:
	pass
