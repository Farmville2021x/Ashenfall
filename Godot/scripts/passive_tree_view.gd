extends Control

var owner_game: Node3D

func _draw() -> void:
 if owner_game == null or owner_game.active_slot < 0:
  return
 var center: Vector2 = size * 0.5 + owner_game.tree_offset
 var zoom: float = owner_game.tree_zoom
 for edge in owner_game.tree_edges:
  var a: Dictionary = owner_game.tree_nodes[int(edge[0])]
  var b: Dictionary = owner_game.tree_nodes[int(edge[1])]
  var ap: Vector2 = center + Vector2(float(a["pos"][0]), float(a["pos"][1])) * zoom
  var bp: Vector2 = center + Vector2(float(b["pos"][0]), float(b["pos"][1])) * zoom
  var lit: bool = owner_game.allocated.has(int(edge[0])) and owner_game.allocated.has(int(edge[1]))
  draw_line(ap, bp, Color("#bc8b4d") if lit else Color("#34404c"), clampf(zoom * 4.0, 1.0, 2.0))
 for node in owner_game.tree_nodes:
  var id := int(node["id"])
  var pos: Vector2 = center + Vector2(float(node["pos"][0]), float(node["pos"][1])) * zoom
  if pos.x < -30 or pos.y < -30 or pos.x > size.x + 30 or pos.y > size.y + 30:
   continue
  var tier := str(node["tier"])
  var radius := (11.0 if tier == "keystone" else (8.0 if tier == "notable" else 5.0)) * maxf(0.16, zoom)
  var color := Color("#cc9b56") if owner_game.allocated.has(id) else Color("#6e8293")
  if id == owner_game._start_node():
   color = Color("#e8e1ad")
   radius = minf(13.0, 22.0 * zoom)
  elif tier == "keystone":
   color = Color("#a45a87") if not owner_game.allocated.has(id) else Color("#e2a1c6")
  if tier == "notable" and zoom >= 0.35:
   draw_circle(pos, radius + 2.0 * zoom, Color("#ad8a58"))
   draw_circle(pos, radius, Color("#101724"))
   radius *= 0.65
  draw_circle(pos, radius, color)
  if tier == "keystone" and zoom >= 0.4:
   draw_arc(pos, radius + minf(3.0, 5.0 * zoom), 0, TAU, 16, Color("#a875a0"), 1.5)

func _gui_input(event: InputEvent) -> void:
 if owner_game == null:
  return
 if event is InputEventMouseButton:
  if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
   var old_zoom: float = owner_game.tree_zoom
   var factor := 1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12
   var extent: float = owner_game.WebLayout.EXTENT
   var fit := minf(size.x, size.y) / (2.1 * extent)
   var zoom := clampf(old_zoom * factor, minf(fit, 0.3), 2.3)
   var cursor: Vector2 = event.position - size * 0.5
   owner_game.tree_offset = cursor - (cursor - owner_game.tree_offset) * (zoom / old_zoom)
   if zoom <= fit:
    owner_game.tree_offset = Vector2.ZERO
   owner_game.tree_zoom = zoom
   queue_redraw()
   accept_event()
  elif event.button_index == MOUSE_BUTTON_RIGHT:
   owner_game.tree_dragging = event.pressed
   owner_game.tree_last_mouse = event.position
   accept_event()
  elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
   var center: Vector2 = size * 0.5 + owner_game.tree_offset
   var closest := -1
   var best := 18.0
   for node in owner_game.tree_nodes:
    var pos: Vector2 = center + Vector2(float(node["pos"][0]), float(node["pos"][1])) * owner_game.tree_zoom
    var distance: float = pos.distance_to(event.position)
    if distance < best:
     best = distance
     closest = int(node["id"])
   if closest >= 0:
    owner_game._allocate_passive(closest)
   accept_event()
 elif event is InputEventMouseMotion and owner_game.tree_dragging:
  owner_game.tree_offset += event.position - owner_game.tree_last_mouse
  owner_game.tree_last_mouse = event.position
  queue_redraw()
  accept_event()
