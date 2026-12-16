extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const VEHICLE_SCRIPT = preload("res://scripts/vehicle.gd")
const PEDESTRIAN_SCRIPT = preload("res://scripts/pedestrian.gd")
const SAVE_PATH := "user://savegame.json"
const VOICE_ANTON_01 = preload("res://assets/voice/anton_01.wav")
const VOICE_ANTON_02 = preload("res://assets/voice/anton_02.wav")
const VOICE_ANTON_03 = preload("res://assets/voice/anton_03.wav")

var player: CharacterBody3D
var car: CharacterBody3D
var in_car := false
var mission_step := 0
var status_label: Label
var speed_label: Label
var mission_label: Label
var dialog_panel: PanelContainer
var dialog_text: Label
var interact_button: Button
var camera_button: Button
var npc_target: Node3D
var package_object: MeshInstance3D
var voice_player: AudioStreamPlayer
var ui_layer: CanvasLayer
var save_accumulator := 0.0
var world_environment: WorldEnvironment
var sun_light: DirectionalLight3D
var world_clock := 9.0
var clock_label: Label
var money_label: Label
var npc_list: Array[Node3D] = []
var cash := 5000
var reputation := 0
const DAY_LENGTH_SECONDS := 1200.0

func _ready() -> void:
	_build_world()
	_build_player()
	_build_vehicles()
	_build_npcs()
	_build_ui()
	_build_package()
	_load_game()
	_update_mission_text()

func _build_world() -> void:
	world_environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.74, 0.79)
	env.ambient_light_energy = 0.85
	world_environment.environment = env
	add_child(world_environment)
	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-48, -25, 0)
	sun_light.light_energy = 1.1
	add_child(sun_light)

	_add_box("Земля", Vector3(0, -0.55, 0), Vector3(180, 1, 180), Color("#46564d"))
	# Центральный проспект и сетка улиц.
	_add_box("Невский проспект", Vector3(0, 0.02, 0), Vector3(14, 0.08, 150), Color("#252a2d"))
	_add_box("Поперечная улица", Vector3(0, 0.02, -28), Vector3(100, 0.08, 12), Color("#252a2d"))
	_add_box("Вторая улица", Vector3(0, 0.02, 38), Vector3(100, 0.08, 12), Color("#252a2d"))
	for x in [-9, 9]:
		_add_box("Тротуар", Vector3(x, 0.12, 0), Vector3(4, 0.24, 150), Color("#aaa18e"))
	for z in range(-68, 72, 10):
		_add_box("Разметка", Vector3(0, 0.08, z), Vector3(0.18, 0.025, 4), Color("#d8cda7"))
	for x in range(-42, 48, 10):
		_add_box("Разметка", Vector3(x, 0.08, -28), Vector3(4, 0.025, 0.18), Color("#d8cda7"))
		_add_box("Разметка", Vector3(x, 0.08, 38), Vector3(4, 0.025, 0.18), Color("#d8cda7"))

	# Канал, набережная и мост.
	_add_box("Канал", Vector3(38, -0.18, 0), Vector3(17, 0.12, 180), Color("#244b5a"))
	_add_box("Набережная", Vector3(27, 0.12, 0), Vector3(4, 0.28, 180), Color("#b4a58c"))
	_add_box("Парапет", Vector3(29, 0.65, 0), Vector3(0.3, 0.8, 180), Color("#d0c4aa"))
	_add_box("Мост через канал", Vector3(38, 0.25, -28), Vector3(20, 0.5, 13), Color("#77766d"))

	# Застройка кварталов с вариациями фасадов.
	for z in range(-72, 78, 20):
		_add_building(Vector3(-20, 8, z), Vector3(14, 16, 15), _building_color(z))
		_add_building(Vector3(19, 7, z), Vector3(13, 14, 15), _building_color(z + 1))
	for x in [-52, 52]:
		for z in [-55, -15, 25, 65]:
			_add_building(Vector3(x, 9, z), Vector3(19, 18, 21), Color("#9daeb0") if z % 2 == 0 else Color("#b7a18a"))
	_add_street_furniture()
	_add_landmarks()

