extends Node3D

const ARENA_SIZE := 24.0
const ACT_ONE_SPAWN := Vector3(0.0, 0.0, 5.5)
const ASHEN_OUTSKIRTS := Vector3(0.0, 0.0, 68.0)
var in_outskirts := false
var quest_stage := 0
var quest_kills := 0
var interact_held := false
var quest_hint: Label
var dialog_layer: CanvasLayer
const TOWN_SAFE_RADIUS := 18.5
var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var health_label: Label
var potion_charges := [3, 3, 3, 3, 3]
var potion_key_held := [false, false, false, false, false]
var skill_cooldowns := [0.0, 0.0, 0.0, 0.0, 0.0]
var skill_buttons: Array[Button] = []
var potion_buttons: Array[Button] = []
var move_target := Vector3.ZERO
var moving_to_target := false
const GEAR_SLOTS := ["Weapon", "Offhand", "Helmet", "Chest", "Gloves", "Boots", "Belt", "Ring 1", "Ring 2", "Amulet"]
const GEM_NAMES := ["Heavy Strike", "Cleave", "Frost Slash", "Added Fire", "Brutality", "Faster Attacks", "Life Leech"]
const GEM_COLORS := ["red", "red", "blue", "red", "red", "green", "red"]
var equipment: Dictionary = {}
const Loot := preload("res://scripts/loot.gd")
var gear_bag: Array = []
var bonuses := Loot.stats({})
var gem_bag: Array = []
var selected_gem := -1
var inventory_open := false
var inventory_key_held := false
var gameplay_hud_layer: CanvasLayer
var hp := 100
var max_hp := 100
var xp := 0
var gold := 0
var kills := 0
var attack_cooldown := 0.0
var attack_lock := 0.0
var pending_supports := -1
var attack_duration := 0.38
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
var selection_stage: Node3D
var selection_camera: Camera3D
var selection_models: Array = []
const Knight := preload("res://scripts/dreadknight_model.gd")
var knight_actor: Knight
var knight_preview: Knight
var portrait := false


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
    mesh.material_override = mat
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
    # Starter settlement blockout: a safe, readable hub around the spawn point.
    _build_starter_town()
    _build_outskirts()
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

func _town_building(center: Vector3, width: float, depth: float, height: float, roof_color: Color) -> void:
    var plaster := _material(Color("#585149"))
    var timber := _material(Color("#29211d"))
    _box(self, center + Vector3(0,height*0.5,0), Vector3(width,height,depth), plaster)
    _box(self, center + Vector3(0,height+0.18,0), Vector3(width+0.6,0.36,depth+0.6), _material(roof_color))
    for side in [-1,1]:
        _box(self, center + Vector3(float(side)*(width*0.5-0.15),height*0.5,depth*0.5+0.03),Vector3(0.23,height,0.25),timber)
    _box(self,center+Vector3(0,0.95,depth*0.5+0.04),Vector3(0.85,1.9,0.12),timber)
    _box(self,center+Vector3(width*0.25,1.7,depth*0.5+0.07),Vector3(0.58,0.58,0.12),_material(Color("#a88d5d"),true))

func _town_sign(where: Vector3, words: String) -> void:
    var label := Label3D.new()
    label.text = words
    label.font_size = 35
    label.pixel_size = 0.009
    label.modulate = Color("#e4c69c")
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.no_depth_test = true
    label.position = where
    add_child(label)

func _build_starter_town() -> void:
    var cobble := _material(Color("#514b43"))
    var wood := _material(Color("#332923"))
    var iron := _material(Color("#242529"))
    # Main square and branching lanes are kept clear for click-to-move.
    _box(self,Vector3(0,0.025,0),Vector3(17,0.05,16),cobble)
    _box(self,Vector3(0,0.028,13),Vector3(4.5,0.05,12),cobble)
    _box(self,Vector3(13,0.028,0),Vector3(12,0.05,3.7),cobble)
    _town_building(Vector3(-13,0,-11),7,6,3.6,Color("#38302d"))
    _town_sign(Vector3(-13,3.1,-7.65),"THE BLACK ANVIL  /  SMITH")
    _town_building(Vector3(13,0,-11),7,6,3.8,Color("#40302b"))
    _town_sign(Vector3(13,3.2,-7.65),"WAYFARER'S REST  /  INN")
    _town_building(Vector3(-13,0,11),7,6,3.4,Color("#333b36"))
    _town_sign(Vector3(-13,3.0,7.65),"THE RELIQUARY  /  STASH")
    _town_building(Vector3(13,0,11),7,6,3.5,Color("#39323c"))
    _town_sign(Vector3(13,3.0,7.65),"CANDLEKEEP  /  OCCULTIST")
    # Central ruined shrine / waypoint, kept short so the character remains visible.
    _box(self,Vector3(0,0.14,-3),Vector3(3.2,0.28,3.2),iron)
    _box(self,Vector3(0,0.35,-3),Vector3(1.5,0.18,1.5),_material(Color("#6c655c")))
    var ember := OmniLight3D.new()
    ember.position = Vector3(0,1.7,-3)
    ember.light_color = Color("#64a8ff")
    ember.light_energy = 2.5
    ember.omni_range = 7
    add_child(ember)
    _town_sign(Vector3(0,2.0,-3),"ASHENFALL  /  WAYPOINT")
    # Gate and barricades suggest the dangerous wilderness beyond the settlement.
    for x in [-5.5,5.5]:
        _box(self,Vector3(x,1.5,19),Vector3(2,3,2),iron)
        _box(self,Vector3(x,3.15,19),Vector3(2.5,0.4,2.5),wood)
    _box(self,Vector3(0,3.6,19),Vector3(10,0.7,0.8),wood)
    _town_sign(Vector3(0,4.5,19),"THE ASHEN GATE  /  [E] TO OUTSKIRTS")
    _box(self,Vector3(2,0.6,5),Vector3(0.6,1.2,0.6),_material(Color("#6c6259")))
    _town_sign(Vector3(2,2.2,5),"ELDER MORWEN  [E]")
    for x in [-8.0,8.0]:
        for z in [-4.0,4.0]:
            _box(self,Vector3(x,0.65,z),Vector3(0.22,1.3,0.22),wood)
            var torch := OmniLight3D.new()
            torch.position = Vector3(x,1.45,z)
            torch.light_color = Color("#ff9b48")
            torch.light_energy = 1.4
            torch.omni_range = 4.5
            add_child(torch)

