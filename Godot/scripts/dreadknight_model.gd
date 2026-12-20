extends Node3D

const MODEL := preload("res://Forsaken.glb")
const SLOTS := ["Cuirass", "MantleR", "MantleL", "Belt", "Tassets", "Gauntlets", "Greaves", "Shroud", "Tabard", "Greatsword"]
var rig: Skeleton3D
var joints := {}
var combat := false
var stride := 0.0
var gait := 0.0
var elapsed := 0.0
const CONTACT := 0.48
var attack_phase := 1.0
var shroud: MeshInstance3D
static var cloth: ArrayMesh
var drift := Vector2.ZERO
var inertia := Vector2.ZERO
var clearance := 0.0
var last_yaw := 0.0
var locomotion_speed := 0.0
var footfall := 0.0
var turn_lean := 0.0
var previous_facing := 0.0
var previous_speed := 0.0
var body_pitch := 0.0
var shoulder_sway := 0.0

func _ready() -> void:
 name = "Dreadknight"
 var model := MODEL.instantiate()
 add_child(model)
 rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
 for i in range(rig.get_bone_count()):
  joints[rig.get_bone_name(i)] = i
 shroud = rig.find_child("Shroud", true, false) as MeshInstance3D
 if shroud:
  if cloth == null:
   cloth = _build_cloth()
  shroud.mesh = cloth
  shroud.extra_cull_margin = 1.5
 last_yaw = global_rotation.y
 previous_facing = global_rotation.y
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

# Keep the imported velvet, stitching and clasp on the same deformation field.
# Bake once, then drive only the per-instance weights each frame.
func _build_cloth() -> ArrayMesh:
 var mesh := ArrayMesh.new()
 mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
 for channel in ["Trail", "Turn", "FoldA", "FoldB", "Legs"]:
  mesh.add_blend_shape(channel)
 var chest: int = joints.Chest
 var pelvis: int = joints.Pelvis
 for bind in shroud.skin.get_bind_count():
  match shroud.skin.get_bind_name(bind):
   &"Chest": chest = bind
   &"Pelvis": pelvis = bind
 for surface in shroud.mesh.get_surface_count():
  var arrays := shroud.mesh.surface_get_arrays(surface)
  var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
  var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
  var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
  var offsets := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
  for i in vertices.size():
   var p := vertices[i]
   var pin := smoothstep(1.31, 2.0, p.y)
   bones[i*4] = chest
   bones[i*4+1] = pelvis
   weights[i*4] = pin
   weights[i*4+1] = 1.0-pin
   var drop := clampf((2.02-p.y)/1.9, 0.0, 1.0)
   var phase := 8.0*drop + 5.0*p.x
   offsets[0].append(Vector3(0, 0.26*drop, -0.85)*drop)
   offsets[1].append(Vector3(0.38, 0, 0.21*p.x)*drop*drop)
   offsets[2].append(Vector3(0.036, 0.022, 0.066)*drop*sin(phase))
   offsets[3].append(Vector3(0.036, 0.022, 0.066)*drop*cos(phase))
   offsets[4].append(Vector3(0, 0.12*drop, -1.0)*(1.0-smoothstep(0.83, 1.53, p.y)))
  arrays[Mesh.ARRAY_BONES] = bones
  arrays[Mesh.ARRAY_WEIGHTS] = weights
  var shapes: Array[Array] = []
  for offset in offsets:
   var shape := []
   shape.resize(Mesh.ARRAY_MAX)
   shape[Mesh.ARRAY_VERTEX] = offset
   if arrays[Mesh.ARRAY_NORMAL] != null:
    var normals := PackedVector3Array()
    normals.resize(vertices.size())
    shape[Mesh.ARRAY_NORMAL] = normals
   if arrays[Mesh.ARRAY_TANGENT] != null:
    var tangents := PackedFloat32Array()
    tangents.resize(vertices.size()*4)
    shape[Mesh.ARRAY_TANGENT] = tangents
   shapes.append(shape)
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
  mesh.surface_set_material(surface, shroud.mesh.surface_get_material(surface))
 return mesh

func _drape(delta: float, speed: float, twist: float) -> void:
 if not shroud or not shroud.visible:
  return
 var yaw := global_rotation.y
 var turn := angle_difference(last_yaw, yaw)
 last_yaw = yaw
 inertia.x += clampf(turn*5.0, -7.0, 7.0)
 var target := Vector2(twist + 0.14*gait*sin(stride), speed*0.76 + absf(twist)*0.28)
 var remaining := minf(delta, 0.1)
 while remaining > 0.0:
  var dt := minf(remaining, 0.008)
  inertia += ((target-drift)*105.0 - inertia*15.0)*dt
  drift += inertia*dt
  remaining -= dt
 var trail := clampf(drift.y, 0, 1)
 var sway := clampf(drift.x, -1, 1)
 var flutter := 0.09 + 0.8*trail
 var wave := elapsed*3.0 + stride*0.63
 # Rear envelope of the greaves. Push out immediately, settle back gradually.
 var rear := 0.0
 for joint in ["KneeR", "KneeL", "FootR", "FootL"]:
  rear = maxf(rear, -rig.get_bone_global_pose(joints[joint]).origin.z)
 var needed := rear + 0.06*flutter + 0.14*absf(sway) - 0.07 - 0.5*trail
 clearance = maxf(needed, move_toward(clearance, 0.0, 2.8*delta))
 shroud.set_blend_shape_value(0, trail)
 shroud.set_blend_shape_value(1, sway)
 shroud.set_blend_shape_value(2, flutter*cos(wave))
 shroud.set_blend_shape_value(3, -flutter*sin(wave))
 shroud.set_blend_shape_value(4, clearance)

