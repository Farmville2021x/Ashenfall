extends Node3D

const MODEL := preload("res://Forsaken.glb")
const SLOTS := ["Cuirass", "MantleR", "MantleL", "Belt", "Tassets", "Gauntlets", "Greaves", "Shroud", "Tabard", "Greatsword"]
var rig: Skeleton3D
var joints := {}
var combat := false
var stride := 0.0
var gait := 0.0
var elapsed := 0.0
var swing := 0.0

func _ready() -> void:
 name = "Dreadknight"
 var model := MODEL.instantiate()
 add_child(model)
 rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
 for i in range(rig.get_bone_count()):
  joints[rig.get_bone_name(i)] = i
 for eye in [-1.0, 1.0]:
  var socket := BoneAttachment3D.new()
  rig.add_child(socket)
  socket.bone_name = "Head"
  var light := OmniLight3D.new()
  socket.add_child(light)
  light.position = Vector3(eye * 0.037, 0.159, 0.112)
  light.light_color = Color("#479cff")
  light.light_energy = 0.42
  light.omni_range = 0.094

func show_slot(slot: String, enabled: bool) -> void:
 if slot in SLOTS:
  var piece := rig.find_child(slot, true, false) as MeshInstance3D
  if piece:
   piece.visible = enabled

func show_gear(enabled: bool) -> void:
 for slot in SLOTS:
  show_slot(slot, enabled)

func _pose(joint: String, x: float, y := 0.0, z := 0.0) -> void:
 rig.set_bone_pose_rotation(joints[joint], Quaternion.from_euler(Vector3(x, y, z)))

func _process(delta: float) -> void:
 elapsed += delta
 var speed := 0.0
 if combat:
  speed = clampf((get_parent() as CharacterBody3D).velocity.length() / 7.5, 0, 1)
 gait = move_toward(gait, speed, 7.0 * delta)
 # Faster foot cadence matches the player's 7.5 units/sec run speed.
 stride += delta * (19.0 + 2.0 * maxf(0.0, speed - 1.0)) * gait
 swing = maxf(0.0, swing - delta)
 var breath := sin(elapsed * 1.65)
 var t := 1.0 - swing / 0.38
 var slash := sin(PI*t)
 _pose("Chest", 0.014*breath + 0.09*gait, -0.07 + 0.13*gait*sin(stride) + slash*(t-0.43)*2.3)
 _pose("Head", 0.045 + 0.021*breath, 0.08 + 0.06*sin(elapsed*0.69))
 for k in ["R", "L"]:
  var sign_side := 1.0 if k == "L" else -1.0
  var step := sin(stride)*sign_side*gait
  _pose("Thigh"+k, 0.62*step)
  _pose("Knee"+k, 0.83*maxf(0, -cos(stride)*sign_side)*gait)
  _pose("Foot"+k, -0.29*step)
  _pose("Arm"+k, -0.32*step - (slash*1.04 if k=="R" else 0.0), 0.0, sign_side*(0.035+0.014*breath))
  _pose("Elbow"+k, -0.1*gait - (0.26 if combat and k=="R" else 0.0))
 if combat:
  _pose("Blade", -1.03+slash*0.57, -0.34+slash*(t-0.4)*3.4, -0.16)