func _build_outskirts() -> void:
    var earth := _material(Color("#292d2c"))
    var stone := _material(Color("#4b4a43"))
    _box(self,Vector3(0,-0.3,68),Vector3(47,0.6,47),earth)
    for i in range(38):
        var x := rng.randf_range(-21,21)
        var z := rng.randf_range(48,89)
        if absf(x) < 4.0:
            continue
        _box(self,Vector3(x,0.4,z),Vector3(rng.randf_range(0.4,1.6),0.8,rng.randf_range(0.4,1.6)),stone)
    _box(self,Vector3(0,0.03,68),Vector3(5,0.07,44),stone)
    _town_sign(Vector3(0,2.8,47),"ACT I  /  THE ASHEN OUTSKIRTS")
    _town_sign(Vector3(0,1.8,89),"RETURN TO ASHENFALL  [E]")

func _transition_zone(to_outskirts: bool) -> void:
    pending_supports = -1
    attack_lock = 0.0
    if is_instance_valid(knight_actor):
        knight_actor.attack_phase = 1.0
    in_outskirts = to_outskirts
    player.position = ASHEN_OUTSKIRTS if to_outskirts else ACT_ONE_SPAWN
    move_target = player.position
    moving_to_target = false
    player.velocity = Vector3.ZERO
    for enemy in enemies:
        if is_instance_valid(enemy):
            enemy.queue_free()
    enemies.clear()
    for pickup in pickups:
        if is_instance_valid(pickup):
            pickup.queue_free()
    pickups.clear()
    if in_outskirts:
        for i in range(8):
            _spawn_enemy()
    _update_camera(1.0)
    _update_quest_hint()

func _npc_dialog(title: String, body: String, action: String, callback: Callable) -> void:
    menu_open = true
    dialog_layer = CanvasLayer.new()
    dialog_layer.layer = 25
    add_child(dialog_layer)
    var shade := ColorRect.new()
    shade.color = Color("#0b0b10dc")
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    dialog_layer.add_child(shade)
    var box := PanelContainer.new()
    box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    box.position = Vector2(-280,-150)
    box.custom_minimum_size = Vector2(560,300)
    dialog_layer.add_child(box)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation",18)
    box.add_child(content)
    var heading := Label.new()
    heading.text = title
    heading.add_theme_font_size_override("font_size",28)
    content.add_child(heading)
    var story := Label.new()
    story.text = body
    story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    story.custom_minimum_size = Vector2(530,130)
    content.add_child(story)
    var confirm := Button.new()
    confirm.text = action
    content.add_child(confirm)
    confirm.pressed.connect(func() -> void:
        dialog_layer.queue_free()
        menu_open = false
        callback.call()
        _update_quest_hint())

func _talk_to_elder() -> void:
    if quest_stage == 0:
        _npc_dialog("ELDER MORWEN  /  THE FALLEN ROAD","The Ashen Gate has fallen silent. Hollows stalk the outskirts. Clear five of them, then return to me.","ACCEPT QUEST",func() -> void:
            quest_stage = 1
            quest_kills = 0
            _save_characters())
    elif quest_stage == 1 and quest_kills < 5:
        _npc_dialog("ELDER MORWEN","The road remains unsafe. Defeat %d more Hollows in the Ashen Outskirts." % (5-quest_kills),"RETURN",func() -> void: pass)
    elif quest_stage == 1:
        _npc_dialog("ELDER MORWEN  /  QUEST COMPLETE","You have given our people a fighting chance. Take this gold for your courage.","CLAIM 100 GOLD",func() -> void:
            gold += 100
            quest_stage = 2
            _save_characters())
    else:
        _npc_dialog("ELDER MORWEN","The road is open. More of the Ashenfall story will follow.","CLOSE",func() -> void: pass)

func _update_quest_hint() -> void:
    if not is_instance_valid(quest_hint):
        return
    var objective := "Speak to Elder Morwen" if quest_stage == 0 else ("Slay Hollows: %d / 5" % quest_kills if quest_stage == 1 else "The Fallen Road — Complete")
    var interaction := ""
    if in_outskirts:
        if player.position.z > 85:
            interaction = "  |  E: Return to town"
    else:
        if player.position.distance_to(Vector3(2,0,5)) < 3.2:
            interaction = "  |  E: Talk to Elder Morwen"
        elif player.position.z > 16:
            interaction = "  |  E: Enter Ashen Outskirts"
    quest_hint.text = "ACT I — NORMAL  |  " + objective + interaction

func _make_body(color: Color, radius: float) -> CharacterBody3D:
    var body := CharacterBody3D.new()
    var mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = 1.4
    mesh.mesh = capsule
    mesh.material_override = _material(color)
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
  characters[active_slot]["act1_quest_stage"] = quest_stage
  characters[active_slot]["act1_quest_kills"] = quest_kills
  characters[active_slot]["passives"] = allocated.duplicate()
  characters[active_slot]["equipment"] = equipment.duplicate(true)
  characters[active_slot]["gear_bag"] = gear_bag.duplicate(true)
  characters[active_slot]["gems"] = gem_bag.duplicate(true)
 var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify(characters))

const WebLayout := preload("res://scripts/passive_layout.gd")

