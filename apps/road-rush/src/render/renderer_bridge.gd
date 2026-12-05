class_name RRRendererBridge
extends Node3D

var reduced_shake: bool = false
var reduced_flash: bool = false
var graphics_quality: String = "high"
var colorblind_palette: String = "default"
var _bridge_3d: RRRendererBridge3D


func _init() -> void:
	_bridge_3d = RRRendererBridge3D.new()
	_bridge_3d.name = "RendererBridge3D"
	add_child(_bridge_3d)


func get_renderer_3d() -> RRRendererBridge3D:
	return _bridge_3d


func trigger_event(event_name: String) -> void:
	_bridge_3d.trigger_event(event_name)


func reset_fx() -> void:
	_bridge_3d.reset_fx()


func render_snapshot(snapshot: Dictionary) -> void:
	_bridge_3d.reduced_shake = reduced_shake
	_bridge_3d.reduced_flash = reduced_flash
	_bridge_3d.graphics_quality = graphics_quality
	_bridge_3d.colorblind_palette = colorblind_palette
	_bridge_3d.render_snapshot(snapshot)
