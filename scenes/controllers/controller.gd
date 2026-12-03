class_name Controller
extends Node

@export var paddle: Paddle


func get_target_position(_is_serving: bool, _ball: Ball, _has_bounced: bool) -> Vector3:
	return paddle.position


func is_serve_requested(_delta: float) -> bool:
	return false


func choose_shot() -> Globals.Shot:
	return Globals.Shot.NORMAL