func _generate_tree() -> void:
 # Six asymmetric territories: curved highways, spiraling clusters and offshoots.
 # Stable deterministic IDs preserve existing character allocations.
 tree_nodes.clear()
 tree_edges.clear()
 var kinds := ["strength", "dexterity", "intelligence", "life", "damage", "speed"]
 var hubs: Array = []
 for sector in range(6):
  var hub := tree_nodes.size()
  hubs.append(hub)
  tree_nodes.append({"id": hub, "pos": WebLayout.POSITIONS[hub], "kind": "start", "tier": "start", "links": []})
 # Winding spokes: the main paths curve rather than following straight radii.
 var spokes: Array = []
 for sector in range(6):
  var path: Array = []
  var previous: int = int(hubs[sector])
  for step in range(1, 41):
   var id := tree_nodes.size()
   var tier := "notable" if step % 11 == 0 else "small"
   tree_nodes.append({"id": id, "pos": WebLayout.POSITIONS[id], "kind": kinds[(step + sector) % 6], "tier": tier, "links": []})
   _link_tree(previous, id)
   path.append(id)
   previous = id
  spokes.append(path)
 # Organic side clusters spiral out of the highways, with forks and dead ends.
 for sector in range(6):
  var path: Array = spokes[sector]
  for cluster in range(9):
   var anchor: int = int(path[3 + cluster * 4])
   var previous := anchor
   var length := 7 + (cluster * 3 + sector) % 8
   for step in range(length):
    var id := tree_nodes.size()
    var tier := "keystone" if step == length - 1 and cluster % 3 == 0 else ("notable" if step == length - 2 else "small")
    tree_nodes.append({"id": id, "pos": WebLayout.POSITIONS[id], "kind": kinds[(cluster + step + sector) % 6], "tier": tier, "links": []})
    _link_tree(previous, id)
    previous = id
   if cluster % 3 == 1:
    var fork := previous
    for step in range(4):
     var id := tree_nodes.size()
     tree_nodes.append({"id": id, "pos": WebLayout.POSITIONS[id], "kind": kinds[(sector + cluster + 2) % 6], "tier": "notable" if step == 3 else "small", "links": []})
     _link_tree(fork if step == 0 else id - 1, id)
 # Sparse bridges connect territories without forcing concentric rings.
 for sector in range(6):
  var here: Array = spokes[sector]
  var next: Array = spokes[(sector + 1) % 6]
  for depth in [11, 25, 38]:
   var left: int = int(here[depth])
   var right: int = int(next[depth])
   var previous := left
   for step in range(1, 7):
    var id := tree_nodes.size()
    tree_nodes.append({"id": id, "pos": WebLayout.POSITIONS[id], "kind": kinds[(sector + depth + step) % 6], "tier": "notable" if step == 4 else "small", "links": []})
    _link_tree(previous, id)
    previous = id
   _link_tree(previous, right)
 assert(tree_nodes.size() == WebLayout.POSITIONS.size())

func _link_tree(a: int, b: int) -> void:
 if a < 0 or b < 0 or a == b:
  return
 (tree_nodes[a]["links"] as Array).append(b)
 (tree_nodes[b]["links"] as Array).append(a)
 tree_edges.append([a, b])

func _start_node() -> int:
 return int(characters[active_slot].get("class", 0))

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
 bonuses = Loot.stats(equipment)
 damage_bonus += int(bonuses.damage)
 move_bonus += 7.5 * float(bonuses.speed) / 100.0
 max_hp = 100 + vitality_bonus + int(bonuses.life)
 hp = mini(hp, max_hp)
 _update_hud()

func _clear_screen() -> void:
 if is_instance_valid(screen_layer):
  screen_layer.queue_free()
 screen_layer = CanvasLayer.new()
 screen_layer.layer = 10
 add_child(screen_layer)
 screen_root = Control.new()
 screen_layer.add_child(screen_root)
 screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 screen_root.mouse_filter = Control.MOUSE_FILTER_STOP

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

func _clear_selection_stage() -> void:
 if is_instance_valid(selection_stage):
  selection_stage.queue_free()
 selection_stage = null
 selection_models.clear()
 if is_instance_valid(selection_camera):
  selection_camera.queue_free()
 selection_camera = null
 if is_instance_valid(camera):
  camera.current = true

func _stage_piece(parent: Node3D, position: Vector3, dimensions: Vector3, tint: Color) -> void:
 _box(parent, position, dimensions, _material(tint))

func _stage_limb(parent: Node3D, from: Vector3, to: Vector3, thickness: float, tint: Color) -> void:
 var piece := MeshInstance3D.new()
 var mesh := CylinderMesh.new()
 mesh.top_radius = thickness
 mesh.bottom_radius = thickness * 1.15
 mesh.height = from.distance_to(to)
 piece.mesh = mesh
 piece.material_override = _material(tint)
 piece.position = (from + to) * 0.5
 piece.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
 parent.add_child(piece)

