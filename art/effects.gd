extends Node3D
const Car := preload("res://simulation/car.gd")
var live: Array[Dictionary] = []
var cubes := {}
var pool: Array[MeshInstance3D] = []

func retire(node: MeshInstance3D) -> void:
	node.hide()
	node.mesh = null
	pool.append(node)

func particle(geometry: Mesh, at: Vector3, velocity: Vector3, life: float, falling: bool, size: Vector3) -> MeshInstance3D:
	if live.size() >= 120:
		retire(live.pop_front().node)
	var node: MeshInstance3D = MeshInstance3D.new() if pool.is_empty() else pool.pop_back()
	node.transform = Transform3D.IDENTITY
	node.show()
	node.mesh = geometry
	node.position = at
	node.scale = size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not node.get_parent(): add_child(node)
	live.append({"node":node,"v":velocity,"left":life,"life":life,"fall":falling,"size":size})
	return node

func cube(col: Color) -> Mesh:
	if not cubes.has(col):
		var mesh := BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col
		mesh.material = mat
		cubes[col] = mesh
	return cubes[col]

func puff(at: Vector3, col: Color, size: float) -> void:
	var v := Vector3(randf_range(-0.9,0.9),randf_range(1.4,3.7),0)
	var node := particle(cube(col),at,v,0.7,false,Vector3.ONE*size)
	node.rotation.y = randf()*TAU

func fragment(car: Car, index: int) -> void:
	var shape := car.fleet.model(car.kind,car.tint,0,index)
	var v := Vector3(car.velocity.x*0.45+randf_range(-4,4),6,car.velocity.y*0.45+randf_range(-4,4))
	var node := particle(shape,car.position+Vector3.UP,v,2.4,true,Vector3.ONE)
	node.rotation = car.rotation

func update(dt: float) -> void:
	for i in range(live.size()-1,-1,-1):
		var fx: Dictionary = live[i]
		var node: MeshInstance3D = fx.node
		fx.left -= dt
		if fx.left <= 0:
			live.remove_at(i)
			retire(node)
			continue
		node.position += fx.v*dt
		if fx.fall:
			fx.v.y -= dt*14
			var surface := 0.32+Car.Terrain.floor_level(Vector2(node.position.x,node.position.z))
			if node.position.y > surface:
				node.rotate_x(4*dt)
				node.rotate_y(6*dt)
			else:
				node.position.y = surface
				fx.v *= 0.48
				fx.v.y = absf(fx.v.y)
		else:
			node.scale = fx.size*float(fx.left/fx.life)
