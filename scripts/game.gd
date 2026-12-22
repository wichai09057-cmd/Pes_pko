extends Node3D

const FIELD_X := 42.0
const FIELD_Z := 26.0
const PLAYER_SPEED := 7.0
const BALL_SPEED := 15.0

var player: CharacterBody3D
var ball: RigidBody3D
var score_home := 0
var score_away := 0
var match_time := 0.0
var hud: Label
var status_label: Label
var joystick_touch := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var shoot_requested := false
var pass_requested := false
var camera: Camera3D

func _ready() -> void:
	_build_world()
	_build_field()
	_build_goals()
	_build_teams()
	_build_ball()
	_build_camera()
	_build_ui()
	_update_hud()

func _build_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.88)
	env.ambient_light_energy = 0.8
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

func _mat(color: Color, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _build_field() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Pitch"
	add_child(ground)
	var mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(FIELD_X, 0.3, FIELD_Z)
	mesh.mesh = plane
	mesh.material_override = _mat(Color(0.08, 0.34, 0.16))
	mesh.position.y = -0.15
	ground.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(FIELD_X, 0.3, FIELD_Z)
	collision.shape = shape
	collision.position.y = -0.15
	ground.add_child(collision)
	# Field markings
	_add_line(Vector3(0, 0.012, 0), Vector3(0.12, 0.02, FIELD_Z - 0.5), Color.WHITE)
	_add_line(Vector3(-FIELD_X / 2 + 0.25, 0.012, 0), Vector3(0.12, 0.02, FIELD_Z - 0.5), Color.WHITE)
	_add_line(Vector3(FIELD_X / 2 - 0.25, 0.012, 0), Vector3(0.12, 0.02, FIELD_Z - 0.5), Color.WHITE)
	_add_line(Vector3(0, 0.012, -FIELD_Z / 2 + 0.25), Vector3(FIELD_X - 0.5, 0.02, 0.12), Color.WHITE)
	_add_line(Vector3(0, 0.012, FIELD_Z / 2 - 0.25), Vector3(FIELD_X - 0.5, 0.02, 0.12), Color.WHITE)
	_add_line(Vector3(0, 0.02, 0), Vector3(0.12, 0.02, FIELD_Z - 0.5), Color.WHITE)
	var circle := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.85
	torus.outer_radius = 5.0
	circle.mesh = torus
	circle.position.y = 0.04
	circle.material_override = _mat(Color.WHITE)
	add_child(circle)

func _add_line(pos: Vector3, size: Vector3, color: Color) -> void:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	n.mesh = b
	n.position = pos
	n.material_override = _mat(color)
	add_child(n)

func _build_goals() -> void:
	for side in [-1, 1]:
		var goal := Node3D.new()
		goal.position = Vector3(side * (FIELD_X / 2 + 0.2), 0, 0)
		add_child(goal)
		var white := _mat(Color(0.95, 0.95, 0.95))
		for p in [Vector3(0, 1.2, -3.7), Vector3(0, 1.2, 3.7), Vector3(0, 2.4, 0)]:
			var bar := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.18, 0.18, 0.18) if p.y > 2 else Vector3(0.18, 2.4, 0.18)
			if abs(p.z) < 0.1:
				box.size = Vector3(0.18, 0.18, 7.4)
			bar.mesh = box
			bar.position = p
			bar.material_override = white
			goal.add_child(bar)

func _make_player(team_color: Color, pos: Vector3, is_user := false) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.position = pos
	body.set_meta("is_user", is_user)
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.48
	capsule.height = 1.8
	var visual := MeshInstance3D.new()
	visual.mesh = capsule
	visual.material_override = _mat(team_color)
	visual.position.y = 0.9
	body.add_child(visual)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	head.mesh = sphere
	head.position.y = 1.95
	head.material_override = _mat(Color(0.82, 0.64, 0.48))
	body.add_child(head)
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new()
	cs.radius = 0.48
	cs.height = 1.8
	col.shape = cs
	col.position.y = 0.9
	body.add_child(col)
	return body

func _build_teams() -> void:
	player = _make_player(Color(0.05, 0.25, 0.95), Vector3(-12, 0, 0), true)
	player.name = "UserPlayer"
	add_child(player)
	for i in range(4):
		var z := -9.0 + float(i) * 6.0
		var teammate := _make_player(Color(0.05, 0.25, 0.95), Vector3(-7, 0, z))
		teammate.name = "BlueAI_%d" % i
		add_child(teammate)
	for i in range(5):
		var z := -10.0 + float(i) * 5.0
		var opponent := _make_player(Color(0.85, 0.06, 0.08), Vector3(8, 0, z))
		opponent.name = "RedAI_%d" % i
		add_child(opponent)

