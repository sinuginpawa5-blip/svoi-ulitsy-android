extends CharacterBody3D

const FORWARD_SPEED := 18.0
const REVERSE_SPEED := 7.0
const ACCELERATION := 10.0
const BRAKING := 17.0
const STEERING := 1.45

var speed := 0.0
var camera: Camera3D
var camera_pivot: Node3D
var first_person := false

func _ready() -> void:
	_build_model()
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.5
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.8, 7.0)
	camera.fov = 72.0
	camera_pivot.add_child(camera)

func _build_model() -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.2, 4.0)
	collider.shape = shape
	collider.position.y = 0.72
	add_child(collider)
	_add_box(Vector3(0, 0.72, 0), Vector3(1.85, 0.62, 3.8), Color("#496f87"))
	_add_box(Vector3(0, 1.28, -0.28), Vector3(1.48, 0.72, 1.8), Color("#9bb9c2"))
	_add_box(Vector3(0, 0.48, -1.86), Vector3(1.7, 0.2, 0.12), Color("#e8d8a8"))
	_add_box(Vector3(0, 0.48, 1.86), Vector3(1.7, 0.2, 0.12), Color("#a43d35"))
	for x in [-0.98, 0.98]:
		for z in [-1.25, 1.25]:
			var wheel := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.34
			mesh.bottom_radius = 0.34
			mesh.height = 0.2
			wheel.mesh = mesh
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(x, 0.38, z)
			wheel.material_override = _material(Color("#222629"))
			add_child(wheel)

func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = _material(color)
	add_child(mesh_instance)

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m

func _physics_process(delta: float) -> void:
	var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var steer := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	if throttle > 0.01:
		speed = move_toward(speed, FORWARD_SPEED, ACCELERATION * delta)
	elif throttle < -0.01:
		speed = move_toward(speed, -REVERSE_SPEED, ACCELERATION * delta)
	else:
		speed = move_toward(speed, 0.0, BRAKING * delta)
	if Input.is_action_pressed("brake"):
		speed = move_toward(speed, 0.0, BRAKING * 1.6 * delta)
	if absf(speed) > 0.4:
		rotation.y -= steer * STEERING * delta * signf(speed) * clampf(absf(speed) / 5.0, 0.2, 1.0)
	var forward := -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = -0.5
	move_and_slide()
	speed = Vector2(velocity.x, velocity.z).length() * signf(speed)

func toggle_camera() -> void:
	first_person = not first_person
	if first_person:
		camera.position = Vector3(0, 0.9, -0.55)
		camera.fov = 78.0
	else:
		camera.position = Vector3(0, 2.8, 7.0)
		camera.fov = 72.0
	camera.current = true
