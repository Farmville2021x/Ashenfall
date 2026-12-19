extends Control

const FRAME := preload("res://ui/frame.svg")
const ART := preload("res://ui/reliquary.webp")
const GEMS := preload("res://ui/gems.svg")
const INK := Color("#28190e")
const GOLD := Color("#efcd90")
const COLORS := {"red": Color("#ff5040"), "blue": Color("#51afff"), "green": Color("#48ed91")}
# Coordinates in the painted equipment plate, relative to its top left.
const SLOTS := {
    "Weapon": Rect2(54,22,113,190), "Offhand": Rect2(481,22,113,190),
    "Helmet": Rect2(267,8,115,89), "Chest": Rect2(267,101,115,158),
    "Gloves": Rect2(139,214,117,102), "Boots": Rect2(392,214,117,102),
    "Belt": Rect2(264,263,120,53), "Amulet": Rect2(394,89,54,53),
    "Ring 1": Rect2(195,147,59,61), "Ring 2": Rect2(394,147,59,61)
}
const ORIGIN := Vector2(6,66)
const GRID := Vector2(18,510)
const CLOSE := Rect2(604,11,44,44)
var game
var serif := SystemFont.new()
var pointer := Vector2(-1,-1)
var sockets: Array[Dictionary] = []
var message := ""

func _ready() -> void:
    size = Vector2(660,812)
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    serif.font_names = PackedStringArray(["Georgia","Times New Roman","DejaVu Serif"])
    get_parent().resized.connect(_fit)
    mouse_exited.connect(func() -> void:
        pointer = Vector2(-1,-1)
        queue_redraw())
    _fit()
    for slot in SLOTS:
        var item: Dictionary = game.equipment.get(slot, {})
        var rect: Rect2 = SLOTS[slot]
        var colors: Array = item.get("sockets", [])
        for i in range(colors.size()):
            var p := rect.position + ORIGIN + Vector2(18, rect.size.y * 0.5 + (i - (colors.size()-1)*0.5)*35)
            sockets.append({"p":p, "slot":slot, "index":i, "color":colors[i]})

func _fit() -> void:
    var viewport_size: Vector2 = get_parent().size
    var ratio := minf(viewport_size.y / size.y, viewport_size.x / size.x)
    scale = Vector2.ONE * ratio
    position = Vector2(viewport_size.x - size.x * ratio, (viewport_size.y - size.y * ratio)*0.5)

func _cell() -> int:
    if not Rect2(GRID, Vector2(624,260)).has_point(pointer):
        return -1
    var tile := Vector2i((pointer - GRID)/52.0)
    return tile.y * 12 + tile.x

func _gui_input(event: InputEvent) -> void:
    if not event is InputEventMouse:
        return
    pointer = event.position
    queue_redraw()
    if not event is InputEventMouseButton or not event.pressed:
        return
    accept_event()
    message = ""
    if event.button_index == MOUSE_BUTTON_RIGHT:
        game.selected_gem = -1
    elif event.button_index == MOUSE_BUTTON_LEFT:
        if CLOSE.has_point(pointer):
            game._close_inventory()
            return
        for socket in sockets:
            if pointer.distance_to(socket.p) <= 17:
                message = game._click_socket(socket.slot, socket.index)
                return
        var cell := _cell()
        game.selected_gem = cell if cell >= 0 and cell < game.gem_bag.size() and game.selected_gem != cell else -1

func _gem(id: int, at: Vector2, width: float) -> void:
    draw_texture_rect_region(GEMS, Rect2(at - Vector2.ONE*width/2, Vector2.ONE*width), Rect2(id*104,0,104,104))

