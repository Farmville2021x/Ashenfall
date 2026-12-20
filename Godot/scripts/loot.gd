extends RefCounted

const DROP_CHANCE := 0.40
const TINT := {"Common": Color("#ede7da"), "Magic": Color("#82acff"), "Rare": Color("#ffdb68")}
const BASES := {
    "Helmet": ["Iron Helm", 5], "Chest": ["Plate Cuirass", 10],
    "Gloves": ["Iron Grips", 3], "Boots": ["Marching Boots", 4],
    "Weapon": ["Greatsword", 0]
}
# Maximum sockets follow PoE-style equipment classes. Jewelry never has sockets.
const SOCKET_CAPS := {"Chest": 6, "Helmet": 4, "Gloves": 4, "Boots": 4,
    "Offhand": 3, "Belt": 0, "Amulet": 0, "Ring 1": 0, "Ring 2": 0}

static func max_sockets(slot: String, item: Dictionary = {}) -> int:
    if slot == "Weapon":
        # Existing Greatsword drops are two-handed. Future one-handers use 3.
        return 3 if bool(item.get("one_handed", false)) or str(item.get("handedness", "two_handed")) == "one_handed" else 6
    return int(SOCKET_CAPS.get(slot, 0))

const PREFIX := ["life", "armor", "flask", "on_kill", "damage"]
const SUFFIX := ["speed", "dodge", "crit", "haste", "gold"]
const MODS := {
    "life": [5,20,"+%d maximum life"],
    "armor": [3,12,"+%d armor"],
    "flask": [3,12,"+%d life from flasks"],
    "on_kill": [1,4,"+%d life on kill"],
    "damage": [1,2,"+%d attack damage"],
    "speed": [3,9,"+%d%% movement speed"],
    "dodge": [2,6,"%d%% chance to dodge"],
    "crit": [3,10,"%d%% chance to deal double damage"],
    "haste": [4,10,"+%d%% attack speed"],
    "gold": [10,30,"+%d%% gold found"]
}

static func roll(rng: RandomNumberGenerator, level: int) -> Dictionary:
    var slot: String = BASES.keys()[rng.randi_range(0, BASES.size()-1)]
    var chance := rng.randf()
    var rarity := "Common" if chance < 0.60 else ("Magic" if chance < 0.90 else "Rare")
    var count := 0
    if rarity == "Magic":
        count = rng.randi_range(1,2)
    elif rarity == "Rare":
        count = rng.randi_range(3,8)
    var prefixes := rng.randi_range(maxi(0,count-4),mini(4,count))
    if count == 2:
        prefixes = 1
    var affixes := {}
    for group in range(2):
        var pool := PREFIX.duplicate() if group == 0 else SUFFIX.duplicate()
        var amount := prefixes if group == 0 else count-prefixes
        for i in range(amount):
            var key: String = pool.pop_at(rng.randi_range(0,pool.size()-1))
            affixes[key] = rng.randi_range(MODS[key][0],MODS[key][1])
    var sockets := []
    var gems := []
    var links := []
    var cap := max_sockets(slot, {"handedness": "two_handed" if slot == "Weapon" else ""})
    var n := rng.randi_range(2, cap) if cap >= 2 else cap
    for i in range(n):
        sockets.append(["red","green","blue"][rng.randi_range(0,2)])
        gems.append(-1)
        if i > 0:
            links.append(rng.randf() < 0.60)
    if not links.is_empty() and not links.has(true):
        links[rng.randi_range(0,n-2)] = true
    return {
        "slot":slot, "name":BASES[slot][0], "rarity":rarity, "affixes":affixes,
        "armor":0 if slot == "Weapon" else int(BASES[slot][1])+level-1,
        "power":1 if slot == "Weapon" else 0,
        "sockets":sockets, "links":links, "gems":gems
    }

# links[i] connects sockets i and i+1. Starter gear predates explicit links.
static func linked(item: Dictionary, i: int) -> bool:
    return not item.has("links") or bool(item.links[i])

static func support_count(item: Dictionary, index: int) -> int:
    var start := index
    var end := index
    while start > 0 and linked(item,start-1):
        start -= 1
    while end+1 < item.gems.size() and linked(item,end):
        end += 1
    var count := 0
    for i in range(start,end+1):
        if int(item.gems[i]) >= 3:
            count += 1
    return count

static func layout(item: Dictionary) -> String:
    var result := ""
    for i in range(item.sockets.size()):
        if i > 0:
            result += " — " if linked(item,i-1) else "    /    "
        result += str(item.sockets[i]).left(1).to_upper()
    return result

static func stats(equipment: Dictionary) -> Dictionary:
    var totals := {}
    for key in MODS:
        totals[key] = 0
    for item in equipment.values():
        totals.armor += int(item.get("armor",0))
        totals.damage += int(item.get("power",0))
        for key in item.get("affixes",{}):
            totals[key] += int(item.affixes[key])
    return totals
