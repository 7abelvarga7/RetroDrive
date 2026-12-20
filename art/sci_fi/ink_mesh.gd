extends RefCounted
## Append shapes to one vertex-colored batch per moving part or static set.
const CEL = preload("res://art/toon.gdshader")
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
static var paint: ShaderMaterial

func vertex(p: Vector3, n: Vector3, color: Color) -> void:
	points.append(p)
	normals.append(n)
	colors.append(color)

func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	var start := points.size()
	var ink := col
	for p: Vector3 in [a,b,c]:
		vertex(p, n, ink)
	indices.append_array(PackedInt32Array([start,start+2,start+1]))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a,b,c,col)
	tri(c,d,a,col)

func box(p: Vector3, size: Vector3, col: Color, rot := Basis.IDENTITY) -> void:
	var x := rot.x * size.x * 0.5
	var y := rot.y * size.y * 0.5
	var z := rot.z * size.z * 0.5
	quad(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,col)
	quad(p+x-y-z,p-x-y-z,p-x+y-z,p+x+y-z,col)
	quad(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,col)
	quad(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,col)
	quad(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,col)
	quad(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,col)

func tube(a: Vector3, b: Vector3, r: float, col: Color, end := -1.0, sides := 10) -> void:
	if end < 0.0:
		end = r
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var y := axis.cross(x)
	for i in sides:
		var t := TAU * i / sides
		var u := TAU * (i+1) / sides
		var v := x*cos(t)+y*sin(t)
		var w := x*cos(u)+y*sin(u)
		var j := points.size()
		var slope := (r-end)/maxf(a.distance_to(b),0.001)
		var ink := col
		var nv := (v + axis*slope).normalized()
		var nw := (w + axis*slope).normalized()
		vertex(a+v*r,nv,ink)
		vertex(a+w*r,nw,ink)
		vertex(b+w*end,nw,ink)
		vertex(b+v*end,nv,ink)
		indices.append_array(PackedInt32Array([j,j+2,j+1,j,j+3,j+2]))
		if r > 0.0:
			tri(a,a+w*r,a+v*r,col)
		if end > 0.0:
			tri(b,b+v*end,b+w*end,col)

func beam(a: Vector3,b: Vector3,w: float,col: Color) -> void:
	tube(a,b,w*0.5,col,-1,4)

func ball(p: Vector3, radii: Vector3, col: Color, sides := 12, rings := 8) -> void:
	var ink := col
	for row in range(rings+1):
		var a := PI * (float(row)/rings-0.5)
		var base := points.size()
		for i in sides:
			var t := TAU * i / sides
			var dir := Vector3(cos(t)*cos(a), sin(a), sin(t)*cos(a))
			vertex(p+radii*dir,(dir/radii).normalized(),ink)
			if row > 0:
				var j := base+i
				var k := base+(i+1)%sides
				indices.append_array(PackedInt32Array([j-sides,k-sides,j,k-sides,k,j]))

func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	if points.is_empty():
		return out
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_INDEX] = indices
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if paint == null:
		paint = ShaderMaterial.new()
		paint.shader = CEL
		paint.set_shader_parameter("night",0.20)
	out.surface_set_material(0,paint)
	return out

func make(parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	view.position = at
	return view

func scatter(parent: Node3D, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh()
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i,transforms[i])
	var view := MultiMeshInstance3D.new()
	view.multimesh = multi
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return view

static func glass(node: MeshInstance3D, color: Color, order := 1) -> void:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.render_priority = order
	node.material_override = mat