func _build_selection_stage() -> void:
 _clear_selection_stage()
 selection_stage = Node3D.new()
 selection_stage.position = Vector3(0, 0, -65)
 add_child(selection_stage)
 var timber := Color("#292321")
 var plank := Color("#3d302a")
 var iron := Color("#17191b")
 var stone := Color("#272a2a")
 # A complete room, not an exposed floating platform.
 _stage_piece(selection_stage, Vector3(0, -0.2, 0), Vector3(19, 0.4, 20), stone)
 _stage_piece(selection_stage, Vector3(0, 5.5, 0), Vector3(19, 0.5, 20), timber)
 _stage_piece(selection_stage, Vector3(0, 2.5, -9.7), Vector3(19, 5.5, 0.5), stone)
 for side in [-1, 1]:
  _stage_piece(selection_stage, Vector3(float(side) * 9.4, 2.5, 0), Vector3(0.5, 5.5, 20), stone)
  for bay in range(5):
   var z := float(bay) * 4.0 - 8.0
   _stage_piece(selection_stage, Vector3(float(side) * 7.3, 2.6, z), Vector3(0.5, 5.2, 0.55), timber)
   _stage_piece(selection_stage, Vector3(float(side) * 7.3, 4.7, z + 1.8), Vector3(0.35, 0.4, 3.6), timber)
   for bar in range(5):
    _stage_piece(selection_stage, Vector3(float(side) * 7.3, 2.3, z + float(bar) * 0.68), Vector3(0.09, 4.1, 0.09), iron)
 for i in range(19):
  _stage_piece(selection_stage, Vector3(0, -0.015, float(i) - 9.0), Vector3(18.7, 0.06, 0.82), plank.darkened(0.13 if i % 3 == 0 else 0.0))
 for i in range(6):
  var z := float(i) * 3.4 - 8.5
  _stage_piece(selection_stage, Vector3(0, 5.05, z), Vector3(18.5, 0.45, 0.45), timber)
  for side in [-1, 1]:
   _stage_piece(selection_stage, Vector3(float(side) * 5.0, 4.5, z), Vector3(0.16, 1.2, 0.16), iron)
 # Six distinct humanoid silhouettes; equipment is deliberately separate geometry.
 var palette := [Color("#444a50"), Color("#534839"), Color("#303e56"), Color("#493645"), Color("#4c4942"), Color("#583b33")]
 for i in range(6):
  var figure := Node3D.new()
  figure.position = Vector3((float(i) - 2.5) * 1.95, 0, -1.2 + absf(float(i) - 2.5) * 0.28)
  selection_stage.add_child(figure)
  if i == 0:
   knight_preview = Knight.new()
   knight_preview.rotation.y = 0.41
   figure.add_child(knight_preview)
   var rim := OmniLight3D.new()
   rim.position = Vector3(-1.2, 3.1, -0.85)
   rim.light_color = Color("#a9d5ff")
   rim.light_energy = 3.4
   rim.omni_range = 4.2
   figure.add_child(rim)
   var key := OmniLight3D.new()
   key.position = Vector3(0.85, 2.85, 1.65)
   key.light_color = Color("#ffead5")
   key.light_energy = 3.3
   key.omni_range = 4.3
   figure.add_child(key)
   selection_models.append(figure)
   continue
  var cloth: Color = palette[i]
  var skin := Color("#887267") if i != 4 else Color("#aaa29a")
  var torso := MeshInstance3D.new()
  var chest := BoxMesh.new()
  chest.size = Vector3(0.85 if i == 5 else 0.67, 0.94, 0.4)
  torso.mesh = chest
  torso.material_override = _material(cloth)
  torso.position.y = 1.42
  figure.add_child(torso)
  var head := MeshInstance3D.new()
  var face := SphereMesh.new()
  face.radius = 0.23
  face.height = 0.49
  head.mesh = face
  head.material_override = _material(skin)
  head.position = Vector3(0, 2.19, 0)
  figure.add_child(head)
  _stage_piece(figure, Vector3(0, 0.94, 0), Vector3(0.7, 0.18, 0.38), cloth.darkened(0.35))
  for side in [-1, 1]:
   _stage_limb(figure, Vector3(float(side) * 0.23, 1.0, 0), Vector3(float(side) * 0.27, 0.14, 0.04), 0.14, cloth.darkened(0.3))
   _stage_limb(figure, Vector3(float(side) * 0.45, 1.75, 0), Vector3(float(side) * 0.54, 0.96, 0.1), 0.12, skin)
   _stage_piece(figure, Vector3(float(side) * 0.28, 0.14, 0.14), Vector3(0.32, 0.25, 0.57), iron)
  if i == 1:
   _stage_piece(figure, Vector3(0, 2.38, 0.08), Vector3(0.6, 0.2, 0.56), cloth.darkened(0.45))
  elif i == 2 or i == 4:
   _stage_piece(figure, Vector3(0, 0.62, 0), Vector3(0.76, 1.1, 0.42), cloth)
  elif i == 5:
   _stage_piece(figure, Vector3(0, 1.6, 0.25), Vector3(0.7, 0.13, 0.15), Color("#8b3d35"))
  selection_models.append(figure)
 for x in [-6.8, 6.8]:
  var torch := OmniLight3D.new()
  torch.position = Vector3(x, 3.0, -3.0)
  torch.light_color = Color("#ff9d4b")
  torch.light_energy = 2.2
  torch.omni_range = 11.0
  selection_stage.add_child(torch)
  _stage_piece(selection_stage, Vector3(x, 2.7, -3.0), Vector3(0.18, 0.55, 0.18), Color("#a24e25"))
 var fill := OmniLight3D.new()
 fill.position = Vector3(0, 4.2, 3.0)
 fill.light_color = Color("#91a9b8")
 fill.light_energy = 1.4
 fill.omni_range = 15.0
 selection_stage.add_child(fill)
 selection_camera = Camera3D.new()
 selection_camera.fov = 55.0
 selection_camera.position = selection_stage.position + Vector3(0, 2.6, 8.2)
 add_child(selection_camera)
 selection_camera.look_at(selection_stage.position + Vector3(0, 1.35, -1.2))
 selection_camera.current = true

func _focus_selection(index: int) -> void:
 for i in range(selection_models.size()):
  var figure: Node3D = selection_models[i]
  figure.scale = Vector3.ONE * (1.08 if i == index else 1.0)
 if not is_instance_valid(selection_camera):
  return
 var chosen: Node3D = selection_models[index]
 for other in selection_models:
  other.visible = other == chosen
 var close := index == 0 and portrait
 var height := 0.91 if close else (2.99 if index == 0 else 3.19)
 var distance := 7.5 if index == 0 and not close else 3.95
 var aspect := get_viewport().get_visible_rect().size.aspect()
 selection_camera.fov = rad_to_deg(2.0*atan(height/(2.0*distance)))
 selection_camera.global_position = chosen.global_position + Vector3(-height*aspect*0.22, 2.29 if close else (1.31 if index == 0 else 1.39), distance)
 selection_camera.rotation = Vector3.ZERO
 if index == 0:
  knight_preview.rotation.y = -0.29
 for key in ["Armor", "Zoom", "Turn"]:
  var control := screen_root.get_node_or_null("Choices/"+key) as Control
  if control:
   control.visible = index == 0

func _zoom_knight() -> void:
 portrait = not portrait
 _focus_selection(0)

func _turn_knight() -> void:
 knight_preview.rotate_y(PI/4.0)

