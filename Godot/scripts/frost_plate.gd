extends RefCounted

# Dimensions follow Forsaken's original plate pattern. Each addition rides
# its own rigid bone, while the original mesh keeps its skin and textures.
const STEEL := Color("#425567")
const EDGE := Color("#a2adba")
const BRASS := Color("#ba8952")
const BLACK := Color("#1c2634")
const ICE := Color("#66d6ff")
static var cache := {}
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var colors := PackedColorArray()
var faces := PackedInt32Array()
var crystals := PackedInt32Array()

func _point(x: float, y: float, z: float) -> Vector3:
 return Vector3(x,480-y,z)*0.0053

# Sweep an elliptical profile down a tapered path. Rings share vertices.
func _sweep(points: Array, radii: Array, tint: Color, depth := 1.0, sides := 12) -> void:
 var start := verts.size()
 var ref := Vector3.FORWARD
 var output := crystals if tint == ICE else faces
 for i in points.size():
  var prev: Vector3 = points[maxi(i-1,0)]
  var next: Vector3 = points[mini(i+1,points.size()-1)]
  var axis := (next-prev).normalized()
  if absf(axis.dot(ref))>0.98:
   ref = Vector3.UP
  var a := axis.cross(ref).normalized()
  var b := axis.cross(a)
  ref = -b
  var slope := (float(radii[mini(i+1,points.size()-1)])-float(radii[maxi(i-1,0)]))*0.0053/next.distance_to(prev)
  for j in sides:
   var angle := TAU*j/sides
   var radial := a*cos(angle)+b*sin(angle)*depth
   verts.append(points[i]+radial*float(radii[i])*0.0053)
   norms.append((a*cos(angle)+b*sin(angle)/depth-axis*slope).normalized())
   colors.append(tint)
   if i>0:
    var u := start+i*sides+j
    var v := start+i*sides+(j+1)%sides
    output.append_array(PackedInt32Array([u-sides,u,v,v,v-sides,u-sides]))

func _seal(x: float,y: float,z: float,scale: float,front: float) -> void:
 for layer in 3:
  var r: float = scale*[1.0,0.81,0.49][layer]
  var d := z+front*layer*1.45*scale
  _sweep([_point(x,y-12*r,d),_point(x,y-1*r,d),_point(x,y+2*r,d),_point(x,y+16*r,d)],
   [0.1,8*r,7*r,0.1],[BRASS,BLACK,ICE][layer],0.36,8)

func _mantle(s: float) -> void:
 # Three fluted, swept-back vanes grow out of the existing pauldron.
 for i in 3:
  var x := 70.0+8*i
  var y := 82.0+9*i
  var path := []
  var ridge := []
  for j in 13:
   var t := j/12.0
   var p := _point(s*(x+26*t+4*sin(PI*t)),y-(30-4*i)*t*t,-7-27*t)
   path.append(p)
   ridge.append(p+Vector3(s,0.52,0.65).normalized()*0.0053*7.6*(1-t))
  var widths := []
  var trim := []
  for j in 13:
   widths.append(0.14+8.7*(1-j/12.0))
   trim.append(0.08+1.05*(1-j/12.0))
  _sweep(path,widths,STEEL,0.76,20)
  _sweep(ridge,trim,EDGE,1.0,8)
 for f in [-1.0,1.0]:
  for band in 2:
   var arc := []
   var trim := []
   var widths := []
   var wire := []
   for j in 29:
    var t := j/28.0
    var angle := -0.94+2.4*t
    var x: float = s*(67+29*sin(angle))
    var y := 92+band*10+12*absf(sin(angle))+5*sin(angle)+3*sin(t*PI)
    var z: float = f*(31-band*2)*cos(angle)
    arc.append(_point(x,y,z))
    trim.append(_point(x,y+2,z+f*1.6))
    widths.append(0.2+3.25*sin(PI*t))
    wire.append(0.09+0.83*sin(PI*t))
   _sweep(arc,widths,BLACK,0.9)
   _sweep(trim,wire,BRASS,1.0,8)
  _seal(72*s,98,32*f,1.04,f)

func _chest() -> void:
 for s in [-1.0,1.0]:
  for band in 3:
   var arc := []
   var widths := []
   var lip := []
   var wire := []
   for j in 25:
    var t := j/24.0
    var x: float = s*(4+48*t)
    var y := 135+band*8-21*t+4*sin(PI*t)
    var z := (41-2*band)*sqrt(1.0-pow(x/63,2))
    arc.append(_point(x,y,z))
    lip.append(_point(x,y-1.6,z+2))
    widths.append(0.25+3.9*sin(PI*t))
    wire.append(0.12+0.78*sin(PI*t))
   _sweep(arc,widths,STEEL)
   _sweep(lip,wire,EDGE if band==0 else BRASS,1.0,8)
  var collar := [_point(s*21,102,23),_point(s*32,89,11),_point(s*32,76,-6),_point(s*30,65,-23),_point(s*27,52,-32)]
  _sweep(collar,[2,7,8,5,0.15],BLACK,0.72,24)
  _sweep([_point(s*23,102,25),_point(s*34,86,16),_point(s*35,74,0),_point(s*32,63,-19),_point(s*27,52,-32)],[0.3,1.4,1.3,1,0.1],BRASS)
 _seal(0,136,43,1.12,1)

func _build(slot: String) -> ArrayMesh:
 if slot=="Cuirass":
  _chest()
 elif slot=="Greatsword":
  for s in [-1.0,1.0]:
   _sweep([_point(-94+s*8,275,32),_point(-94+s*26,279,32),_point(-94+s*39,283,32),_point(-94+s*46,277,32),_point(-94+s*51,266,32)],[2,5,4,2.5,0.1],BRASS,0.73,16)
  for f in [-1.0,1.0]:
   _seal(-98,279,32+f*9,0.84,f)
 else:
  _mantle(-1.0 if slot=="MantleR" else 1.0)
 var mesh := ArrayMesh.new()
 for indices in [faces,crystals]:
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = verts
  arrays[Mesh.ARRAY_NORMAL] = norms
  arrays[Mesh.ARRAY_COLOR] = colors
  arrays[Mesh.ARRAY_INDEX] = indices
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  var mat := StandardMaterial3D.new()
  mat.vertex_color_use_as_albedo = true
  mat.vertex_color_is_srgb = true
  mat.metallic = 0.62
  mat.roughness = 0.36
  if mesh.get_surface_count()==2:
   mat.emission_enabled = true
   mat.emission = ICE
   mat.emission_energy_multiplier = 1.65
  mesh.surface_set_material(mesh.get_surface_count()-1,mat)
 return mesh

func mount(rig: Skeleton3D,slot: String,bone: String) -> void:
 if not cache.has(slot):
  cache[slot] = _build(slot)
 var socket := BoneAttachment3D.new()
 rig.add_child(socket)
 socket.bone_name = bone
 var ornament := MeshInstance3D.new()
 socket.add_child(ornament)
 ornament.mesh = cache[slot]
 ornament.transform = rig.get_bone_global_rest(rig.find_bone(bone)).affine_inverse()
 var piece := rig.find_child(slot,true,false) as MeshInstance3D
 ornament.visible = piece.visible
 piece.visibility_changed.connect(func() -> void: ornament.visible = piece.visible)