func _build_ball() -> void:
	ball = RigidBody3D.new()
	ball.name = "Football"
	ball.position = Vector3(-1, 0.65, 0)
	ball.mass = 0.45
	ball.linear_damp = 0.35
	ball.angular_damp = 0.25
	var visual := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.38
	sphere.height = 0.76
	visual.mesh = sphere
	visual.material_override = _mat(Color(0.95, 0.95, 0.9), 0.35)
	ball.add_child(visual)
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.38
	col.shape = shape
	ball.add_child(col)
	add_child(ball)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(-18, 25, 28)
	camera.rotation_degrees = Vector3(-38, -28, 0)
	camera.current = true
	add_child(camera)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := ColorRect.new()
	panel.color = Color(0.015, 0.03, 0.06, 0.78)
	panel.position = Vector2(12, 12)
	panel.size = Vector2(260, 58)
	layer.add_child(panel)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 24)
	hud.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud)
	status_label = Label.new()
	status_label.position = Vector2(18, 76)
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", Color.WHITE)
	status_label.text = "PK FOOTBALL 4K  |  Prototype"
	layer.add_child(status_label)
	_add_touch_button(layer, "PASS", Vector2(0.82, 0.78), false)
	_add_touch_button(layer, "SHOOT", Vector2(0.91, 0.66), true)

func _add_touch_button(layer: CanvasLayer, label_text: String, normalized: Vector2, shoot: bool) -> void:
	var button := Button.new()
	button.text = label_text
	button.position = Vector2(get_viewport().get_visible_rect().size.x * normalized.x - 48, get_viewport().get_visible_rect().size.y * normalized.y - 28)
	button.size = Vector2(92, 56)
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(func():
		if shoot:
			shoot_requested = true
		else:
			pass_requested = true
	)
	layer.add_child(button)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.45:
			joystick_touch = event.index
			joystick_origin = event.position
			joystick_vector = Vector2.ZERO
		elif not event.pressed and event.index == joystick_touch:
			joystick_touch = -1
			joystick_vector = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == joystick_touch:
		joystick_vector = (event.position - joystick_origin).limit_length(65.0) / 65.0

func _physics_process(delta: float) -> void:
	match_time += delta
	var input_dir := Vector2.ZERO
	if joystick_touch >= 0:
		input_dir = joystick_vector
	else:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direction := Vector3(input_dir.x, 0, input_dir.y)
	player.velocity.x = direction.x * PLAYER_SPEED
	player.velocity.z = direction.z * PLAYER_SPEED
	player.velocity.y -= 20.0 * delta
	player.move_and_slide()
	if direction.length() > 0.1:
		player.rotation.y = atan2(-direction.x, -direction.z)
	_update_ai(delta)
	if shoot_requested:
		_kick_ball(true)
		shoot_requested = false
	if pass_requested:
		_kick_ball(false)
		pass_requested = false
	_check_goal()
	camera.position = camera.position.lerp(player.position + Vector3(-8, 19, 24), delta * 1.5)
	camera.look_at(player.position + Vector3(0, 0, -2), Vector3.UP)
	_update_hud()

func _update_ai(delta: float) -> void:
	for n in get_children():
		if n is CharacterBody3D and n != player:
			var target := ball.position
			if n.name.begins_with("BlueAI"):
				target = ball.position + Vector3(-2, 0, 0)
			else:
				target = ball.position + Vector3(1.5, 0, 0)
			var d: Vector3 = target - n.position
			d.y = 0
			if d.length() > 1.8:
				n.velocity.x = d.normalized().x * 3.2
				n.velocity.z = d.normalized().z * 3.2
			else:
				n.velocity.x = 0
				n.velocity.z = 0
			n.velocity.y -= 20.0 * delta
			n.move_and_slide()

func _kick_ball(is_shot: bool) -> void:
	var offset := ball.global_position - player.global_position
	if offset.length() < 3.0:
		var forward := Vector3(1, 0, 0)
		var force := BALL_SPEED if is_shot else BALL_SPEED * 0.62
		ball.apply_central_impulse((forward + Vector3.UP * (0.22 if is_shot else 0.08)).normalized() * force)
		status_label.text = "SHOT!" if is_shot else "PASS!"

func _check_goal() -> void:
	if abs(ball.position.x) > FIELD_X / 2 + 0.7 and abs(ball.position.z) < 3.6:
		if ball.position.x > 0:
			score_home += 1
		else:
			score_away += 1
		ball.position = Vector3.ZERO
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		status_label.text = "GOAL!"

func _update_hud() -> void:
	var minutes := int(match_time / 60.0) % 90
	hud.text = "PK  %d - %d  |  %02d:%02d" % [score_home, score_away, minutes, int(match_time) % 60]
