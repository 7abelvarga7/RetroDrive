extends "res://assets/characters/psx_creator/character.gd"

const PALETTE := ["e96572","4cd4be","9d85cb","f4bd54","f7dfba","4e86bc","afebdc"]
const DENIM := ["223452","3a5479","9a5849","e5c489"]
var previous := -1.0
var idle_phase := -1.0
var crouch_blend := 0.0
const HAIR := ["392734","743d2d","e7ab55","362539","663d2c","a84835"]
const COMPLEXION := ["fff1d8","d29a79","a76e5e","ffcfae","916056","ffedde"]

func configure(catalog: RefCounted,id: int,role: String,style := {}) -> void:
	var police := role=="police"
	if role=="cast": idle_phase = id*1.71
	var woman := id%2==0 and not police
	var sun := role=="beach"
	var top: String = "36547a" if police else PALETTE[id%7]
	var pants: String = "1d2944" if police else DENIM[(id/3)%4]
	var pieces: Array
	var shade: String = HAIR[(id*5+int(woman))%HAIR.size()]
	if woman:
		pieces = [["woman_tank_top" if sun or id%3 else "woman_hoodie",top],
			["woman_skirt" if sun or id%4 else "woman_jeans",pants],
			["woman_trainers","fff1ce"],
			["woman_hair_bob" if id%3 else "woman_hair_ponytail",shade]]
		if sun or id%5==0: pieces.append(["woman_sunglasses","3f3653"])
	else:
		pieces = [["man_tee",top],["man_jeans",pants],["man_boots","272332" if police else "805442"]]
		if police or role=="visitor": pieces.append(["man_jacket",top])
		if police or sun or id%3==0: pieces.append(["man_cap",pants if police else top])
		else: pieces.append(["man_hair_short",shade])
		if not police and id%5==0: pieces.append(["man_beard_moustache",shade])
	# Neighbouring visitors need not all wear the same matching set.
	if not police and role=="visitor" and not woman:
		pieces[0][1] = PALETTE[(id+3)%PALETTE.size()]
	if not style.is_empty():
		woman = id in [16,30]
		var colors: Dictionary = style.palette
		top = colors.shirt.to_html(false)
		pants = colors.pants.to_html(false)
		var hair: String = colors.hair.to_html(false)
		var shoes: String = colors.shoes.to_html(false)
		var uniform: bool = id==99 or style.look==99
		var jacket: bool = uniform or style.look==23
		if woman:
			pieces = [["woman_hoodie" if jacket or id==30 or style.look%3==1 else "woman_tank_top",top],
				["woman_skirt" if id==30 and not jacket else "woman_jeans",pants],
				["woman_trainers",shoes],["woman_hair_bob" if style.hair%2 else "woman_hair_ponytail",hair]]
			if style.hair>1: pieces.append(["woman_sunglasses","30253a"])
		else:
			pieces = [["man_tee",top],["man_jeans",pants],["man_boots",shoes]]
			if jacket or id==24 or style.look%4==2: pieces.append(["man_jacket",top])
			if uniform or style.hair%2: pieces.append(["man_cap",pants if uniform else hair])
			else: pieces.append(["man_hair_short",hair])
			if id==24 or style.hair>1: pieces.append(["man_beard_moustache",hair])
	if style.has("pieces"): pieces = style.pieces
	dress({"body":"woman_1" if woman else "man_2","pieces":pieces})
	# Bone hitboxes belong to the creator demo. Leonida owns hit resolution.
	for attachment in skeleton.find_children("*","BoneAttachment3D",true,false):
		attachment.free()
	var tone := Color(COMPLEXION[(id*5+id/5)%COMPLEXION.size()])
	if not style.is_empty(): tone = Color.WHITE.lerp(style.palette.skin,0.50)
	_assemble(catalog,tone)
	scale = Vector3(1.20,1.07,1.14)*(0.985+0.014*(id%4))
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.advance(0)
	player.seek(fmod(id*0.13,player.current_animation_length),true)