func _add_landmarks() -> void:
	# Небольшая площадь с колоннадой и куполом — узнаваемый силуэт Петербурга.
	_add_box("Площадь у собора", Vector3(69, 0.12, -48), Vector3(30, 0.25, 27), Color("#aaa18f"))
	_add_box("Основание собора", Vector3(69, 2.2, -48), Vector3(17, 4.2, 13), Color("#d0c3a9"))
	var dome := MeshInstance3D.new()
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 5.2
	dome_mesh.height = 6.0
	dome.mesh = dome_mesh
	dome.position = Vector3(69, 6.6, -48)
	dome.material_override = _mat(Color("#647b80"))
	add_child(dome)
	for i in range(10):
		var angle := TAU * float(i) / 10.0
		var column := MeshInstance3D.new()
		var column_mesh := CylinderMesh.new()
		column_mesh.top_radius = 0.34
		column_mesh.bottom_radius = 0.42
		column_mesh.height = 5.2
		column.mesh = column_mesh
		column.position = Vector3(69 + cos(angle) * 10.0, 2.8, -48 + sin(angle) * 7.6)
		column.material_override = _mat(Color("#e1d6c1"))
		add_child(column)
	var sign := Label3D.new()
	sign.text = "ПЕТЕРБУРГ\nПЛОЩАДЬ У СОБОРА"
	sign.font_size =  forty
	sign.position = Vector3(69, 5.2, -31)
	sign.rotation_degrees = Vector3(0, 180, 0)
	sign.modulate = Color("#f4e8cc")
	add_child(sign)

func _building_color(seed: int) -> Color:
	var colors := [Color("#c9ad83"), Color("#a8b5b2"), Color("#c7c0a8"), Color("#9babb0"), Color("#b58e73")]
	return colors[posmod(seed, colors.size())]

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _mat(color)
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _add_building(pos: Vector3, size: Vector3, color: Color) -> void:
	_add_box("Петербургский дом", pos, size, color)
	# Фасадные окна со стороны улиц.
	for floor_y in range(2, int(size.y), 3):
		for side in [-1, 1]:
			var window := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.95, 1.15, 0.12)
			window.mesh = wm
			window.position = pos + Vector3(side * size.x * 0.27, -size.y / 2.0 + floor_y, -size.z / 2.0 - 0.08)
			window.material_override = _mat(Color("#344d5c"))
			add_child(window)

func _add_street_furniture() -> void:
	for z in range(-64, 70, 18):
		for x in [-11, 11]:
			_add_box("Фонарь", Vector3(x, 2.25, z), Vector3(0.12, 4.5, 0.12), Color("#333b3d"))
			_add_box("Плафон", Vector3(x, 4.5, z), Vector3(0.7, 0.12, 0.32), Color("#e8d9ad"))
	_add_box("Остановка — стенка", Vector3(-11, 1.3, 8), Vector3(3.2, 2.2, 0.12), Color("#526d79"))
	_add_box("Остановка — крыша", Vector3(-11, 2.55, 8), Vector3(3.5, 0.14, 1.5), Color("#394f5a"))
	_add_box("Скамейка", Vector3(-11, 0.65, 9), Vector3(2.2, 0.15, 0.45), Color("#765b42"))

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Игрок"
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 0.2, 13)
	add_child(player)

func _build_vehicles() -> void:
	car = CharacterBody3D.new()
	car.name = "Седан"
	car.set_script(VEHICLE_SCRIPT)
	car.position = Vector3(-3.0, 0.1, 11)
	car.rotation.y = PI
	add_child(car)
	# Второй припаркованный автомобиль — декоративный.
	_add_parked_car(Vector3(4.0, 0.1, -8), Color("#a84b3e"))
	_add_parked_car(Vector3(4.0, 0.1, -15), Color("#d0c5a2"))

func _add_parked_car(pos: Vector3, color: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	_add_visual_car(root, color)
	add_child(root)

func _add_visual_car(root: Node3D, color: Color) -> void:
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.65, 3.6)
	body.mesh = bm
	body.position.y = 0.7
	body.material_override = _mat(color)
	root.add_child(body)
	var cabin := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.4, 0.7, 1.7)
	cabin.mesh = cm
	cabin.position = Vector3(0, 1.25, -0.2)
	cabin.material_override = _mat(Color("#9bb9c2"))
	root.add_child(cabin)