func _show_character_screen() -> void:
 menu_open = true
 if is_instance_valid(gameplay_hud_layer):
  gameplay_hud_layer.visible = false
 _build_selection_stage()
 _clear_screen()
 var top := ColorRect.new()
 top.color = Color("#090b0dba")
 screen_root.add_child(top)
 top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 top.offset_bottom = 92
 top.mouse_filter = Control.MOUSE_FILTER_IGNORE
 _make_label(screen_root, "A S H E N F A L L", Rect2(28, 10, 650, 48), 31)
 _make_label(screen_root, "THE HALL OF THE FALLEN", Rect2(30, 57, 500, 26), 14)
 var bottom := ColorRect.new()
 bottom.color = Color("#090b0de8")
 screen_root.add_child(bottom)
 bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 bottom.offset_top = -172
 bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
 var heading := _make_label(screen_root, "SELECT A SOUL", Rect2(24, 0, 330, 28), 18)
 heading.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
 heading.offset_left = 24
 heading.offset_top = -166
 heading.offset_right = 354
 heading.offset_bottom = -138
 heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
 var viewport_width := get_viewport().get_visible_rect().size.x
 var margin := 16.0
 var gap := 8.0
 var cell_width := maxf(70.0, (viewport_width - 2.0 * margin - 5.0 * gap) / 6.0)
 for i in range(12):
  var slot := i
  var entry: Variant = characters[i]
  var title: String = "+ NEW" if entry == null else "%s  Lv.%d" % [str(entry.get("name", "Wanderer")), int(entry.get("level", 1))]
  var button := _make_button(screen_root, title, Rect2(0, 0, cell_width, 48), func() -> void: _select_slot(slot))
  button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
  var left := margin + float(i % 6) * (cell_width + gap)
  var top_offset := -132.0 + float(i / 6) * 57.0
  button.offset_left = left
  button.offset_top = top_offset
  button.offset_right = left + cell_width
  button.offset_bottom = top_offset + 48.0
  button.alignment = HORIZONTAL_ALIGNMENT_CENTER
  button.mouse_filter = Control.MOUSE_FILTER_STOP

func _select_slot(slot: int) -> void:
 active_slot = slot
 if characters[slot] == null:
  _show_creation()
 else:
  _enter_character()

func _show_creation() -> void:
 if is_instance_valid(gameplay_hud_layer):
  gameplay_hud_layer.visible = false
 _build_selection_stage()
 _clear_screen()
 var bg := ColorRect.new()
 bg.color = Color("#10141d44")
 screen_root.add_child(bg)
 bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var panel := Control.new()
 panel.position = Vector2(26, 24)
 var viewport_size := get_viewport().get_visible_rect().size
 panel.scale = Vector2.ONE * minf(viewport_size.x * 0.46 / 490.0, (viewport_size.y-48.0)/535.0)
 screen_root.add_child(panel)
 panel.name = "Choices"
 _make_label(panel, "CREATE YOUR EXILE", Rect2(0, 0, 460, 58), 34)
 name_edit = LineEdit.new()
 name_edit.placeholder_text = "Character name"
 name_edit.max_length = 24
 name_edit.position = Vector2(0, 75)
 name_edit.size = Vector2(454, 46)
 panel.add_child(name_edit)
 for i in range(6):
  var choice := i
  _make_button(panel, CLASSES[i], Rect2((i%2)*232, 145+(i/2)*62, 222, 52), func() -> void: _choose_class(choice))
 _make_label(panel, "", Rect2(0, 340, 470, 40), 17).name = "SelectedClass"
 var gear := _make_button(panel, "Hide gear", Rect2(0,396,145,40),func() -> void: knight_preview.show_gear(not (panel.get_node("Armor") as Button).button_pressed))
 gear.name = "Armor"
 gear.toggle_mode = true
 _make_button(panel, "Zoom", Rect2(155,396,145,40),_zoom_knight).name = "Zoom"
 _make_button(panel, "Turn", Rect2(310,396,144,40),_turn_knight).name = "Turn"
 _make_button(panel, "BEGIN JOURNEY", Rect2(0,470,285,58), _create_character)
 _make_button(panel, "BACK", Rect2(297,470,157,58), _show_character_screen)
 portrait = false
 _choose_class(0)

func _choose_class(index: int) -> void:
 class_pick = index
 _focus_selection(index)
 var label := screen_root.get_node_or_null("Choices/SelectedClass") as Label
 if label != null:
  label.text = CLASSES[index] + "  |  STR %d  DEX %d  INT %d" % BASE_STATS[index]

func _create_character() -> void:
 var title := name_edit.text.strip_edges()
 if title.length() < 2:
  name_edit.placeholder_text = "Enter at least 2 characters"
  return
 characters[active_slot] = {"name": title, "class": class_pick, "level": 1, "xp": 0, "gold": 0, "passives": []}
 _save_characters()
 _enter_character()

func _enter_character() -> void:
 _clear_selection_stage()
 in_outskirts = false
 # All new and returning characters enter through the Act I settlement.
 player.position = ACT_ONE_SPAWN
 player.velocity = Vector3.ZERO
 move_target = ACT_ONE_SPAWN
 moving_to_target = false
 _update_camera(1.0)
 if is_instance_valid(gameplay_hud_layer):
  gameplay_hud_layer.visible = true
 var entry: Dictionary = characters[active_slot]
 level = int(entry.get("level", 1))
 xp = int(entry.get("xp", 0))
 gold = int(entry.get("gold", 0))
 quest_stage = int(entry.get("act1_quest_stage",0))
 quest_kills = int(entry.get("act1_quest_kills",0))
 _update_quest_hint()
 equipment = entry.get("equipment", {}).duplicate(true)
 gear_bag = entry.get("gear_bag", []).duplicate(true)
 gem_bag = entry.get("gems", []).duplicate(true)
 if equipment.is_empty():
  equipment = {
   "Weapon": {"name": "Rustbound Greatsword", "sockets": ["red", "red", "green"], "gems": [0, -1, -1]},
   "Chest": {"name": "Worn Cuirass", "sockets": ["red", "blue", "red", "green"], "gems": [-1, -1, -1, -1]},
   "Helmet": {"name": "Fallen Hood", "sockets": ["blue", "red"], "gems": [-1, -1]},
   "Gloves": {"name": "Iron Grips", "sockets": ["green", "red"], "gems": [-1, -1]},
   "Boots": {"name": "Traveler Boots", "sockets": ["green", "blue"], "gems": [-1, -1]}
  }
  if gem_bag.is_empty():
   gem_bag = [1, 2, 3, 4, 5, 6]
 for slot in equipment:
  var piece: Dictionary = equipment[slot]
  piece["slot"] = slot
  if not piece.has("rarity"):
   piece["rarity"] = "Common"
   piece["armor"] = int(Loot.BASES[slot][1]) if Loot.BASES.has(slot) else 0
   piece["affixes"] = {}
 allocated = entry.get("passives", []).duplicate()
 passive_points = maxi(0, level - 1 - allocated.size())
 hp = 100
 _apply_passives()
 if int(entry.get("class",0)) == 0:
  for node in player.get_children():
   if node is MeshInstance3D:
    node.hide()
  knight_actor = Knight.new()
  knight_actor.combat = true
  knight_actor.scale = Vector3.ONE * 0.72
  knight_actor.rotation.y = PI
  player.add_child(knight_actor)
 player.name = str(entry.get("name", "Wanderer"))
 menu_open = false
 screen_layer.queue_free()
 _update_hud()