# The creator uses the same atlas and bind order for matching garments.
# Fold their tints into the vertex colors, keeping the original rig and
# animation tracks. Incompatible custom pieces retain individual materials.
func _assemble(catalog: RefCounted,tone: Color) -> void:
	var parts := skeleton.find_children("*","MeshInstance3D",true,false)
	var atlas := load(DIR+"atlas.png") as Texture2D
	var base := parts[0] as MeshInstance3D
	var colors := PackedColorArray()
	var compatible := base.skin!=null
	var key := body_name+tone.to_html(false)
	for part: MeshInstance3D in parts:
		var color := tone if part==base else Color.WHITE
		if part.material_override is BaseMaterial3D: color *= part.material_override.albedo_color
		colors.append(color)
		key += "/"+str(part.name)+color.to_html(false)
		if not compatible: continue
		if not part.skin or part.skin.get_bind_count()!=base.skin.get_bind_count() or not part.transform.is_equal_approx(base.transform) or part.mesh.get_surface_count()!=1:
			compatible = false
			continue
		for j in part.skin.get_bind_count():
			if part.skin.get_bind_name(j)!=base.skin.get_bind_name(j) or not part.skin.get_bind_pose(j).is_equal_approx(base.skin.get_bind_pose(j)):
				compatible = false
				break
	if not compatible:
		for i in parts.size(): parts[i].material_override = catalog.ink(atlas,colors[i])
		return
	if not catalog.wardrobe.has(key):
		var merged := _stitch(parts,colors)
		if not merged:
			for i in parts.size(): parts[i].material_override = catalog.ink(atlas,colors[i])
			return
		if catalog.wardrobe.size()>=24: catalog.wardrobe.erase(catalog.wardrobe.keys()[0])
		catalog.wardrobe[key] = merged
	base.mesh = catalog.wardrobe[key]
	base.material_override = catalog.ink(atlas)
	for i in range(1,parts.size()): parts[i].hide()

static func _stitch(parts: Array,colors: PackedColorArray) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in parts.size():
		var arrays: Array = parts[i].mesh.surface_get_arrays(0)
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		if arrays[Mesh.ARRAY_BONES]==null or arrays[Mesh.ARRAY_BONES].size()!=count*4 or arrays[Mesh.ARRAY_INDEX]==null: return null
		var offset := vertices.size()
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		uv.append_array(arrays[Mesh.ARRAY_TEX_UV])
		bones.append_array(arrays[Mesh.ARRAY_BONES])
		weights.append_array(arrays[Mesh.ARRAY_WEIGHTS])
		var dye := colors[i]
		if arrays[Mesh.ARRAY_COLOR]!=null:
			for shade: Color in arrays[Mesh.ARRAY_COLOR]: tints.append(shade*dye)
		else:
			for j in count: tints.append(dye)
		for j: int in arrays[Mesh.ARRAY_INDEX]: indices.append(j+offset)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = tints
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _exit_tree() -> void:
	if DisplayServer.get_name()=="headless" and skeleton:
		for part: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",true,false):
			var old := part.mesh
			if old: part.mesh = null

# Some clips omit the scale and translation channels. Never feed last
# frame's inverse kinematics back into those unkeyed channels.
var overrides := {}
func _override_pose(bone: int,pose: Transform3D) -> void:
	if not overrides.has(bone):
		overrides[bone] = [skeleton.get_bone_pose_position(bone),skeleton.get_bone_pose_rotation(bone),skeleton.get_bone_pose_scale(bone)]
	skeleton.set_bone_global_pose(bone,pose)

func _restore_pose() -> void:
	for bone: int in overrides:
		var old: Array = overrides[bone]
		skeleton.set_bone_pose_position(bone,old[0])
		skeleton.set_bone_pose_rotation(bone,old[1])
		skeleton.set_bone_pose_scale(bone,old[2])
	overrides.clear()

func animate(direction: Vector2,speed: float,clock: float,action: String,aiming := false,crouching := false) -> void:
	if not overrides.is_empty(): _restore_pose()
	var dt := clampf(clock-previous,0,0.1)
	if direction.length_squared()>0.0001:
		var angle := atan2(direction.x,direction.y)
		rotation.y = angle if previous<0 or aiming else lerp_angle(rotation.y,angle,1.0-exp(-dt*15.0))
	previous = clock
	if action.is_empty(): action = "run" if speed>3.9 else ("walk" if speed>0.1 else "idle")
	if action!=playing:
		# Snap onto and off seats. Blending through a standing pose pokes through roofs.
		if action=="sit" or playing=="sit":
			player.play(action,0)
			playing = action
		else: play(action)
	var rate := 1.0
	if action=="walk": rate = clampf(speed/1.55,0.75,1.55)
	if action=="run": rate = clampf(speed/5.1,0.8,1.4)
	player.advance(dt*rate)
	if action in ["idle","walk","run"]:
		crouch_blend = move_toward(crouch_blend,float(crouching),dt*5.5)
		if crouch_blend>0: _crouch(smoothstep(0,1,crouch_blend))
	else:
		crouch_blend = 0.0
	if idle_phase>=0 and action=="idle" and not aiming and not crouching:
		# Gentle glances on the local head joint. Restore the authored pose
		# before the next sample so paused frames never accumulate rotations.
		var head := skeleton.find_bone("Head")
		if head>=0:
			var gaze := skeleton.get_bone_global_pose(head)
			var angle := sin(clock*1.24+idle_phase)*0.14*smoothstep(-0.2,0.8,cos(clock*0.52+idle_phase))
			gaze.basis = Basis(Vector3.UP,angle)*gaze.basis
			_override_pose(head,gaze)
	if aiming:
		for side in ["Left","Right"]:
			var arm := skeleton.find_bone(side+"Arm")
			var wrist := skeleton.find_bone(side+"Hand")
			if arm<0 or wrist<0: continue
			var pose := skeleton.get_bone_global_pose(arm)
			var delta := skeleton.get_bone_global_pose(wrist).origin-pose.origin
			pose.basis = Basis(Quaternion(delta.normalized(),Vector3.BACK))*pose.basis
			_override_pose(arm,pose)

