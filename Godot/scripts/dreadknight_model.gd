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
var last_position := Vector3.ZERO
var turn_lean := 0.0
var previous_facing := 0.0
var previous_speed := 0.0
var body_pitch := 0.0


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
 last_position = global_position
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
 clearance = maxf(needed, move_toward(clearance, 0.0, lerpf(2.8,0.58,gait)*delta))
 shroud.set_blend_shape_value(0, trail)
 shroud.set_blend_shape_value(1, sway)
 shroud.set_blend_shape_value(2, flutter*cos(wave))
 shroud.set_blend_shape_value(3, -flutter*sin(wave))
 shroud.set_blend_shape_value(4, clearance)

# One full right-to-right stride in unscaled rig units.
const STRIDE_LENGTH := 5.5
const STANCE := 0.20
# Phase, forward offset, heel lift and pitch. The heel folds behind the
# thigh before the shin swings through beneath a still-flexed knee.
const BOOT := [
 Vector4(0.0, 0.405, 0.009, -0.075),
 Vector4(0.045, 0.1575, 0.0, 0.0),
 Vector4(0.125, -0.2825, 0.0, 0.0),
 Vector4(STANCE, -0.695, 0.131, 0.57),
 Vector4(0.315, -0.837, 0.44, 0.98),
 Vector4(0.435, -0.69, 0.525, 1.08),
 Vector4(0.59, -0.26, 0.36, 0.71),
 Vector4(0.74, 0.265, 0.215, 0.29),
 Vector4(0.90, 0.62, 0.097, -0.09),
 Vector4(1.0, 0.405, 0.009, -0.075)
]

func _boot_path(phase: float) -> Vector3:
 for i in range(1, BOOT.size()):
  var a: Vector4 = BOOT[i-1]
  var b: Vector4 = BOOT[i]
  if phase <= b.x:
   var u := (phase-a.x)/(b.x-a.x)
   var v := smoothstep(0.0, 1.0, u)
   var z := lerpf(a.y, b.y, v)
   if phase <= STANCE:
    z = BOOT[0].y - phase*STRIDE_LENGTH
   else:
    # Hermite tangents match ground speed across contact and toe-off.
    var before: Vector4 = BOOT[i-2]
    var after: Vector4 = BOOT[(i+1)%BOOT.size()]
    var out_rate := -STRIDE_LENGTH if i == 4 else (b.y-before.y)/(b.x-before.x)
    var in_rate := -STRIDE_LENGTH if i == BOOT.size()-1 else (after.y-a.y)/(after.x-a.x)
    z += u*(1.0-u)*(b.x-a.x)*((1.0-u)*out_rate-u*in_rate)
   # Shared slopes avoid a tiny stop at every swing key.
   var prev: Vector4 = BOOT[i-2] if i>1 else BOOT[-2]-Vector4(1,0,0,0)
   var next: Vector4 = BOOT[i+1] if i+1<BOOT.size() else BOOT[1]+Vector4(1,0,0,0)
   var from_slope := (b-prev)/(b.x-prev.x)
   var to_slope := (next-a)/(next.x-a.x)
   if i == 1:
    to_slope = Vector4.ZERO
   elif i == 3:
    from_slope = Vector4.ZERO
   var pose := a.lerp(b,v) + ((1.0-u)*from_slope-u*to_slope)*(u*(1.0-u)*(b.x-a.x))
   if i == 2:
    return Vector3(z,0,0)
   var sole := maxf(0.27*sin(pose.w),-0.125*sin(pose.w)) - 0.19*(1.0-cos(pose.w))
   return Vector3(z,maxf(sole,pose.z),pose.w)
 return Vector3.ZERO

# Solve each chain in skeleton space so rotating the hips doesn't drag a boot.
func _leg(k: String, side: float, phase: float) -> void:
 var thigh: int = joints["Thigh"+k]
 var knee: int = joints["Knee"+k]
 var ankle: int = joints["Foot"+k]
 var upper := rig.get_bone_rest(knee).origin
 var lower := rig.get_bone_rest(ankle).origin
 var hip := rig.get_bone_global_pose(thigh).origin
 var path := _boot_path(phase)*gait
 var goal := rig.get_bone_global_rest(ankle).origin + Vector3(-side*0.115*gait,path.y,path.x)
 var axis := (goal-hip).normalized()
 var distance := clampf(hip.distance_to(goal),0.1,upper.length()+lower.length()-0.0001)
 var along := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.0*distance)
 var pole := Vector3(side*0.16,0,1).slide(axis).normalized()
 var shin_start := axis*along + pole*sqrt(maxf(0,upper.length_squared()-along*along))
 var femur := Quaternion(upper.normalized(),shin_start.normalized())
 var shin := Quaternion(lower.normalized(),(axis*distance-shin_start).normalized())
 var pelvis := rig.get_bone_global_pose(joints.Pelvis).basis.get_rotation_quaternion()
 rig.set_bone_pose_rotation(thigh,pelvis.inverse()*femur)
 rig.set_bone_pose_rotation(knee,femur.inverse()*shin)
 rig.set_bone_pose_rotation(ankle,shin.inverse()*Quaternion(Vector3.RIGHT,path.z))

