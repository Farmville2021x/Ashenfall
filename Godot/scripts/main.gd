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
const CLASSES := ["Dreadknight", "Ashen Ranger", "Stormweaver", "Hexbinder", "Gravecaller", "Bloodreaver"]
const BASE_STATS := [[20,10,10],[10,20,10],[10,10,20],[10,15,15],[15,10,15],[15,15,10]]
const SAVE_PATH := "user://ashenfall_characters.json"
var characters: Array = []
var active_slot := -1
var level := 1
var passive_points := 0
var allocated: Array = []
var tree_nodes: Array = []
var tree_edges: Array = []
var screen_layer: CanvasLayer
var screen_root: Control
var tree_view: Control
var tree_zoom := 1.0
var tree_offset := Vector2.ZERO
var tree_dragging := false
var tree_last_mouse := Vector2.ZERO
var menu_open := true
var vitality_bonus := 0
var damage_bonus := 0
var move_bonus := 0.0
var class_pick := 0
var name_edit: LineEdit


func _ready() -> void:
    rng.randomize()
    _setup_world()
    _setup_player()
    _setup_camera()
    _setup_ui()
    _load_characters()
    _generate_tree()
    _show_character_screen()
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

func _load_characters() -> void:
 if FileAccess.file_exists(SAVE_PATH):
  var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
  if file != null:
   var parsed: Variant = JSON.parse_string(file.get_as_text())
   if parsed is Array:
    characters = parsed
 while characters.size() < 12:
  characters.append(null)

func _save_characters() -> void:
 if active_slot >= 0 and characters[active_slot] is Dictionary:
  characters[active_slot]["level"] = level
  characters[active_slot]["xp"] = xp
  characters[active_slot]["gold"] = gold
  characters[active_slot]["passives"] = allocated.duplicate()
 var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify(characters))

func _generate_tree() -> void:
 # Data-driven radial graph: each node stores its coordinates, modifiers, and links.
 tree_nodes.clear()
 tree_edges.clear()
 var kinds := ["strength", "dexterity", "intelligence", "life", "damage", "speed"]
 for ring in range(1, 11):
  var count := ring * 12
  for j in range(count):
   var angle := TAU * float(j) / float(count)
   var id := tree_nodes.size()
   var pos := Vector2(cos(angle), sin(angle)) * float(ring) * 85.0
   var kind: String = kinds[(j + ring) % kinds.size()]
   var tier := "small"
   if ring >= 3 and j % 17 == 0:
    tier = "keystone"
   elif j % 7 == 0:
    tier = "notable"
   var node := {"id": id, "pos": [pos.x, pos.y], "kind": kind, "tier": tier, "links": []}
   tree_nodes.append(node)
   if j > 0:
    _link_tree(id, id - 1)
   if j == count - 1:
    _link_tree(id, id - j)
   if ring > 1 and j % 3 == 0:
    var previous_start := (ring - 2) * (ring - 1) * 6
    var previous_count := (ring - 1) * 12
    var nearest := previous_start + int(round(float(j) / float(count) * float(previous_count))) % previous_count
    _link_tree(id, nearest)
 # Six starting hubs share the same central network.
 for i in range(6):
  var angle := TAU * float(i) / 6.0
  var start := tree_nodes.size()
  tree_nodes.append({"id": start, "pos": [cos(angle) * 40.0, sin(angle) * 40.0], "kind": "start", "tier": "start", "links": []})
  _link_tree(start, i * 2)

func _link_tree(a: int, b: int) -> void:
 if a < 0 or b < 0 or a == b:
  return
 (tree_nodes[a]["links"] as Array).append(b)
 (tree_nodes[b]["links"] as Array).append(a)
 tree_edges.append([a, b])

func _start_node() -> int:
 return tree_nodes.size() - 6 + int(characters[active_slot].get("class", 0))

