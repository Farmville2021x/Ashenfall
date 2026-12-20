extends Node3D

# The grip and separate hooked guard keep their original rig dimensions.
const BLADE_ROOT := Vector3(-0.520,1.0759,0.1696)
const BLADE_SCALE := Vector3(1.6,1.70,1.45)
static var greatsword_mesh: ArrayMesh
var weapon: MeshInstance3D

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
var connected := false
var brace := 0.0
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
var visual: Node3D
var turn_offset := 0.0
var carry_lag := 0.0
const Armor := preload("res://scripts/frost_plate.gd")


func _ready() -> void:
 name = "Dreadknight"
 var model := MODEL.instantiate()
 add_child(model)
 visual = model
 rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
 for i in range(rig.get_bone_count()):
  joints[rig.get_bone_name(i)] = i
 weapon = rig.find_child("Greatsword",true,false) as MeshInstance3D
 if weapon:
  if greatsword_mesh == null:
   greatsword_mesh = _forge_blade(weapon.mesh)
  weapon.mesh = greatsword_mesh
 var bindings := {"Cuirass":"Chest","MantleR":"ArmR","MantleL":"ArmL","Greatsword":"Blade"}
 for slot in bindings:
  var bone: String = bindings[slot]
  Armor.new().mount(rig,slot,bone)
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

