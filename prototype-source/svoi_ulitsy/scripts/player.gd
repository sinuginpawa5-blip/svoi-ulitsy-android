extends CharacterBody3D

const WALK_SPEED := 5.0
const RUN_SPEED := 7.5
const JUMP_SPEED := 4.2

var first_person := false
var camera_pivot: Node3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.12
var look_sensitivity := 0.004
var controls_enabled := true
var visual_body: MeshInstance3D
var visual_head: MeshInstance3D

func _ready() -> void:
	_ensure_action("move_forward", KEY_W)
	_ensure_action("move_back", KEY_S)
	_ensure_action("move_left", KEY_A)
	_ensure_action("move_right", KEY_D)
	_ensure_action("run", KEY_SHIFT)
	_ensure_action("jump", KEY_SPACE)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)
	visual_body = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.36
	mesh.height = 1.8
	visual_body.mesh = mesh
	visual_body.position.y = 0.9
	visual_body.material_override = _material(Color("#405d79"))
	add_child(visual_body)
	visual_head = MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.23
	head_mesh.height = 0.46
	visual_head.mesh = head_mesh
	visual_head.position.y = 1.92
	visual_head.material_override = _material(Color("#d5a77f"))
	add_child(visual_head)
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.55
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera_pivot.add_child(camera)
	_update_camera()

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.88
	return m

func _ensure_action(action_name: String, key: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.keycode = key
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_view(event.relative)
	elif event is InputEventScreenDrag:
		# Правая половина экрана используется для обзора камеры.
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.38:
			_rotate_view(event.relative)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_C:
		toggle_camera()
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _rotate_view(delta: Vector2) -> void:
	yaw -= delta.x * look_sensitivity
	pitch = clampf(pitch - delta.y * look_sensitivity, -1.05, 0.75)
	camera_pivot.rotation = Vector3(pitch, yaw, 0.0)

func toggle_camera() -> void:
	first_person = not first_person
	_update_camera()

func _update_camera() -> void:
	if first_person:
		camera.position = Vector3(0, 0.02, 0.04)
		camera.fov = 78.0
		visual_body.visible = false
		visual_head.visible = false
	else:
		camera.position = Vector3(0, 2.0, 5.0)
		camera.fov = 70.0
		visual_body.visible = true
		visual_head.visible = true
	camera.current = true

func set_control_enabled(value: bool) -> void:
	controls_enabled = value
	set_physics_process(value)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_SPEED
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis := camera_pivot.global_transform.basis
	var forward := -basis.z
	var right := basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	var direction := (right * input.x + forward * -input.y).normalized()
	var speed := RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	if direction.length() > 0.01:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 9.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED * 5.0 * delta)
	move_and_slide()
