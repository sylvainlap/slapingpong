class_name AIController
extends Controller

@export var serve_delay: float = 0.8
@export var max_positioning_error: float = 0.15

var _serve_timer: float = 0.0
var _target_position: Vector3 = Vector3.ZERO
var _was_ball_incoming: bool = false
var _error: float = 0.0


func _ready() -> void:
	_serve_timer = serve_delay


func get_target_position(_is_serving: bool, ball: Ball) -> Vector3:
	_target_position = Vector3(0.0, 0.0, paddle.depth_max * paddle.table_side)

	var is_ball_incoming: bool = signf(ball.velocity.z) == paddle.table_side

	if is_ball_incoming and not _was_ball_incoming:
		_error = randf_range(-max_positioning_error, max_positioning_error)

	_was_ball_incoming = is_ball_incoming

	if is_ball_incoming:
		_target_position = _predict_interception(ball)
		_target_position.x += _error

	_target_position = paddle.clamp_to_zone(_target_position)
	return _target_position


func is_serve_requested(delta: float) -> bool:
	_serve_timer -= delta

	if _serve_timer <= 0.0:
		_serve_timer = serve_delay
		return true

	return false


func choose_shot() -> Globals.Shot:
	var dice: float = randf()
	if dice < 0.10:
		return Globals.Shot.SMASH
	if dice > 0.90:
		return Globals.Shot.DROP
	return Globals.Shot.NORMAL


func apply_difficulty(difficulty: Globals.Difficulty) -> void:
	# TODO: update FAULT_PROBABILITIES for IA ?
	match difficulty:
		Globals.Difficulty.EASY:
			paddle.speed = 2.0
			max_positioning_error = 0.3
		Globals.Difficulty.NORMAL:
			paddle.speed = 3.0
			max_positioning_error = 0.15
		Globals.Difficulty.DIFFICULT:
			paddle.speed = 6.0
			max_positioning_error = 0.05


func _predict_interception(ball: Ball) -> Vector3:
	var side: float = paddle.table_side
	var predicted_position: Vector3 = ball.position
	var predicted_velocity: Vector3 = ball.velocity
	var has_bounced: bool = ball.last_bounce_side == paddle.table_side
	var step: float = 1.0 / Engine.physics_ticks_per_second
	var interception: Vector3 = Vector3(ball.position.x, 0.0, paddle.depth_max * side)

	for _i in 180:
		predicted_velocity.y += ball.gravity * step
		predicted_position += predicted_velocity * step

		if ball.is_landing_on_table(predicted_position, predicted_velocity):
			predicted_position.y = Ball.RADIUS
			predicted_velocity.y *= -ball.bounce_restitution
			predicted_velocity.x *= ball.bounce_damping
			predicted_velocity.z *= ball.bounce_damping
			if predicted_position.z * side > 0.0:
				if has_bounced:
					break
				has_bounced = true

		var depth: float = predicted_position.z * side
		if depth > paddle.depth_max or predicted_position.y < 0.0:
			break

		if has_bounced and depth >= paddle.depth_min and predicted_position.y <= 0.5:
			interception = predicted_position
			if depth >= 1.3:
				break

	return interception