func _build_npcs() -> void:
	var positions := [Vector3(-5, 0, -15), Vector3(5, 0, -8), Vector3(21, 0, -18), Vector3(-12, 0, -32), Vector3(12, 0, -42), Vector3(-7, 0, 28), Vector3(20, 0, 35), Vector3(-21, 0, 45)]
	var npc_names := ["Антон", "Дядя Миша", "Лена", "Серёга", "Тётя Зина", "Игорь", "Марина", "Паша"]
	for i in range(positions.size()):
		var npc := Node3D.new()
		npc.name = npc_names[i]
		npc.position = positions[i]
		npc_list.append(npc)
		if i > 0:
			npc.set_script(PEDESTRIAN_SCRIPT)
			npc.set("patrol_axis", Vector3.RIGHT if i % 2 == 0 else Vector3.FORWARD)
			npc.set("patrol_distance", 3.5 + float(i % 3))
			npc.set("patrol_speed", 0.55 + float(i % 3) * 0.12)
		if i == 0:
			npc.add_to_group("story_npc")
			npc_target = npc
		var torso := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.36
		capsule.height = 1.55
		torso.mesh = capsule
		torso.position.y = 0.8
		torso.material_override = _mat([Color("#a65f45"), Color("#435c83"), Color("#687b55"), Color("#80618b")][i % 4])
		npc.add_child(torso)
		var head := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.24
		sphere.height = 0.48
		head.mesh = sphere
		head.position.y = 1.72
		head.material_override = _mat(Color("#d5a77f"))
		npc.add_child(head)
		add_child(npc)

func _build_ui() -> void:
	if not InputMap.has_action("brake"):
		InputMap.add_action("brake")
	if not InputMap.has_action("run"):
		InputMap.add_action("run")
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(root)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 14)
	panel.custom_minimum_size = Vector2(390, 88)
	root.add_child(panel)
	var info := VBoxContainer.new()
	panel.add_child(info)
	var title := Label.new()
	title.text = "СВОИ УЛИЦЫ  •  САНКТ-ПЕТЕРБУРГ"
	title.add_theme_font_size_override("font_size", 19)
	info.add_child(title)
	money_label = Label.new()
	money_label.text = "НАЛИЧНЫЕ: 5 000 ₽    УВАЖЕНИЕ: 0"
	money_label.add_theme_font_size_override("font_size", 17)
	money_label.add_theme_color_override("font_color", Color("#f4d58d"))
	info.add_child(money_label)
	status_label = Label.new()
	status_label.text = "Петроградская сторона. Добро пожаловать!"
	info.add_child(status_label)
	speed_label = Label.new()
	speed_label.anchor_left = 1.0
	speed_label.anchor_right = 1.0
	speed_label.position = Vector2(-190, 18)
	speed_label.custom_minimum_size = Vector2(170, 48)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_font_size_override("font_size", 22)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(speed_label)
	mission_label = Label.new()
	mission_label.position = Vector2(18, 112)
	mission_label.add_theme_font_size_override("font_size", 17)
	mission_label.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(mission_label)

	clock_label = Label.new()
	clock_label.anchor_left = 1.0
	clock_label.anchor_right = 1.0
	clock_label.position = Vector2(-310, 72)
	clock_label.custom_minimum_size = Vector2(292, 38)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock_label.add_theme_font_size_override("font_size", 18)
	clock_label.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(clock_label)

	camera_button = _make_button(root, "КАМЕРА: 3 ЛИЦО", Vector2(18, 166), Vector2(190, 48))
	camera_button.pressed.connect(_toggle_camera)
	interact_button = _make_button(root, "ДЕЙСТВИЕ", Vector2(18, 222), Vector2(190, 52))
	interact_button.pressed.connect(_interact)
	_make_hold_button(root, "▲", Vector2(90, -178), "move_forward")
	_make_hold_button(root, "▼", Vector2(90, -78), "move_back")
	_make_hold_button(root, "◀", Vector2(38, -128), "move_left")
	_make_hold_button(root, "▶", Vector2(142, -128), "move_right")
	_make_hold_button(root, "БЕГ", Vector2(210, -128), "run")
	_make_hold_button(root, "ТОРМОЗ", Vector2(-190, -78), "brake", true)
	var help := Label.new()
	help.text = "Свайп справа — обзор камеры • WASD — движение • Shift — бег"
	help.position = Vector2(18, 286)
	help.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(help)

	voice_player = AudioStreamPlayer.new()
	voice_player.name = "РусскаяОзвучка"
	add_child(voice_player)

	dialog_panel = PanelContainer.new()
	dialog_panel.visible = false
	dialog_panel.anchor_left = 0.18
	dialog_panel.anchor_right = 0.82
	dialog_panel.anchor_top = 0.72
	dialog_panel.anchor_bottom = 0.96
	root.add_child(dialog_panel)
	var dialog_box := VBoxContainer.new()
	dialog_panel.add_child(dialog_box)
	dialog_text = Label.new()
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_box.add_child(dialog_text)
	var close_dialog := Button.new()
	close_dialog.text = "ПОНЯТНО"
	close_dialog.pressed.connect(_close_dialog)
	dialog_box.add_child(close_dialog)