func _show_passive_tree() -> void:
 menu_open = true
 _clear_screen()
 var bg := ColorRect.new()
 bg.color = Color("#0c111af5")
 screen_root.add_child(bg)
 bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _make_label(screen_root, "THE ASHEN WEB  /  PASSIVE TREE", Rect2(24, 12, 780, 50), 29)
 _make_label(screen_root, "POINTS AVAILABLE: %d   |   WHEEL: ZOOM   DRAG: PAN   CLICK: ALLOCATE" % passive_points, Rect2(26, 64, 950, 35), 17).name = "Points"
 _make_button(screen_root, "RETURN TO WORLD", Rect2(860, 20, 250, 54), _close_passive_tree)
 tree_view = Control.new()
 tree_view.set_script(preload("res://scripts/passive_tree_view.gd"))
 screen_root.add_child(tree_view)
 tree_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 tree_view.offset_top = 110.0
 tree_view.set("owner_game", self)
 tree_zoom = 0.65
 var start: Array = WebLayout.POSITIONS[_start_node()]
 tree_offset = -Vector2(start[0], start[1]) * tree_zoom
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
    player.position = ACT_ONE_SPAWN
    move_target = ACT_ONE_SPAWN
    var blade := _box(player, Vector3(0.6, 0.8, -0.35), Vector3(0.12, 0.12, 1.1), _material(Color("#c6d3d6"), true))
    blade.rotation_degrees.y = -15

func _setup_camera() -> void:
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 8.32
    camera.rotation_degrees = Vector3(-55, 0, 0)
    camera.current = true
    add_child(camera)
    _update_camera(1.0)

func _setup_ui() -> void:
    gameplay_hud_layer = CanvasLayer.new()
    add_child(gameplay_hud_layer)
    var bar := HBoxContainer.new()
    bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    bar.position = Vector2(-310, -78)
    bar.add_theme_constant_override("separation", 7)
    gameplay_hud_layer.add_child(bar)
    health_label = Label.new()
    health_label.custom_minimum_size = Vector2(110, 52)
    health_label.add_theme_font_size_override("font_size", 18)
    bar.add_child(health_label)
    var keys := ["RMB", "Q", "W", "E", "R"]
    var names := ["", "", "", "", ""]
    for i in range(5):
        var slot := i
        var button := Button.new()
        button.custom_minimum_size = Vector2(74, 54)
        button.text = keys[i] + "\n" + names[i]
        button.pressed.connect(func() -> void: _use_skill(slot))
        bar.add_child(button)
        skill_buttons.append(button)
    var potion_bar := HBoxContainer.new()
    potion_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    potion_bar.position = Vector2(-152, -145)
    potion_bar.add_theme_constant_override("separation", 6)
    gameplay_hud_layer.add_child(potion_bar)
    for i in range(5):
        var slot := i
        var button := Button.new()
        button.custom_minimum_size = Vector2(55, 40)
        button.pressed.connect(func() -> void: _use_potion(slot))
        potion_bar.add_child(button)
        potion_buttons.append(button)
    quest_hint = Label.new()
    quest_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    quest_hint.position = Vector2(20,20)
    quest_hint.add_theme_font_size_override("font_size",18)
    quest_hint.add_theme_color_override("font_color",Color("#efd4a3"))
    gameplay_hud_layer.add_child(quest_hint)
    _update_quest_hint()
    _update_hud()

func _update_hud() -> void:
    if is_instance_valid(health_label):
        health_label.text = "HP\n%d / %d" % [hp, max_hp]
    for i in range(potion_buttons.size()):
        potion_buttons[i].text = "%d\n%d" % [i + 1, potion_charges[i]]
        potion_buttons[i].disabled = potion_charges[i] <= 0
    var active := _active_gems()
    for i in range(skill_buttons.size()):
        var gem_id := int(active[i]) if i < active.size() else -1
        skill_buttons[i].text = ["RMB", "Q", "W", "E", "R"][i] + "\n" + (GEM_NAMES[gem_id] if gem_id >= 0 else "Empty")
        skill_buttons[i].disabled = skill_cooldowns[i] > 0.0 or gem_id < 0

func _use_potion(slot: int) -> void:
    if menu_open or hp <= 0 or potion_charges[slot] <= 0 or hp >= max_hp:
        return
    potion_charges[slot] -= 1
    hp = mini(max_hp, hp + 35 + int(bonuses.flask))
    _update_hud()

func _use_skill(slot: int) -> void:
    if menu_open or hp <= 0 or skill_cooldowns[slot] > 0.0 or attack_lock > 0.0:
        return
    var active := _active_gems()
    if slot >= active.size():
        return
    _aim_at_mouse()
    var pace := 1.0 + float(bonuses.haste)/100.0
    _attack(_socketed_support_count(slot), pace)
    skill_cooldowns[slot] = (0.38 if int(active[slot]) == 0 else (0.6 if int(active[slot]) == 1 else 0.75)) / pace
    _update_hud()

func _active_gems() -> Array:
    var found: Array = []
    for slot in GEAR_SLOTS:
        if not equipment.has(slot):
            continue
        var item: Dictionary = equipment[slot]
        for gem in item.get("gems", []):
            var id := int(gem)
            if id >= 0 and id <= 2:
                found.append(id)
    return found.slice(0, 5)

func _socketed_support_count(skill: int) -> int:
    for slot in GEAR_SLOTS:
        var item: Dictionary = equipment.get(slot,{})
        for i in range(item.get("gems",[]).size()):
            var id := int(item.gems[i])
            if id >= 0 and id <= 2:
                if skill == 0:
                    return Loot.support_count(item,i)
                skill -= 1
    return 0

