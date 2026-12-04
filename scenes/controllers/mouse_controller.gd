class_name MouseController
extends Controller

var _mouse_motion: Vector2 = Vector2.ZERO
var _target_position: Vector3 = Vector3.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_motion += event.screen_relative


func get_target_position(is_serving: bool, _ball: Ball) -> Vector3:
	_target_position.x += _mouse_motion.x * Settings.mouse_sensitivity
	_target_position.z += _mouse_motion.y * Settings.mouse_sensitivity
	_mouse_motion = Vector2.ZERO

	if is_serving:
		_target_position.z = paddle.depth_max * paddle.table_side

	_target_position = paddle.clamp_to_zone(_target_position)
	return _target_position


func is_serve_requested(_delta: float) -> bool:
	return Input.is_action_just_pressed("smash")


func choose_shot() -> Globals.Shot:
	if Input.is_action_pressed("smash"):
		return Globals.Shot.SMASH
	if Input.is_action_pressed("drop"):
		return Globals.Shot.DROP
	return Globals.Shot.NORMAL


func apply_difficulty(difficulty: Globals.Difficulty) -> void:
	match difficulty:
		Globals.Difficulty.EASY:
			paddle.hitbox_width = 0.6
		Globals.Difficulty.NORMAL:
			paddle.hitbox_width = 0.4
		Globals.Difficulty.DIFFICULT:
			paddle.hitbox_width = 0.2
