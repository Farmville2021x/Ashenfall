extends Node3D
## Dreadknight modular 3D blockout. Replace meshes with authored GLB assets later.
## Every equipment group is a separate node so inventory can hide/swap it.
const IRON := Color("#242a30")
const EDGE := Color("#62666a")
const SKIN := Color("#777b83")
const CLOTH := Color("#35252c")
const BONE := Color("#b4aba1")
const ICE := Color("#66d9ff")

func mat(color: Color, metallic := 0.0, roughness := 0.85, glow := false) -> StandardMaterial3D:
 var m := StandardMaterial3D.new()
 m.albedo_color = color
 m.metallic = metallic
 m.roughness = roughness
 if glow:
  m.emission_enabled = true
  m.emission = color
  m.emission_energy_multiplier = 4.0
 return m

func ell(parent: Node3D, name: String, p: Vector3, scale_value: Vector3, material: Material) -> MeshInstance3D:
 var n := MeshInstance3D.new()
 n.name = name
 var mesh := SphereMesh.new()
 mesh.radius = 0.5
 mesh.height = 1.0
 mesh.radial_segments = 20
 mesh.rings = 12
 n.mesh = mesh
 n.material_override = material
 n.position = p
 n.scale = scale_value
 parent.add_child(n)
 return n

func block(parent: Node3D, name: String, p: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
 var n := MeshInstance3D.new()
 n.name = name
 var mesh := BoxMesh.new()
 mesh.size = size
 n.mesh = mesh
 n.material_override = material
 n.position = p
 parent.add_child(n)
 return n

func limb(parent: Node3D, name: String, a: Vector3, b: Vector3, width: float, material: Material) -> void:
 var n := MeshInstance3D.new()
 n.name = name
 var mesh := CylinderMesh.new()
 mesh.top_radius = width * 0.86
 mesh.bottom_radius = width
 mesh.height = a.distance_to(b)
 mesh.radial_segments = 10
 n.mesh = mesh
 n.material_override = material
 n.position = (a+b)*0.5
 n.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
 parent.add_child(n)

func _ready() -> void:
 name = "Dreadknight"
 var body := Node3D.new()
 body.name = "UndeadBody"
 add_child(body)
 var skin := mat(SKIN)
 var dark := mat(Color("#242328"))
 var hair := mat(Color("#171719"))
 ell(body,"Ribcage",Vector3(0,1.55,0),Vector3(0.83,0.92,0.44),skin)
 ell(body,"Abdomen",Vector3(0,1.06,0),Vector3(0.59,0.66,0.37),skin)
 ell(body,"Pelvis",Vector3(0,0.87,0),Vector3(0.66,0.34,0.4),skin)
 limb(body,"Neck",Vector3(0,1.91,0),Vector3(0,2.13,0),0.15,skin)
 ell(body,"Head",Vector3(0,2.27,0),Vector3(0.43,0.58,0.38),skin)
 ell(body,"Jaw",Vector3(0,2.08,-0.10),Vector3(0.32,0.19,0.3),skin)
 # Skeletal facial structure: deep sockets, cheekbones, brows and gaunt mouth.
 var bone := mat(Color("#99958f"))
 var scar := mat(Color("#4b444b"))
 ell(body,"NoseBridge",Vector3(0,2.25,-0.205),Vector3(0.11,0.22,0.12),skin)
 ell(body,"MouthShadow",Vector3(0,2.108,-0.253),Vector3(0.21,0.035,0.022),dark)
 for side in [-1,1]:
  var x := float(side)
  ell(body,"Cheekbone_%s"%side,Vector3(x*0.19,2.20,-0.173),Vector3(0.20,0.105,0.13),bone)
  ell(body,"Brow_%s"%side,Vector3(x*0.12,2.42,-0.195),Vector3(0.23,0.09,0.11),skin)
  limb(body,"TempleScar_%s"%side,Vector3(x*0.27,2.44,-0.11),Vector3(x*0.20,2.20,-0.21),0.012,scar)
 ell(body,"HairCrown",Vector3(0,2.56,0.04),Vector3(0.48,0.23,0.42),hair)
 for side in [-1,1]:
  var x := float(side)
  limb(body,"UpperArm_%s"%side,Vector3(x*0.43,1.77,0),Vector3(x*0.59,1.34,0),0.16,skin)
  limb(body,"Forearm_%s"%side,Vector3(x*0.59,1.34,0),Vector3(x*0.57,0.99,-0.04),0.125,skin)
  ell(body,"Hand_%s"%side,Vector3(x*0.57,0.92,-0.04),Vector3(0.20,0.25,0.14),skin)
  limb(body,"Thigh_%s"%side,Vector3(x*0.23,0.83,0),Vector3(x*0.25,0.46,0),0.20,skin)
  limb(body,"Shin_%s"%side,Vector3(x*0.25,0.46,0),Vector3(x*0.25,0.13,-0.02),0.15,skin)
  ell(body,"Foot_%s"%side,Vector3(x*0.25,0.10,-0.15),Vector3(0.30,0.18,0.55),skin)
  ell(body,"EyeSocket_%s"%side,Vector3(x*0.116,2.33,-0.181),Vector3(0.16,0.12,0.06),dark)
  ell(body,"IcyEye_%s"%side,Vector3(x*0.116,2.33,-0.221),Vector3(0.073,0.061,0.04),mat(ICE,0,0.25,true))
  for strand in range(5):
   var z := 0.08 + float(strand)*0.045
   limb(body,"Hair_%s_%s"%[side,strand],Vector3(x*(0.19+strand*0.04),2.55,z),Vector3(x*(0.28+strand*0.025),1.87-strand*0.055,z+0.035),0.025,hair)
 # Sunken neck tendons and exposed collar bones remain part of the base body.
 for side in [-1,1]:
  var x := float(side)
  limb(body,"Collarbone_%s"%side,Vector3(0,1.97,-0.19),Vector3(x*0.32,1.90,-0.20),0.042,bone)
 var armor := Node3D.new()
 armor.name = "StartingArmor"
 add_child(armor)
 var iron := mat(IRON,0.8,0.48)
 var edge := mat(EDGE,0.75,0.48)
 var cloth := mat(CLOTH)
 ell(armor,"ChestPlate",Vector3(0,1.56,-0.065),Vector3(0.96,0.89,0.53),iron)
 block(armor,"BreastplateRidge",Vector3(0,1.67,-0.36),Vector3(0.12,0.65,0.08),edge)
 ell(armor,"WaistPlate",Vector3(0,1.05,-0.05),Vector3(0.74,0.32,0.48),iron)
 block(armor,"Belt",Vector3(0,0.95,-0.25),Vector3(0.75,0.12,0.16),edge)
 ell(armor,"SkullBuckle",Vector3(0,0.96,-0.36),Vector3(0.20,0.20,0.12),mat(BONE))
 # Layered segmented breastplate, damaged ribs and cold-blue rune etching.
 for row in range(3):
  var y := 1.83-float(row)*0.19
  for side in [-1,1]:
   var x := float(side)
   var rib := ell(armor,"RibPlate_%s_%s"%[side,row],Vector3(x*(0.23+row*0.022),y,-0.335+row*0.015),Vector3(0.37,0.15,0.09),iron)
   rib.rotation_degrees.z = x*(8+row*5)
 for row in range(4):
  var y := 1.87-float(row)*0.15
  ell(armor,"Rune_%s"%row,Vector3(0,y,-0.421),Vector3(0.045,0.075,0.016),mat(Color("#377d95"),0.25,0.5,true))
 for side in [-1,1]:
  var x := float(side)
  ell(armor,"Pauldron_%s"%side,Vector3(x*0.52,1.83,0),Vector3(0.68,0.35,0.68),iron)
  for j in range(3):
   var spike := MeshInstance3D.new()
   spike.name = "PauldronSpike_%s_%s"%[side,j]
   var cone := CylinderMesh.new()
   cone.top_radius = 0.0
   cone.bottom_radius = 0.09
   cone.height = 0.23+float(j)*0.07
   spike.mesh = cone
   spike.material_override = edge
   spike.position = Vector3(x*(0.43+j*0.12),2.06,0)
   armor.add_child(spike)
  # Overlapping scale plates give each shoulder a recognizable silhouette.
  for layer in range(3):
   ell(armor,"ShoulderLamella_%s_%s"%[side,layer],Vector3(x*(0.57+layer*0.085),1.79-layer*0.12,-0.22),Vector3(0.43,0.20,0.25),iron)
  ell(armor,"Gauntlet_%s"%side,Vector3(x*0.57,1.06,-0.01),Vector3(0.26,0.42,0.25),iron)
  ell(armor,"Greave_%s"%side,Vector3(x*0.25,0.36,-0.02),Vector3(0.34,0.60,0.34),iron)
  ell(armor,"Boot_%s"%side,Vector3(x*0.25,0.12,-0.16),Vector3(0.38,0.25,0.64),iron)
 for side in [-1,1]:
  var x := float(side)
  for band in range(3):
   block(armor,"BootBand_%s_%s"%[side,band],Vector3(x*0.25,0.17+band*0.11,-0.31),Vector3(0.30,0.045,0.055),edge)
 for j in range(5):
  block(armor,"TatteredTabard_%s"%j,Vector3((j-2)*0.13,0.59,-0.24),Vector3(0.125,0.66-float(j%3)*0.13,0.07),cloth)
 var cloak := Node3D.new()
 cloak.name = "TatteredCloak"
 add_child(cloak)
 for j in range(7):
  var length := 1.45-float((j*3)%4)*0.12
  block(cloak,"CloakStrip_%s"%j,Vector3((j-3)*0.16,1.60-length*0.5,0.31),Vector3(0.17,length,0.07),cloth)
 # Torn hems, seams, and steel clasps are separate cloak details.
 for j in range(7):
  var x := float(j-3)*0.16
  limb(cloak,"CloakSeam_%s"%j,Vector3(x,1.47,0.36),Vector3(x+0.025,0.56+float(j%3)*0.08,0.36),0.007,mat(Color("#5d3a42")))
 for side in [-1,1]:
  ell(cloak,"CloakClasp_%s"%side,Vector3(float(side)*0.42,1.91,0.24),Vector3(0.16,0.13,0.09),edge)
 var weapon := Node3D.new()
 weapon.name = "StartingGreatsword"
 add_child(weapon)
 weapon.position = Vector3(0.90,0.79,-0.13)
 weapon.rotation_degrees.z = -15
 var steel := mat(Color("#747a7f"),0.85,0.42)
 block(weapon,"Blade",Vector3(0,-0.43,0),Vector3(0.18,1.35,0.055),steel)
 block(weapon,"BladeFuller",Vector3(0,-0.39,-0.035),Vector3(0.035,0.93,0.02),iron)
 block(weapon,"Crossguard",Vector3(0,0.29,0),Vector3(0.64,0.12,0.15),edge)
 block(weapon,"Grip",Vector3(0,0.55,0),Vector3(0.095,0.45,0.11),dark)
 ell(weapon,"Pommel",Vector3(0,0.82,0),Vector3(0.17,0.17,0.17),edge)

 # Jagged blade profile, chipped cutting edges and an inset icy rune.
 for side in [-1,1]:
  var x := float(side)
  for j in range(4):
   var chip := block(weapon,"EdgeNotch_%s_%s"%[side,j],Vector3(x*0.092,-0.93+float(j)*0.27,-0.002),Vector3(0.055,0.07,0.066),iron)
   chip.rotation_degrees.z = float(side)*27.0
 for j in range(4):
  ell(weapon,"BladeRune_%s"%j,Vector3(0,-0.68+float(j)*0.20,-0.049),Vector3(0.025,0.045,0.013),mat(Color("#4aafcf"),0.1,0.35,true))