func _equip_drop(index: int) -> void:
    var item: Dictionary = gear_bag[index]
    var slot: String = item.slot
    if equipment.has(slot):
        gear_bag[index] = equipment[slot]
    else:
        gear_bag.remove_at(index)
    equipment[slot] = item
    selected_gem = -1
    _apply_passives()
    _save_characters()

func _drop_gear(pos: Vector3, item: Dictionary) -> void:
    var pickup := Area3D.new()
    pickup.set_meta("gear", item)
    var tint: Color = Loot.TINT[item.rarity]
    var shard := _box(pickup, Vector3(0,0.32,0),Vector3(0.22,0.36,0.22),_material(tint,true))
    shard.rotation_degrees.z = 45
    var tag := Label3D.new()
    tag.text = item.rarity + " " + item.name
    tag.modulate = tint
    tag.font_size = 28
    tag.outline_size = 9
    tag.pixel_size = 0.009
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.no_depth_test = true
    tag.position.y = 0.95
    pickup.add_child(tag)
    pickup.position = pos
    add_child(pickup)
    pickups.append(pickup)

func _collect_gear(pickup: Area3D) -> bool:
    # Leave enough cells to remove every gem, including gems in spare items.
    var used := gear_bag.size() + gem_bag.size()
    for item in equipment.values() + gear_bag:
        for gem in item.gems:
            if int(gem) >= 0:
                used += 1
    if used >= 60:
        var label := pickup.get_child(-1) as Label3D
        label.text = "Bag full"
        return false
    gear_bag.append(pickup.get_meta("gear"))
    _save_characters()
    return true

func _unhandled_key_input(event: InputEvent) -> void:
    if inventory_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_I:
        _close_inventory()
        get_viewport().set_input_as_handled()

func _show_inventory() -> void:
    inventory_open = true
    selected_gem = -1
    menu_open = true
    _clear_screen()
    gameplay_hud_layer.visible = false
    var panel := preload("res://scripts/inventory_view.gd").new()
    panel.game = self
    screen_root.add_child(panel)

func _click_socket(slot: String, index: int) -> String:
    var item: Dictionary = equipment.get(slot, {})
    if item.is_empty():
        return "No item equipped in that slot."
    var gems: Array = item["gems"]
    if int(gems[index]) >= 0:
        gem_bag.append(int(gems[index]))
        gems[index] = -1
    elif selected_gem >= 0 and selected_gem < gem_bag.size():
        var gem_id := int(gem_bag[selected_gem])
        if GEM_COLORS[gem_id] != str(item["sockets"][index]):
            return "Socket color does not match this gem."
        gems[index] = gem_id
        gem_bag.remove_at(selected_gem)
    else:
        return "Select a gem from the bag first."
    equipment[slot] = item
    selected_gem = -1
    _save_characters()
    _update_hud()
    return ""

func _close_inventory() -> void:
    gameplay_hud_layer.visible = true
    inventory_open = false
    menu_open = false
    screen_layer.queue_free()
    _save_characters()

func _mouse_ground() -> Vector3:
    var origin := camera.project_ray_origin(get_viewport().get_mouse_position())
    var ray := camera.project_ray_normal(get_viewport().get_mouse_position())
    if absf(ray.y) < 0.0001:
        return player.position
    var distance := -origin.y / ray.y
    return origin + ray * maxf(0.0, distance)

func _spawn_enemy() -> void:
    if not in_outskirts or enemies.size() >= 15:
        return
    var enemy := _make_body(Color("#a74650"), 0.43)
    enemy.name = "Hollow"
    var pos := Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(49, 88))
    if pos.distance_to(player.position) < 8:
        pos.z = 85.0 if player.position.z < 70.0 else 52.0
    # Hostile spawns belong outside the Act I town square.
    enemy.position = pos.clamp(Vector3(-22, 0, 48), Vector3(22, 0, 89))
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
    mesh.material_override = _material(Color("#f6c35b"), true)
    mesh.position.y = 0.3
    area.add_child(mesh)
    area.position = pos
    add_child(area)
    pickups.append(area)