func _apply_passives() -> void:
 vitality_bonus = 0
 damage_bonus = 0
 move_bonus = 0.0
 for id_value in allocated:
  var id := int(id_value)
  if id < 0 or id >= tree_nodes.size():
   continue
  var node: Dictionary = tree_nodes[id]
  var multiplier := 3 if node["tier"] == "keystone" else (2 if node["tier"] == "notable" else 1)
  match str(node["kind"]):
   "life", "strength": vitality_bonus += 5 * multiplier
   "damage", "intelligence": damage_bonus += multiplier
   "speed", "dexterity": move_bonus += 0.12 * multiplier
 max_hp = 100 + vitality_bonus
 hp = mini(hp, max_hp)
 _update_hud()

func _clear_screen() -> void:
 if is_instance_valid(screen_layer):
  screen_layer.queue_free()
 screen_layer = CanvasLayer.new()
 screen_layer.layer = 10
 add_child(screen_layer)
 screen_root = Control.new()
 screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 screen_root.mouse_filter = Control.MOUSE_FILTER_STOP
 screen_layer.add_child(screen_root)

func _make_button(parent: Control, title: String, rect: Rect2, callback: Callable) -> Button:
 var button := Button.new()
 button.text = title
 button.position = rect.position
 button.size = rect.size
 button.add_theme_color_override("font_color", Color("#e5c28e"))
 button.pressed.connect(callback)
 parent.add_child(button)
 return button

func _make_label(parent: Control, title: String, rect: Rect2, font_size := 20) -> Label:
 var label := Label.new()
 label.text = title
 label.position = rect.position
 label.size = rect.size
 label.add_theme_font_size_override("font_size", font_size)
 label.add_theme_color_override("font_color", Color("#e5d8bf"))
 parent.add_child(label)
 return label

func _show_character_screen() -> void:
 menu_open = true
 _clear_screen()
 var backdrop := ColorRect.new()
 backdrop.color = Color("#10141df2")
 backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 screen_root.add_child(backdrop)
 _make_label(screen_root, "ASHENFALL  /  HALL OF THE FALLEN", Rect2(60, 35, 850, 55), 32)
 _make_label(screen_root, "YOUR ORIGIN DOES NOT DETERMINE YOUR DESTINY", Rect2(62, 88, 850, 35), 16)
 for i in range(12):
  var slot := i
  var row := i / 4
  var col := i % 4
  var entry: Variant = characters[i]
  var title: String = " + CREATE CHARACTER" if entry == null else str(entry.get("name", "Wanderer")) + "  /  " + CLASSES[clampi(int(entry.get("class", 0)), 0, 5)] + "  Lv." + str(entry.get("level", 1))
  _make_button(screen_root, title, Rect2(60 + col * 270, 155 + row * 95, 255, 72), func() -> void: _select_slot(slot))
 _make_label(screen_root, "12 CHARACTER SLOTS  •  ALL CLASSES CAN USE ALL EQUIPMENT AND SKILLS", Rect2(60, 480, 1050, 40), 16)

func _select_slot(slot: int) -> void:
 active_slot = slot
 if characters[slot] == null:
  _show_creation()
 else:
  _enter_character()

func _show_creation() -> void:
 _clear_screen()
 var bg := ColorRect.new()
 bg.color = Color("#10141df2")
 bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 screen_root.add_child(bg)
 _make_label(screen_root, "CREATE YOUR EXILE", Rect2(70, 35, 850, 65), 36)
 _make_label(screen_root, "All weapons, armor and skills are available to every class.", Rect2(70, 100, 1000, 40), 19)
 name_edit = LineEdit.new()
 name_edit.placeholder_text = "Character name"
 name_edit.max_length = 24
 name_edit.position = Vector2(70, 155)
 name_edit.size = Vector2(430, 44)
 screen_root.add_child(name_edit)
 class_pick = 0
 for i in range(6):
  var choice := i
  _make_button(screen_root, CLASSES[i], Rect2(70 + (i % 3) * 335, 230 + (i / 3) * 75, 315, 58), func() -> void: _choose_class(choice))
 _make_label(screen_root, "SELECTED: " + CLASSES[class_pick], Rect2(70, 400, 900, 45), 23).name = "SelectedClass"
 _make_button(screen_root, "BEGIN JOURNEY", Rect2(70, 480, 290, 60), _create_character)
 _make_button(screen_root, "BACK", Rect2(380, 480, 160, 60), _show_character_screen)