func _process(delta: float) -> void:
 elapsed += delta
 var speed := 0.0
 if combat and get_parent() is CharacterBody3D:
  speed = clampf((get_parent() as CharacterBody3D).velocity.length() / 7.5, 0.0, 1.4)
 # Smooth changes in stride length and cadence so starts and stops have weight.
 locomotion_speed = move_toward(locomotion_speed, speed, (4.8 if speed > locomotion_speed else 7.5)*delta)
 gait = smoothstep(0.04, 0.65, locomotion_speed)
 # Cadence tracks travel speed; no in-place stepping while stopping.
 stride += delta * 8.5 * locomotion_speed
 var yaw := global_rotation.y
 var yaw_rate := angle_difference(previous_facing,yaw)/maxf(delta,0.001)
 previous_facing = yaw
 turn_lean = lerpf(turn_lean,clampf(yaw_rate*0.055,-0.17,0.17),1.0-exp(-9.0*delta))
 var braking := clampf((previous_speed-speed)*0.32,-0.045,0.045)
 previous_speed = lerpf(previous_speed,speed,1.0-exp(-7.0*delta))
 body_pitch = lerpf(body_pitch,braking + 0.055*gait,1.0-exp(-7.0*delta))
 shoulder_sway = lerpf(shoulder_sway,sin(stride)*gait,1.0-exp(-11.0*delta))
 footfall = lerpf(footfall,absf(sin(stride))*gait,1.0-exp(-13.0*delta))
 # Remove the vertical root bounce that made the entire character bob.
 position.y = lerpf(position.y,0.0,1.0-exp(-12.0*delta))
 var breath := sin(elapsed * 1.65)
 # Load the right shoulder, cut diagonally through center, then recover.
 var t := attack_phase
 var load_up := smoothstep(0.0, 0.29, t)
 var cut := smoothstep(0.29, 0.67, t)
 var recover := smoothstep(0.67, 1.0, t)
 var wind := load_up-cut
 var through := cut-recover
 var reach := smoothstep(0.25, CONTACT, t)-smoothstep(CONTACT, 0.82, t)
 var twist := -0.52*wind + 0.67*through
 # Hips drive the stride; shoulders counter-rotate instead of riding as a rigid block.
 _pose("Pelvis", -0.2*body_pitch, -0.075*shoulder_sway, -0.018*gait*sin(stride) + 0.22*turn_lean)
 _pose("Chest", 0.014*breath + body_pitch + 0.16*reach, -0.07 + 0.11*shoulder_sway + twist, 0.035*shoulder_sway + turn_lean)
 _pose("Head", 0.045 + 0.012*breath - 0.45*body_pitch, 0.08 + 0.02*sin(elapsed*0.69) - 0.74*twist - 0.06*shoulder_sway, -0.025*shoulder_sway - 0.55*turn_lean)
 for k in ["R", "L"]:
  var side := 1.0 if k == "L" else -1.0
  var cycle := stride + (PI if k == "L" else 0.0)
  var step := sin(cycle)*gait
  var swing := maxf(0.0,cos(cycle))*gait
  var bend := 0.08*gait + 0.52*swing
  # The planted foot straightens; the lifted foot clears the ground.
  _pose("Thigh"+k, 0.44*step - 0.12*bend + 0.04*gait)
  _pose("Knee"+k, bend)
  _pose("Foot"+k, -0.24*step - 0.34*bend - 0.04*gait)
  var lift := 0.97*wind + 0.56*through + 0.44*reach if k=="R" else 0.29*wind - 0.21*through
  var sweep := -0.28*wind + 0.72*through + 0.32*reach if k=="R" else 0.0
  _pose("Arm"+k, -0.25*step-lift, sweep + side*0.04*gait, side*(0.075+0.025*breath+0.18*wind) - 0.025*shoulder_sway)
  _pose("Elbow"+k, -0.16*gait - 0.07*maxf(0.0,step) - (0.26+0.50*wind-0.21*reach if combat and k=="R" else 0.0))
 if combat:
  var guard := Quaternion.from_euler(Vector3(-1.03, -0.34, -0.16))
  var direction := Quaternion.from_euler(Vector3(-2.18+0.97*cut+0.31*reach+0.95*recover, -1.07+2.58*cut+0.13*reach, -0.12))
  var hand := rig.get_bone_global_pose(joints.HandR).basis.get_rotation_quaternion()
  rig.set_bone_pose_rotation(joints.Blade, guard.slerp(hand.inverse()*direction, wind+through))
 _drape(delta, speed, twist)
