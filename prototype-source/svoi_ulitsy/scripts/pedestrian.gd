extends Node3D

@export var patrol_axis := Vector3.RIGHT
@export var patrol_distance := 5.0
@export var patrol_speed := 0.8

var origin: Vector3
var direction := 1.0

func _ready() -> void:
	origin = position

func _process(delta: float) -> void:
	position += patrol_axis.normalized() * patrol_speed * direction * delta
	var offset := position - origin
	if offset.length() >= patrol_distance:
		direction *= -1.0
		look_at(global_position + patrol_axis * direction, Vector3.UP)