# All limb targets and bend directions use the skeleton's local space.
func _turn(index: int,axis: Vector3,toward: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Quaternion(axis.normalized(),toward.normalized()))*pose.basis
	_override_pose(index,pose)

func drive_pose(grip: Vector3,straddle: bool) -> void:
	var spine := skeleton.find_bone("Spine")
	var lean := clampf(0.14+(grip.z-0.51)*1.18,0.08,0.5)
	var back := skeleton.get_bone_global_pose(spine)
	back.basis = Basis(Vector3.RIGHT,lean)*back.basis
	_override_pose(spine,back)
	for side: float in [-1,1]:
		var prefix := "Left" if side>0 else "Right"
		if straddle:
			var leg := skeleton.find_bone(prefix+"UpLeg")
			var thigh := skeleton.get_bone_global_pose(leg)
			thigh.basis = Basis(Vector3.UP,side*0.44)*thigh.basis
			_override_pose(leg,thigh)
		var arm := skeleton.find_bone(prefix+"Arm")
		var elbow := skeleton.find_bone(prefix+"ForeArm")
		var hand := skeleton.find_bone(prefix+"Hand")
		var target := Vector3(side*grip.x,grip.y,grip.z)/scale
		_reach(arm,elbow,hand,target,Vector3(side*0.4,-1,0))

# Keep the relaxed upper body of the current gait. Lower the pelvis and
# bend each knee towards the toes without sliding either animated foot.
func _crouch(weight: float) -> void:
	var hips := skeleton.find_bone("Hips")
	var pelvis := skeleton.get_bone_global_pose(hips)
	var shift := Vector3(0,-0.22,-0.115)*weight
	pelvis.origin += shift
	_override_pose(hips,pelvis)
	var spine := skeleton.find_bone("Spine")
	var back := skeleton.get_bone_global_pose(spine)
	back.basis = Basis(Vector3.RIGHT,0.34*weight)*back.basis
	_override_pose(spine,back)
	var head := skeleton.find_bone("Head")
	var gaze := skeleton.get_bone_global_pose(head)
	gaze.basis = Basis(Vector3.RIGHT,-0.3*weight)*gaze.basis
	_override_pose(head,gaze)
	for side: float in [-1,1]:
		var prefix := "Left" if side>0 else "Right"
		var thigh := skeleton.find_bone(prefix+"UpLeg")
		var knee := skeleton.find_bone(prefix+"Leg")
		var foot := skeleton.find_bone(prefix+"Foot")
		var ankle := skeleton.get_bone_global_pose(foot)
		ankle.origin -= shift
		_reach(thigh,knee,foot,ankle.origin,Vector3(side*0.21,0,1))
		# Restore the sole's pitch, retaining the solved leg length.
		ankle.origin = skeleton.get_bone_global_pose(foot).origin
		_override_pose(foot,ankle)
		var arm := skeleton.find_bone(prefix+"Arm")
		var upper := skeleton.get_bone_global_pose(arm)
		upper.basis = Basis(Vector3.RIGHT,-0.54*weight)*upper.basis
		_override_pose(arm,upper)
		var elbow := skeleton.find_bone(prefix+"ForeArm")
		var forearm := skeleton.get_bone_global_pose(elbow)
		forearm.basis = Basis(Vector3.RIGHT,-0.79*weight)*forearm.basis
		_override_pose(elbow,forearm)

func _reach(root: int,middle: int,tip: int,target: Vector3,pole: Vector3) -> void:
	var a := skeleton.get_bone_global_pose(root).origin
	var b := skeleton.get_bone_global_pose(middle).origin
	var c := skeleton.get_bone_global_pose(tip).origin
	var u := a.distance_to(b)
	var v := b.distance_to(c)
	var direction := a.direction_to(target)
	var length := clampf(a.distance_to(target),absf(u-v)+0.001,u+v-0.001)
	var along := (u*u-v*v+length*length)/(2*length)
	var out := pole.slide(direction).normalized()
	var joint := direction*along+out*sqrt(maxf(0,u*u-along*along))
	_turn(root,b-a,joint)
	var end := skeleton.get_bone_global_pose(tip).origin-a-joint
	_turn(middle,end,direction*length-joint)