func _physics_process(delta: float) -> void:
    if menu_open:
        return
    var inventory_pressed := Input.is_key_pressed(KEY_I)
    if inventory_pressed and not inventory_key_held:
        _show_inventory()
        inventory_key_held = true
        return
    inventory_key_held = inventory_pressed
    if Input.is_key_pressed(KEY_P):
        _show_passive_tree()
        return
    var interact := Input.is_key_pressed(KEY_E)
    if interact and not interact_held:
        if in_outskirts and player.position.z > 85:
            _transition_zone(false)
        elif not in_outskirts and player.position.z > 16:
            _transition_zone(true)
        elif not in_outskirts and player.position.distance_to(Vector3(2,0,5)) < 3.2:
            _talk_to_elder()
    interact_held = interact
    if menu_open:
        return
    if hp <= 0:
        if Input.is_key_pressed(KEY_F):
            get_tree().reload_current_scene()
        return
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    attack_lock = maxf(0.0, attack_lock - delta)
    if is_instance_valid(knight_actor) and knight_actor.attack_phase < 1.0:
        knight_actor.attack_phase = 1.0 - attack_lock / attack_duration
        if pending_supports >= 0 and knight_actor.attack_phase >= Knight.CONTACT:
            _resolve_attack(pending_supports)
            pending_supports = -1
    for i in range(5):
        skill_cooldowns[i] = maxf(0.0, skill_cooldowns[i] - delta)
    if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        move_target = _mouse_ground()
        moving_to_target = true
    var move_delta := move_target - player.position
    move_delta.y = 0.0
    if moving_to_target and move_delta.length() < 0.24:
        moving_to_target = false
    player.velocity = move_delta.normalized() * (7.5 + move_bonus) if moving_to_target and attack_lock <= 0.0 else Vector3.ZERO
    player.move_and_slide()
    player.position.x = clampf(player.position.x, -22, 22)
    player.position.z = clampf(player.position.z, 46, 90) if in_outskirts else clampf(player.position.z, -22, 22)
    _update_quest_hint()
    if player.velocity.length() > 0.1:
        player.rotation.y = atan2(-player.velocity.x, -player.velocity.z)
    if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        _use_skill(0)
    for i in range(4):
        if Input.is_key_pressed([KEY_Q, KEY_W, KEY_E, KEY_R][i]):
            _use_skill(i + 1)
    for i in range(5):
        var pressed := Input.is_key_pressed([KEY_1, KEY_2, KEY_3, KEY_4, KEY_5][i])
        if pressed and not potion_key_held[i]:
            _use_potion(i)
        potion_key_held[i] = pressed
    _update_hud()
    _update_camera(delta)
    spawn_cooldown -= delta
    if spawn_cooldown <= 0:
        spawn_cooldown = 3.0
        _spawn_enemy()
    for enemy in enemies.duplicate():
        if not is_instance_valid(enemy):
            continue
        var offset: Vector3 = player.position - enemy.position
        var distance: float = offset.length()
        if distance > 1.25 and in_outskirts:
            enemy.velocity = offset.normalized() * 2.6
            enemy.move_and_slide()
        var timer := float(enemy.get_meta("hit_timer")) - delta
        if distance < 1.5 and timer <= 0 and in_outskirts:
            if rng.randf()*100.0 >= float(bonuses.dodge):
                var hit := maxi(1,roundi(800.0/(100.0+float(bonuses.armor))))
                hp = maxi(0, hp - hit)
            timer = 1.1
            _update_hud()
            if hp == 0:
                health_label.text = "FALLEN - Press F to restart"
        enemy.set_meta("hit_timer", timer)
    for pickup in pickups.duplicate():
        if not is_instance_valid(pickup):
            continue
        var ground_distance: float = ((player.position - pickup.position) * Vector3(1,0,1)).length()
        if ground_distance < 2.2:
            if pickup.has_meta("gear"):
                if ground_distance > 1.1 or not _collect_gear(pickup):
                    continue
            else:
                gold += roundi(rng.randi_range(3,12)*(1.0+float(bonuses.gold)/100.0))
            pickups.erase(pickup)
            pickup.queue_free()
            _update_hud()

func _aim_at_mouse() -> void:
    var target := _mouse_ground()
    var diff := target - player.position
    diff.y = 0
    if diff.length() > 0.2:
        player.rotation.y = atan2(-diff.x, -diff.z)

func _update_camera(delta: float) -> void:
    var target := player.position + Vector3(0, 11, 8)
    camera.position = camera.position.lerp(target, minf(1.0, delta * 8.0))

func _attack(supports: int, pace: float) -> void:
    attack_cooldown = 0.38 / pace
    attack_lock = attack_cooldown
    player.velocity = Vector3.ZERO
    if is_instance_valid(knight_actor):
        attack_duration = attack_cooldown
        knight_actor.connected = false
        knight_actor.attack_phase = 0.0
        pending_supports = supports
        return
    _resolve_attack(supports)

func _resolve_attack(supports: int) -> void:
    var forward := -player.global_transform.basis.z
    for enemy in enemies.duplicate():
        if not is_instance_valid(enemy):
            continue
        var diff: Vector3 = enemy.position - player.position
        diff.y = 0
        if diff.length() <= 2.7 and forward.dot(diff.normalized()) > 0.15:
            var damage := 1 + damage_bonus + supports
            if rng.randf()*100.0 < float(bonuses.crit):
                damage *= 2
            var health := int(enemy.get_meta("hp")) - damage
            enemy.set_meta("hp", health)
            if is_instance_valid(knight_actor):
                knight_actor.connected = true
                _greatsword_impact(enemy, diff.normalized(), health > 0)
            if health <= 0:
                _spawn_gold(enemy.position)
                hp = mini(max_hp,hp+int(bonuses.on_kill))
                if rng.randf() < Loot.DROP_CHANCE:
                    _drop_gear(enemy.position,Loot.roll(rng,level))
                enemies.erase(enemy)
                enemy.queue_free()
                kills += 1
                if in_outskirts and quest_stage == 1:
                    quest_kills = mini(5,quest_kills+1)
                    _update_quest_hint()
                xp += 25
                if xp >= level * 100:
                    xp -= level * 100
                    level += 1
                    passive_points += 1
                _save_characters()
                _update_hud()

# Local feedback only. Never displace the collision body or delay the next hit.
func _greatsword_impact(enemy: CharacterBody3D, away: Vector3, survives: bool) -> void:
    if survives:
        var body := enemy.get_child(0) as MeshInstance3D
        if body:
            var flinch := body.create_tween()
            flinch.tween_property(body, "position", Vector3.UP*0.66 + away*0.19, 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
            flinch.tween_property(body, "position", Vector3.UP*0.7, 0.145).set_trans(Tween.TRANS_SINE)
    var burst := MeshInstance3D.new()
    var sparks := ImmediateMesh.new()
    var frost := StandardMaterial3D.new()
    frost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    frost.vertex_color_use_as_albedo = true
    frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    frost.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    frost.cull_mode = BaseMaterial3D.CULL_DISABLED
    sparks.surface_begin(Mesh.PRIMITIVE_TRIANGLES, frost)
    for i in 11:
        var angle := i*2.4
        var ray := (Vector3(cos(angle), 0.36 + 0.45*sin(3*angle), sin(angle)) + away*0.45).normalized()
        var width := ray.cross(Vector3.UP).normalized()*0.034
        sparks.surface_set_color(Color(0.86,0.97,1))
        sparks.surface_add_vertex(-width)
        sparks.surface_add_vertex(width)
        sparks.surface_set_color(Color(0.18,0.65,1,0))
        sparks.surface_add_vertex(ray*(0.42+0.13*(i%4)))
    sparks.surface_end()
    burst.mesh = sparks
    add_child(burst)
    burst.position = enemy.position + Vector3.UP*0.86 - away*0.29
    burst.scale = Vector3.ONE*0.34
    var fade := burst.create_tween().set_parallel()
    fade.tween_property(burst,"scale",Vector3.ONE*1.35,0.135).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    fade.tween_property(frost,"albedo_color:a",0.0,0.135)
    fade.chain().tween_callback(burst.queue_free)