func _choose_class(index: int) -> void:
 class_pick = index
 var label := screen_root.get_node_or_null("SelectedClass") as Label
 if label != null:
  label.text = "SELECTED: " + CLASSES[index] + "  |  STR %d  DEX %d  INT %d" % BASE_STATS[index]

func _create_character() -> void:
 var title := name_edit.text.strip_edges()
 if title.length() < 2:
  name_edit.placeholder_text = "Enter at least 2 characters"
  return
 characters[active_slot] = {"name": title, "class": class_pick, "level": 1, "xp": 0, "gold": 0, "passives": []}
 _save_characters()
 _enter_character()

func _enter_character() -> void:
 var entry: Dictionary = characters[active_slot]
 level = int(entry.get("level", 1))
 xp = int(entry.get("xp", 0))
 gold = int(entry.get("gold", 0))
 allocated = entry.get("passives", []).duplicate()
 passive_points = maxi(0, level - 1 - allocated.size())
 hp = 100
 _apply_passives()
 player.name = str(entry.get("name", "Wanderer"))
 menu_open = false
 screen_layer.queue_free()
 _update_hud()

func _show_passive_tree() -> void:
 menu_open = true
 _clear_screen()
 var bg := ColorRect.new()
 bg.color = Color("#0c111af5")
 bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 screen_root.add_child(bg)
 _make_label(screen_root, "THE ASHEN WEB  /  PASSIVE TREE", Rect2(24, 12, 780, 50), 29)
 _make_label(screen_root, "POINTS AVAILABLE: %d   |   WHEEL: ZOOM   DRAG: PAN   CLICK: ALLOCATE" % passive_points, Rect2(26, 64, 950, 35), 17).name = "Points"
 _make_button(screen_root, "RETURN TO WORLD", Rect2(860, 20, 250, 54), _close_passive_tree)
 tree_view = Control.new()
 tree_view.position = Vector2(0, 110)
 tree_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 tree_view.set_script(preload("res://scripts/passive_tree_view.gd"))
 tree_view.set("owner_game", self)
 screen_root.add_child(tree_view)
 tree_zoom = 0.65
 tree_offset = Vector2.ZERO
 tree_view.queue_redraw()

func _close_passive_tree() -> void:
 menu_open = false
 screen_layer.queue_free()
 _save_characters()

func _allocate_passive(id: int) -> void:
 if passive_points <= 0 or allocated.has(id) or id == _start_node():
  return
 var neighbors: Array = tree_nodes[id]["links"]
 var connected := neighbors.has(_start_node())
 for neighbor in neighbors:
  if allocated.has(neighbor):
   connected = true
 if not connected:
  return
 allocated.append(id)
 passive_points -= 1
 _apply_passives()
 _save_characters()
 if is_instance_valid(tree_view):
  tree_view.queue_redraw()
 var points := screen_root.get_node_or_null("Points") as Label
 if points != null:
  points.text = "POINTS AVAILABLE: %d   |   WHEEL: ZOOM   DRAG: PAN   CLICK: ALLOCATE" % passive_points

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
    help.text = "WASD move  |  Mouse aim  |  Hold left click attack  |  E collect  |  P passive tree"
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
    if menu_open:
        return
    if Input.is_key_pressed(KEY_P):
        _show_passive_tree()
        return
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
    player.velocity = direction * (7.5 + move_bonus)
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
            var health := int(enemy.get_meta("hp")) - 1 - damage_bonus
            enemy.set_meta("hp", health)
            if health <= 0:
                _spawn_gold(enemy.position)
                enemies.erase(enemy)
                enemy.queue_free()
                kills += 1
                xp += 25
                if xp >= level * 100:
                    xp -= level * 100
                    level += 1
                    passive_points += 1
                _save_characters()
                _update_hud()