func _draw() -> void:
    draw_texture_rect(FRAME, Rect2(Vector2.ZERO,size), false)
    draw_texture_rect(ART, Rect2(ORIGIN, Vector2(648,432)), false)
    draw_string(serif, Vector2(193,42), "INVENTORY", HORIZONTAL_ALIGNMENT_CENTER,274,26,INK)
    draw_string(serif, Vector2(16,40), "I", HORIZONTAL_ALIGNMENT_CENTER,36,20,GOLD)
    if CLOSE.has_point(pointer):
        draw_circle(Vector2(626,33),18,Color(1,0.6,0.2,0.25))
    var title := ""
    var detail := ""
    var tint := GOLD
    var selected: int = game.selected_gem
    var current := int(game.gem_bag[selected]) if selected >= 0 else -1
    for slot in SLOTS:
        var rect: Rect2 = SLOTS[slot]
        rect.position += ORIGIN
        var item: Dictionary = game.equipment.get(slot,{})
        if item.is_empty() and slot in ["Weapon","Chest","Helmet","Gloves","Boots"]:
            draw_rect(rect.grow(-4), Color("#090808"))
        if rect.has_point(pointer):
            draw_rect(rect, GOLD, false, 1.5)
            title = item.get("name",slot)
            detail = slot if not item.is_empty() else "Empty slot"
    for i in range(5):
        var flask := Rect2(ORIGIN + Vector2(190+54*i,327),Vector2(54,90))
        var charges := int(game.potion_charges[i])
        if charges == 0:
            draw_rect(flask,Color("#080708cf"))
        for n in range(3):
            draw_circle(flask.position+Vector2(17+n*10,90),3.5,GOLD if charges > n else Color("#542e22"))
        if flask.has_point(pointer):
            draw_rect(flask,GOLD,false,1.5)
            title = "Life Flask  %d" % (i+1)
            detail = "%d / 3 charges" % charges
    for i in range(1,sockets.size()):
        var a := sockets[i-1]
        var b := sockets[i]
        if a.slot == b.slot:
            draw_line(a.p,b.p,INK,8)
            draw_line(a.p,b.p,GOLD,4)
    for socket in sockets:
        var p: Vector2 = socket.p
        var color: Color = COLORS[socket.color]
        var gem := int(game.equipment[socket.slot].gems[socket.index])
        var hover := pointer.distance_to(p) <= 17
        var matches: bool = gem < 0 and current >= 0 and game.GEM_COLORS[current] == socket.color
        if matches or hover:
            draw_circle(p,18,GOLD,true,-1,true)
        draw_circle(p,16,INK,true,-1,true)
        draw_arc(p,15,0,TAU,40,Color("#aa8154"),1.3,true)
        draw_arc(p,15,3.25,5.7,16,GOLD,1.5,true)
        draw_circle(p,14,color.darkened(0.45),true,-1,true)
        draw_arc(p,12.5,2.7,5.9,24,color,3,true)
        draw_circle(p,10.5,Color("#100d0c"),true,-1,true)
        draw_arc(p,10,0.35,2.45,14,color.darkened(0.18),1.3,true)
        draw_arc(p,13,3.65,4.4,10,color.lightened(0.7),1.6,true)
        if gem >= 0:
            _gem(gem,p,25)
        elif matches:
            draw_circle(p,9,Color(color,0.55))
        if hover:
            title = game.GEM_NAMES[gem] if gem >= 0 else str(socket.color).capitalize()+" socket"
            detail = "Click to remove" if gem >= 0 else ("Click to insert" if matches else "Select a matching gem")
            tint = color
    var cell := _cell()
    for i in range(mini(60,game.gem_bag.size())):
        var id := int(game.gem_bag[i])
        var rect := Rect2(GRID + Vector2(i%12,floori(i/12.0))*52,Vector2(52,52))
        draw_rect(rect.grow(-1),Color("#171525"))
        _gem(id,rect.get_center(),47)
        if i == selected or cell == i:
            draw_rect(rect.grow(-1),GOLD,false,2)
        if cell == i:
            title = game.GEM_NAMES[id]
            detail = str(game.GEM_COLORS[id]).capitalize() + (" skill gem" if id < 3 else " support gem")
            tint = COLORS[game.GEM_COLORS[id]]
    var hint := "Select a gem    •    Click a filled socket to remove it"
    if current >= 0:
        hint = game.GEM_NAMES[current] + "    •    Choose a lit socket    •    RMB cancels"
    if not message.is_empty():
        hint = message
    draw_string(ThemeDB.fallback_font,Vector2(10,798),hint,HORIZONTAL_ALIGNMENT_CENTER,640,17,GOLD)
    if not title.is_empty():
        var tip := Vector2(-308,clampf(pointer.y-45,8,710))
        if position.x < 308*scale.x:
            tip.x = 8 if pointer.x > 330 else 352
        var box := Rect2(tip,Vector2(300,86))
        draw_rect(box,Color("#0c0a09fa"))
        draw_rect(box,GOLD,false,2)
        draw_rect(box.grow(-5),Color("#624729"),false,1)
        draw_string(serif,tip+Vector2(6,36),title,HORIZONTAL_ALIGNMENT_CENTER,288,21,tint)
        draw_string(ThemeDB.fallback_font,tip+Vector2(6,64),detail,HORIZONTAL_ALIGNMENT_CENTER,288,17,Color.WHITE)