func _physics_process(delta: float) -> void:
 elapsed += delta
 var speed := 0.0
 if combat:
  var travel := global_position-last_position
  last_position = global_position
  travel.y = 0
  var meters := travel.length()
  if meters < 2.0 and delta > 0.0:
   speed = clampf(meters/(7.5*delta),0.0,1.4)
   stride += TAU*meters/(STRIDE_LENGTH*global_basis.z.length())
 gait = move_toward(gait, smoothstep(0.0,0.75,speed),delta*(12.0 if speed > 0 else 8.0))
 var yaw := global_rotation.y
 var yaw_rate := angle_difference(previous_facing,yaw)/maxf(delta,0.001)
 previous_facing = yaw
 turn_lean = lerpf(turn_lean,clampf(yaw_rate*0.055,-0.17,0.17),1.0-exp(-9.0*delta))
 var drive := clampf(speed-previous_speed,-0.6,0.6)
 previous_speed = lerpf(previous_speed,speed,1.0-exp(-10.0*delta))
 body_pitch = lerpf(body_pitch,(0.26+0.055*speed)*gait+0.09*drive*gait,1.0-exp(-14.0*delta))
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
 var weight := cos(stride-0.78)*gait
 var hips := 0.092*cos(stride+0.47)*gait
 var shoulders := -0.17*cos(stride+0.12)*gait
 # The rib cage yields on loading. The neck follows a little later.
 var load_step := sin(2.0*stride-0.48)*gait
 var follow := sin(2.0*stride-1.15)*gait
 var glance := -0.075*cos(stride-0.30)*gait
 var roll := cos(stride-0.52)*gait
 var bank := -turn_lean*gait
 var center := rig.get_bone_rest(joints.Pelvis).origin
 center.x -= 0.038*weight
 center.y -= (0.123+0.007*sin(2.0*stride))*gait
 rig.set_bone_pose_position(joints.Pelvis,center)
 _pose("Pelvis",0.27*body_pitch,hips,0.025*weight)
 _pose("Spine",0.43*body_pitch+0.012*load_step,0.45*(shoulders-hips),0.55*bank-0.023*weight)
 _pose("Chest",0.014*breath+0.30*body_pitch+0.028*load_step+0.16*reach,-0.07+0.55*(shoulders-hips)+twist,0.45*bank+0.065*roll)
 _pose("Head",0.045+0.012*breath-0.71*body_pitch-0.04*load_step+0.025*follow,0.08+0.02*sin(elapsed*0.69)-0.74*twist-shoulders+glance,-0.04*roll-0.75*bank)
 for k in ["R", "L"]:
  var side := 1.0 if k == "L" else -1.0
  var cycle := stride + (PI if k == "L" else 0.0)
  _leg(k,side,fposmod(cycle/TAU,1.0))
  var pump := cos(cycle+0.12)*gait
  var lift := 0.97*wind + 0.56*through + 0.44*reach if k=="R" else 0.29*wind - 0.21*through
  var sweep := -0.28*wind + 0.72*through + 0.32*reach if k=="R" else 0.0
  _pose("Arm"+k, (0.095 if k=="R" else 0.49)*pump-lift+(0.04 if k=="R" else 0.08)*gait, sweep + side*0.04*gait, side*(0.075+0.025*breath+0.18*wind) - 0.035*weight)
  _pose("Elbow"+k, -(0.47 if k=="R" else 0.88)*gait + (0.045 if k=="R" else 0.18)*pump - (0.26+0.50*wind-0.21*reach if combat and k=="R" else 0.0))
 if combat:
  var guard := Quaternion.from_euler(Vector3(-1.03, -0.34, -0.16))
  var direction := Quaternion.from_euler(Vector3(-2.18+0.97*cut+0.31*reach+0.95*recover, -1.07+2.58*cut+0.13*reach, -0.12))
  var hand := rig.get_bone_global_pose(joints.HandR).basis.get_rotation_quaternion()
  # Carry the blade outside the knee and let the wrist absorb the arm swing.
  var carry := Quaternion.from_euler(Vector3(-0.98+0.055*cos(stride-0.2),-0.49+0.07*sin(stride),-0.13))
  guard = guard.slerp(hand.inverse()*carry,gait)
  rig.set_bone_pose_rotation(joints.Blade, guard.slerp(hand.inverse()*direction, wind+through))
 _drape(delta, speed, twist)
