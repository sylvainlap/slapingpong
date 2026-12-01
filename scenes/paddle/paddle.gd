class_name Paddle
extends Node3D

const HIT_HALF_WIDTH: float = 0.30 / 2
const HIT_MIN_HEIGHT: float = -0.1
const HIT_MAX_HEIGHT: float = 0.5

@export var x_min: float = -1.0
@export var x_max: float = 1.0
@export var y: float = 0.2
@export var depth_min: float = 0.3
@export var depth_max: float = 1.7
@export var speed: float = 4.0
@export var responsiveness: float = 30.0
@export var table_side: Globals.TableSide = Globals.TableSide.NONE

var previous_position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO


func move(target_position: Vector3, delta: float) -> void:
	previous_position = position

	var weight: float = 1.0 - exp(-responsiveness * delta)
	var smoothed: Vector3 = position.lerp(clamp_to_zone(target_position), weight)
	var step: Vector3 = (smoothed - position).limit_length(speed * delta)

	position += step
	velocity = (position - previous_position) / delta

	# TODO: pas sûr que le manche aille dans la bonne direction
	rotation.z = lerpf(rotation.z, clampf(-velocity.x * 0.12, -0.45, 0.45), delta * 12.0)


func animate_paddle_swing(shot: Globals.Shot) -> void:
	var swing_degrees: float = 0.0

	if shot == Globals.Shot.NORMAL:
		swing_degrees = 40.0
		scale = Vector3.ONE * 1.5
	elif shot == Globals.Shot.SMASH:
		swing_degrees = 85.0
		scale = Vector3.ONE * 2.0
	elif shot == Globals.Shot.DROP:
		swing_degrees = 15.0
		scale = Vector3.ONE * 1.2

	rotation.x = deg_to_rad(swing_degrees)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector3.ONE, 0.2)
	tween.tween_property(self, "rotation:x", 0.0, 0.2)


func clamp_to_zone(target_position: Vector3) -> Vector3:
	var x: float = clampf(target_position.x, x_min, x_max)
	var depth: float = clampf(target_position.z * table_side, depth_min, depth_max)
	return Vector3(x, y, depth * table_side)


func is_in_reach(ball_position: Vector3) -> bool:
	return (
		absf(ball_position.x - position.x) <= HIT_HALF_WIDTH
		and ball_position.y >= HIT_MIN_HEIGHT
		and ball_position.y <= HIT_MAX_HEIGHT
	)