func _make_button(parent: Control, text_value: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text_value
	b.position = pos
	b.custom_minimum_size = size
	parent.add_child(b)
	return b

func _make_hold_button(parent: Control, text_value: String, offset: Vector2, action: String, right_side: bool = false) -> void:
	var b := Button.new()
	b.text = text_value
	b.custom_minimum_size = Vector2(62, 62) if text_value.length() <= 2 else Vector2(104, 62)
	if right_side:
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.position = offset
	else:
		b.anchor_left = 0.0
		b.anchor_right = 0.0
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.position = Vector2(18, 0) + offset
	parent.add_child(b)
	b.button_down.connect(func(): Input.action_press(action))
	b.button_up.connect(func(): Input.action_release(action))
	b.tree_exiting.connect(func(): Input.action_release(action))

func _toggle_camera() -> void:
	if in_car:
		car.toggle_camera()
		camera_button.text = "КАМЕРА: 1 ЛИЦО" if car.first_person else "КАМЕРА: 3 ЛИЦО"
		return
	player.toggle_camera()
	camera_button.text = "КАМЕРА: 1 ЛИЦО" if player.first_person else "КАМЕРА: 3 ЛИЦО"

func _interact() -> void:
	if in_car:
		_exit_car()
		return
	if player.global_position.distance_to(car.global_position) < 4.5:
		_enter_car()
		return
	if mission_step == 1 and package_object and package_object.visible and player.global_position.distance_to(package_object.global_position) < 3.0:
		_collect_package()
		return
	var nearby_npc := _find_nearby_npc()
	if nearby_npc:
		if nearby_npc == npc_target:
			_advance_story()
		else:
			_talk_to_resident(nearby_npc)
		return
	status_label.text = "Подойди к синему седану, жителю района или отмеченному предмету."

func _enter_car() -> void:
	in_car = true
	player.visible = false
	player.set_control_enabled(false)
	player.collision_layer = 0
	player.collision_mask = 0
	car.camera.current = true
	interact_button.text = "ВЫЙТИ ИЗ МАШИНЫ"
	camera_button.text = "КАМЕРА: АВТО"
	status_label.text = "Ты за рулём. Осмотрись и прокатись по району."

func _exit_car() -> void:
	in_car = false
	player.global_position = car.global_position + car.global_transform.basis.x * 2.2 + Vector3.UP * 0.2
	player.rotation.y = car.rotation.y
	player.visible = true
	player.set_control_enabled(true)
	player.collision_layer = 1
	player.collision_mask = 1
	player.camera.current = true
	interact_button.text = "ДЕЙСТВИЕ"
	camera_button.text = "КАМЕРА: 1 ЛИЦО" if player.first_person else "КАМЕРА: 3 ЛИЦО"
	status_label.text = "Ты вышел из машины."

func _advance_story() -> void:
	match mission_step:
		0:
			_show_dialog("Антон: Привет! Ты, похоже, новенький. Я тут неподалёку живу. Слушай, выручишь? Забери пакет у киоска возле остановки.", VOICE_ANTON_01)
			mission_step = 1
			_update_mission_text()
		1:
			_show_dialog("Антон: Сначала забери пакет у остановки.", null)
		2:
			cash += 1500
			reputation += 5
			_show_dialog("Антон: Рад, что ты вернулся! Спасибо за помощь. Держи 1 500 рублей. В этом городе главное — держаться своих. Заходи вечером во двор, познакомлю с ребятами.", VOICE_ANTON_02)
			mission_step = 3
			_update_mission_text()
			_update_economy_ui()
		_:
			_show_dialog("Антон: Рад, что ты освоился. Впереди много дел — город большой.", VOICE_ANTON_03)
	_save_game()

func _build_package() -> void:
	package_object = MeshInstance3D.new()
	var parcel := BoxMesh.new()
	parcel.size = Vector3(0.65, 0.48, 0.55)
	package_object.mesh = parcel
	package_object.position = Vector3(-11.0, 0.48, 7.0)
	package_object.material_override = _mat(Color("#b88a52"))
	package_object.name = "ПакетДляАнтона"
	add_child(package_object)

func _collect_package() -> void:
	package_object.visible = false
	mission_step = 2
	_update_mission_text()
	_show_dialog("Ты забрал пакет. Теперь отнеси его Антону.", null)
	_save_game()

func _close_dialog() -> void:
	dialog_panel.visible = false
	voice_player.stop()

func _show_dialog(value: String, voice: AudioStream = null) -> void:
	dialog_text.text = value
	dialog_panel.visible = true
	voice_player.stop()
	if voice:
		voice_player.stream = voice
		voice_player.play()
	status_label.text = "Разговор с жителем района"

func _update_economy_ui() -> void:
	if money_label:
		money_label.text = "НАЛИЧНЫЕ: %d ₽    УВАЖЕНИЕ: %d" % [cash, reputation]

func _find_nearby_npc() -> Node3D:
	var closest: Node3D = null
	var closest_distance := 3.5
	for npc in npc_list:
		if not is_instance_valid(npc):
			continue
		var distance := player.global_position.distance_to(npc.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = npc
	return closest

func _talk_to_resident(npc: Node3D) -> void:
	var lines := [
		"Говорят, на набережной скоро откроют новую мастерскую.",
		"Вечером лучше пройтись по проспекту — огни красиво отражаются в канале.",
		"Работы в городе хватает. Главное — найти людей, которым можно доверять.",
		"Слышал, возле рынка ищут человека на подработку. Спроси у торговцев."
	]
	var line_index := posmod(absi(hash(str(npc.name) + str(int(world_clock)))), lines.size())
	_show_dialog("%s: %s" % [npc.name, lines[line_index]], null)

func _update_mission_text() -> void:
	match mission_step:
		0: mission_label.text = "ЗАДАНИЕ: Познакомься с Антоном у проспекта."
		1: mission_label.text = "ЗАДАНИЕ: Забери пакет у остановки."
		2: mission_label.text = "ЗАДАНИЕ: Отнеси пакет Антону."
		_: mission_label.text = "ЗАДАНИЕ ВЫПОЛНЕНО: Первое знакомство."

func _save_game() -> void:
	var saved_player_position := player.global_position
	if in_car:
		saved_player_position = car.global_position + car.global_transform.basis.x * 2.2 + Vector3.UP * 0.2
	var data := {
		"mission_step": mission_step,
		"player_position": [saved_player_position.x, saved_player_position.y, saved_player_position.z],
		"car_position": [car.global_position.x, car.global_position.y, car.global_position.z],
		"car_rotation_y": car.rotation.y,
		"world_clock": world_clock,
		"cash": cash,
		"reputation": reputation
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		mission_step = int(parsed.get("mission_step", 0))
		if mission_step >= 2 and package_object:
			package_object.visible = false
		var p = parsed.get("player_position", [])
		if p is Array and p.size() == 3:
			player.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		var cp = parsed.get("car_position", [])
		if cp is Array and cp.size() == 3:
			car.position = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
		car.rotation.y = float(parsed.get("car_rotation_y", car.rotation.y))
		world_clock = fposmod(float(parsed.get("world_clock", 9.0)), 24.0)
		cash = int(parsed.get("cash", 5000))
		reputation = int(parsed.get("reputation", 0))
		_update_economy_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _update_world_clock(delta: float) -> void:
	world_clock = fposmod(world_clock + delta * 24.0 / DAY_LENGTH_SECONDS, 24.0)
	var daylight := clampf(sin((world_clock - 6.0) / 12.0 * PI), 0.0, 1.0)
	sun_light.rotation_degrees.x = world_clock / 24.0 * 360.0 - 90.0
	sun_light.light_energy = lerpf(0.04, 1.15, daylight)
	sun_light.light_color = Color("#f0a66f").lerp(Color("#fff1d2"), daylight)
	world_environment.environment.ambient_light_color = Color("#28374f").lerp(Color("#b8c5cc"), daylight)
	world_environment.environment.ambient_light_energy = lerpf(0.22, 0.9, daylight)
	var hour := int(world_clock)
	var minute := int((world_clock - float(hour)) * 60.0)
	clock_label.text = "%02d:%02d  •  ПЕТРОГРАДСКАЯ СТОРОНА" % [hour, minute]

func _process(delta: float) -> void:
	_update_world_clock(delta)
	_update_economy_ui()
	save_accumulator += delta
	if save_accumulator >= 20.0:
		save_accumulator = 0.0
		_save_game()
	if in_car:
		interact_button.text = "ВЫЙТИ ИЗ МАШИНЫ"
		speed_label.text = "%03d КМ/Ч" % int(absf(car.speed) * 3.6)
	elif player and car and player.global_position.distance_to(car.global_position) < 4.5:
		interact_button.text = "СЕСТЬ В МАШИНУ"
		speed_label.text = "ПЕШКОМ"
	else:
		interact_button.text = "ДЕЙСТВИЕ"
		speed_label.text = "ПЕШКОМ"