# Scale the blade, its bevels and the inlaid runes together in bind space.
# Preserve skin weights, UVs and the original shared model.
func _forge_blade(source: Mesh) -> ArrayMesh:
 var result := ArrayMesh.new()
 for i in source.get_surface_count():
  var arrays := source.surface_get_arrays(i)
  var material := source.surface_get_material(i)
  if material.resource_name in ["BladeSteel","Edge","Frost"]:
   var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
   var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
   var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
   for j in vertices.size():
    vertices[j] = BLADE_ROOT + (vertices[j]-BLADE_ROOT)*BLADE_SCALE
    normals[j] = (normals[j]/BLADE_SCALE).normalized()
    var idx := j*4
    var tangent := (Vector3(tangents[idx],tangents[idx+1],tangents[idx+2])*BLADE_SCALE).normalized()
    tangents[idx] = tangent.x
    tangents[idx+1] = tangent.y
    tangents[idx+2] = tangent.z
   arrays[Mesh.ARRAY_VERTEX] = vertices
   arrays[Mesh.ARRAY_NORMAL] = normals
   arrays[Mesh.ARRAY_TANGENT] = tangents
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  result.surface_set_material(i,material)
 return result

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
 var yaw := visual.global_rotation.y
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
const STRIDE_LENGTH := 5.2
const STANCE := 0.263
# Phase, ankle travel, height and pitch. During stance the pivot rolls
# from the heel to the toes. The free ankle then folds up behind the knee.
const BOOT := [
 Vector4(0.0, 0.465, 0.0, -0.08),
 Vector4(0.045, 0.231, 0.0, 0.0),
 Vector4(0.135, -0.237, 0.0, 0.0),
 Vector4(STANCE, -0.671, 0.14, 0.84),
 Vector4(0.355, -0.81, 0.335, 1.01),
 Vector4(0.46, -0.71, 0.47, 1.04),
 Vector4(0.59, -0.29, 0.36, 0.68),
 Vector4(0.74, 0.25, 0.197, 0.32),
 Vector4(0.89, 0.535, 0.065, -0.025),
 Vector4(1.0, 0.465, 0.0, -0.08)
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
    var out_rate := -3.4 if i == 4 else (b.y-before.y)/(b.x-before.x)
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
   if i == 3:
    # Keep the front edge of the boot fixed in world space as the heel rises.
    z += 0.27*(1.0-cos(pose.w))+0.19*sin(pose.w)
   return Vector3(z,sole if phase<=STANCE else maxf(sole,pose.z),pose.w)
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
 # Shift the lead boot forward while loading the back leg.
 goal.z += side*brace*0.16
 goal.x += side*brace*0.035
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
 # Only the rendered rig trails a change of direction. Aim and hit tests
 # remain on the player, and the two are aligned before contact.
 var turn := angle_difference(previous_facing,yaw)
 if combat:
  turn_offset = wrapf(turn_offset-turn,-PI,PI)*exp(-19.0*delta)
  if attack_phase < 1.0:
   turn_offset *= 1.0-smoothstep(0.0,0.28,attack_phase)
  visual.rotation.y = turn_offset
 var yaw_rate := -turn_offset*19.0
 carry_lag = lerpf(carry_lag,clampf(turn_offset,-0.42,0.42),1.0-exp(-12.0*delta))
 previous_facing = yaw
 turn_lean = lerpf(turn_lean,clampf(yaw_rate*0.055,-0.17,0.17),1.0-exp(-9.0*delta))
 var drive := clampf(speed-previous_speed,-0.6,0.6)
 previous_speed = lerpf(previous_speed,speed,1.0-exp(-10.0*delta))
 body_pitch = lerpf(body_pitch,(0.26+0.055*speed)*gait+0.09*drive*gait,1.0-exp(-14.0*delta))
 var breath := sin(elapsed * 1.65)
 # Hold only the rendered pose on contact. The attack clock keeps running.
 var t := attack_phase
 if connected and t >= CONTACT and t < 0.69:
  t = maxf(CONTACT,t-0.075)
 var load_up := smoothstep(0.0, 0.32, t)
 var cut := smoothstep(0.345, 0.615, t)
 var recover := smoothstep(0.69, 1.0, t)
 var wind := load_up-cut
 var through := cut-recover
 var reach := smoothstep(0.29, CONTACT, t)-smoothstep(CONTACT, 0.72, t)
 # Uncoil from the ground up. The pelvis leads the chest and the blade.
 var drive_cut := smoothstep(0.245, 0.535, t)
 var torso_cut := smoothstep(0.30, 0.60, t)
 var twist := -0.68*load_up + 1.48*torso_cut - 0.80*recover
 var hip_turn := -0.19*load_up+0.45*drive_cut-0.26*recover
 brace = (smoothstep(0.0,0.26,t)-smoothstep(0.73,1.0,t))*(1.0-gait)
 var weight := cos(stride-0.78)*gait
 var hips := 0.092*cos(stride+0.47)*gait
 var shoulders := -0.213*cos(stride+0.08)*gait - 0.20*carry_lag + 0.022*breath
 # The rib cage yields on loading. The neck follows a little later.
 var load_step := sin(2.0*stride-0.48)*gait
 var follow := sin(2.0*stride-1.15)*gait
 var glance := -0.093*cos(stride-0.39)*gait - 0.32*clampf(turn_offset,-0.85,0.85)
 var roll := cos(stride-0.52)*gait
 var bank := -turn_lean*gait
 var center := rig.get_bone_rest(joints.Pelvis).origin
 center.x -= 0.048*weight+0.084*load_up-0.155*drive_cut+0.071*recover
 center.z += 0.168*drive_cut-0.074*load_up-0.094*recover+0.046*reach
 center.y -= 0.115*wind+0.103*through+0.031*reach
 center.y -= (0.135+0.028*cos(2.0*stride-1.44))*gait
 rig.set_bone_pose_position(joints.Pelvis,center)
 _pose("Pelvis",0.27*body_pitch,hips+hip_turn,0.025*weight)
 _pose("Spine",0.43*body_pitch+0.006*load_step+0.105*reach+0.095*through,0.45*(shoulders-hips)+0.04*sin(stride)*gait,0.55*bank-0.023*weight)
 _pose("Chest",0.014*breath+0.30*body_pitch+0.014*load_step+0.16*reach,-0.07+0.55*(shoulders-hips)+twist-hip_turn,0.45*bank+0.077*roll-0.10*wind+0.13*through)
 _pose("Head",0.045+0.012*breath-0.71*body_pitch-0.02*load_step+0.018*follow,0.08+0.02*sin(elapsed*0.69)-0.74*twist-shoulders+glance,-0.04*roll-0.75*bank)
 for k in ["R", "L"]:
  var side := 1.0 if k == "L" else -1.0
  var cycle := stride + (PI if k == "L" else 0.0)
  _leg(k,side,fposmod(cycle/TAU,1.0))
  if not combat and (not weapon or not weapon.visible):
   _pose("Arm"+k,0,0,side*(0.075+0.025*breath))
   _pose("Elbow"+k,0)
 if combat or (weapon and weapon.visible):
  _greatsword(wind,through,cut,reach,breath)
 _drape(delta, speed, twist)

# The blade pivot is inside the right fist. The second fist sits just
# above the pommel, with both elbows free to flex as the shoulders move.
const HALF_GRIP := 0.076
func _greatsword(wind: float, through: float, cut: float, reach: float, breath: float) -> void:
 var sway := cos(stride-0.37)*gait+0.62*carry_lag+0.13*breath
 var settle := -cos(stride*2.0-1.92)*gait
 var rest := Vector3(-0.085+0.045*sway,1.49-0.105*gait+0.027*settle+0.014*breath,0.49+0.135*gait-0.044*sway)
 var center := rest.lerp(Vector3(-0.36,1.99,0.405),wind)
 center += through*(Vector3(0.44,1.265,0.47)-rest)+Vector3(0,-0.075,0.445)*reach
 var guard := Quaternion.from_euler(Vector3(-1.98+0.075*gait+0.025*settle,-0.86-0.125*sway+0.27*carry_lag,-0.1))
 var slash := Quaternion.from_euler(Vector3(-2.56+1.32*cut+0.48*reach,-1.33+3.04*cut,-0.12))
 var blade := guard.slerp(slash,wind+through)
 # Draw the edge back below the strike line, then lift it into guard.
 if attack_phase > 0.69:
  var reset := smoothstep(0.69,1.0,attack_phase)
  var tuck := 4.0*reset*(1.0-reset)
  blade = Quaternion(Vector3.RIGHT,0.39*tuck)*blade
  center.z -= 0.105*tuck
 if not combat:
  # Present the broad face and rune inlay to the selection camera.
  blade = blade*Quaternion(Vector3.UP,1.18)
 var offset := blade*Vector3.DOWN*HALF_GRIP
 # Constrain the shared hilt first so neither arm can pull off during a cut.
 for pass_index in 3:
  for k in ["R","L"]:
   var anchor := rig.get_bone_global_pose(joints["Arm"+k]).origin
   var pivot := anchor + (offset if k=="L" else -offset)
   center = pivot + (center-pivot).limit_length(0.80)
 _grip("R",-1.0,center+offset)
 _grip("L",1.0,center-offset)
 var hand := rig.get_bone_global_pose(joints.HandR).basis.get_rotation_quaternion()
 rig.set_bone_pose_rotation(joints.Blade,hand.inverse()*blade)

func _grip(k: String, side: float, grip: Vector3) -> void:
 var arm: int = joints["Arm"+k]
 var elbow: int = joints["Elbow"+k]
 var upper := rig.get_bone_rest(elbow).origin
 var lower := rig.get_bone_rest(joints["Hand"+k]).origin + Vector3(side*0.0106,-0.1113,0.0636)
 var delta_grip := grip-rig.get_bone_global_pose(arm).origin
 var d := maxf(0.001,delta_grip.length())
 var axis := delta_grip/d
 var pole := Vector3(side*0.82,-1.0,-0.54).slide(axis).normalized()
 var along := (upper.length_squared()-lower.length_squared()+d*d)/(2.0*d)
 var bend := axis*along+pole*sqrt(maxf(0,upper.length_squared()-along*along))
 var shoulder := Quaternion(upper.normalized(),bend.normalized())
 var forearm := Quaternion(lower.normalized(),(delta_grip-bend).normalized())
 var chest := rig.get_bone_global_pose(joints.Chest).basis.get_rotation_quaternion()
 rig.set_bone_pose_rotation(arm,chest.inverse()*shoulder)
 rig.set_bone_pose_rotation(elbow,shoulder.inverse()*forearm)
