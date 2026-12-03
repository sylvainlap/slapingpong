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


func get_target_position(_is_serving: bool, ball: Ball, has_bounced: bool) -> Vector3:
	_target_position = Vector3(0.0, 0.0, paddle.depth_max * paddle.table_side)

	var is_ball_incoming: bool = signf(ball.velocity.z) == paddle.table_side

	if is_ball_incoming and not _was_ball_incoming:
		_error = randf_range(-max_positioning_error, max_positioning_error)

	_was_ball_incoming = is_ball_incoming

	if is_ball_incoming:
		_target_position = _predict_interception(ball, has_bounced)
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


func _predict_interception(ball: Ball, has_bounced: bool) -> Vector3:
	var predicted_position: Vector3 = ball.position
	var predicted_velocity: Vector3 = ball.velocity
	var step: float = 1.0 / 60.0
	var best_interception: Vector3 = Vector3(
		predicted_position.x, 0.0, paddle.depth_max * paddle.table_side
	)

	for i in 180:
		predicted_velocity.y += ball.gravity * step
		predicted_position += predicted_velocity * step
		var depth: float = predicted_position.z * paddle.table_side

		if ball.is_landing_on_table(predicted_position, predicted_velocity):
			predicted_position.y = ball.RADIUS
			predicted_velocity.y = -predicted_velocity.y * ball.bounce_restitution
			predicted_velocity.x *= ball.bounce_damping
			predicted_velocity.z *= ball.bounce_damping
			if predicted_position.z * paddle.table_side > 0.0:
				if has_bounced:
					break
				has_bounced = true

		var is_reachable: bool = (
			has_bounced
			and predicted_position.y >= 0.0
			and predicted_position.y <= 0.5
			and depth > 0.25
		)

		if is_reachable:
			best_interception = Vector3(predicted_position.x, 0.0, predicted_position.z)
			if depth >= 1.3:
				return best_interception

		if depth > 2.4 or predicted_position.y < -0.5:
			break

	return best_interception
