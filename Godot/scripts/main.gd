extends Node3D

const ARENA_SIZE := 24.0
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var hp := 100
var max_hp := 100
var xp := 0
var gold := 0
var kills := 0
var attack_cooldown := 0.0
var spawn_cooldown := 0.0
var enemies: Array[CharacterBody3D] = []
var pickups: Array[Area3D] = []
var enemy_material: StandardMaterial3D
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	_setup_world()
	_setup_player()
	_setup_camera()
	_setup_ui()
	for i in range(7):
		_spawn_enemy()

func _material(color: Color, emission := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if emission:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.65
	return mat

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material = mat
	mesh.position = pos
	parent.add_child(mesh)
	return mesh

func _setup_world() -> void:
	RenderingServer.set_default_clear_color(Color("#10151c"))
	var ground_mat := _material(Color("#303b3c"))
	_box(self, Vector3(0, -0.3, 0), Vector3(ARENA_SIZE * 2, 0.6, ARENA_SIZE * 2), ground_mat)
	var wall_mat := _material(Color("#171e26"))
	for x in range(-23, 24, 4):
		for z in range(-23, 24, 4):
			if (x + z) % 3 == 0:
				_box(self, Vector3(x, 0.012, z), Vector3(3.9, 0.02, 0.08), _material(Color("#3c4644")))
	for i in range(22):
		var x := rng.randf_range(-22, 22)
		var z := rng.randf_range(-22, 22)
		if Vector2(x, z).length() < 5.0:
			continue
		_box(self, Vector3(x, 0.35, z), Vector3(rng.randf_range(0.6, 1.8), 0.7, rng.randf_range(0.6, 1.8)), wall_mat)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -25, 0)
	light.light_energy = 1.2
	add_child(light)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#111820")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#84939e")
	env.ambient_light_energy = 0.55
	environment.environment = env
	add_child(environment)

func _make_body(color: Color, radius: float) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = 1.4
	mesh.mesh = capsule
	mesh.material = _material(color)
	mesh.position.y = 0.7
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = 1.4
	collision.shape = shape
	collision.position.y = 0.7
	body.add_child(collision)
	add_child(body)
	return body

func _setup_player() -> void:
	player = _make_body(Color("#67cbd2"), 0.42)
	player.name = "Wanderer"
	var blade := _box(player, Vector3(0.6, 0.8, -0.35), Vector3(0.12, 0.12, 1.1), _material(Color("#c6d3d6"), true))
	blade.rotation_degrees.y = -15

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 21.0
	camera.rotation_degrees = Vector3(-55, 0, 0)
	camera.current = true
	add_child(camera)
	_update_camera(1.0)

func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := ColorRect.new()
	panel.color = Color(0.03, 0.05, 0.07, 0.78)
	panel.position = Vector2(14, 14)
	panel.size = Vector2(350, 118)
	layer.add_child(panel)
	hud = Label.new()
	hud.position = Vector2(28, 23)
	hud.add_theme_font_size_override("font_size", 19)
	layer.add_child(hud)
	var help := Label.new()
	help.text = "WASD move  |  Mouse aim  |  Hold left click attack  |  E collect"
	help.position = Vector2(22, 146)
	help.add_theme_font_size_override("font_size", 15)
	layer.add_child(help)
	_update_hud()

func _update_hud() -> void:
	hud.text = "ASHENFALL  •  PROTOTYPE\nHP: %d/%d     XP: %d\nGold: %d     Enemies slain: %d" % [hp, max_hp, xp, gold, kills]

func _spawn_enemy() -> void:
	if enemies.size() >= 15:
		return
	var enemy := _make_body(Color("#a74650"), 0.43)
	enemy.name = "Hollow"
	var pos := Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
	if pos.distance_to(player.position) < 8:
		pos = player.position + Vector3(rng.randf_range(8, 12), 0, rng.randf_range(8, 12))
	enemy.position = pos.clamp(Vector3(-22, 0, -22), Vector3(22, 0, 22))
	enemy.set_meta("hp", 3)
	enemy.set_meta("hit_timer", 0.0)
	enemies.append(enemy)

func _spawn_gold(pos: Vector3) -> void:
	var area := Area3D.new()
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	mesh.mesh = sphere
	mesh.material = _material(Color("#f6c35b"), true)
	mesh.position.y = 0.3
	area.add_child(mesh)
	area.position = pos
	add_child(area)
	pickups.append(area)

func _physics_process(delta: float) -> void:
	if hp <= 0:
		if Input.is_key_pressed(KEY_R):
			get_tree().reload_current_scene()
		return
	var direction := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): direction.z -= 1
	if Input.is_key_pressed(KEY_S): direction.z += 1
	if Input.is_key_pressed(KEY_A): direction.x -= 1
	if Input.is_key_pressed(KEY_D): direction.x += 1
	direction = direction.normalized()
	player.velocity = direction * 7.5
	player.move_and_slide()
	player.position.x = clampf(player.position.x, -22, 22)
	player.position.z = clampf(player.position.z, -22, 22)
	_aim_at_mouse()
	_update_camera(delta)
	attack_cooldown = maxf(0, attack_cooldown - delta)
	spawn_cooldown -= delta
	if spawn_cooldown <= 0:
		spawn_cooldown = 3.0
		_spawn_enemy()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and attack_cooldown <= 0:
		_attack()
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy):
			continue
		var offset: Vector3 = player.position - enemy.position
		var distance: float = offset.length()
		if distance > 1.25:
			enemy.velocity = offset.normalized() * 2.6
			enemy.move_and_slide()
		var timer := float(enemy.get_meta("hit_timer")) - delta
		if distance < 1.5 and timer <= 0:
			hp = maxi(0, hp - 8)
			timer = 1.1
			_update_hud()
			if hp == 0:
				hud.text += "\nFALLEN — Press R to restart"
		enemy.set_meta("hit_timer", timer)
	if Input.is_key_pressed(KEY_E):
		for pickup in pickups.duplicate():
			if is_instance_valid(pickup) and player.position.distance_to(pickup.position) < 2.2:
				pickups.erase(pickup)
				pickup.queue_free()
				gold += rng.randi_range(3, 12)
				_update_hud()

func _aim_at_mouse() -> void:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	if absf(ray.y) < 0.0001:
		return
	var distance := -origin.y / ray.y
	if distance < 0:
		return
	var target := origin + ray * distance
	var diff := target - player.position
	diff.y = 0
	if diff.length() > 0.2:
		player.rotation.y = atan2(-diff.x, -diff.z)

func _update_camera(delta: float) -> void:
	var target := player.position + Vector3(0, 17, 12)
	camera.position = camera.position.lerp(target, minf(1.0, delta * 8.0))

func _attack() -> void:
	attack_cooldown = 0.38
	var forward := -player.global_transform.basis.z
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy):
			continue
		var diff: Vector3 = enemy.position - player.position
		diff.y = 0
		if diff.length() <= 2.7 and forward.dot(diff.normalized()) > 0.15:
			var health := int(enemy.get_meta("hp")) - 1
			enemy.set_meta("hp", health)
			if health <= 0:
				_spawn_gold(enemy.position)
				enemies.erase(enemy)
				enemy.queue_free()
				kills += 1
				xp += 25
				_update_hud()
