extends Node

const FADE_DURATION := 0.3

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
	var t := create_tween()
	t.tween_property(_fade_rect, "modulate:a", 1.0, FADE_DURATION)
	await t.finished

func _fade_in() -> void:
	var t := create_tween()
	t.tween_property(_fade_rect, "modulate:a", 0.0, FADE_DURATION)
	await t.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
