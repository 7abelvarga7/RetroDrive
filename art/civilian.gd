extends "res://assets/characters/psx_creator/character.gd"

const PALETTE := ["e96572","4cd4be","9d85cb","f4bd54","f7dfba","4e86bc","afebdc"]
const DENIM := ["223452","3a5479","9a5849","e5c489"]
var previous := -1.0

func configure(catalog: RefCounted,id: int,role: String,style := {}) -> void:
	var police := role=="police"
	var woman := id%2==0 and not police
	var sun := role=="beach"
	var top: String = "36547a" if police else PALETTE[id%7]
	var pants: String = "1d2944" if police else DENIM[(id/3)%4]
	var pieces: Array
	if woman:
		pieces = [["woman_tank_top" if sun or id%3 else "woman_hoodie",top],
			["woman_skirt" if sun or id%4 else "woman_jeans",pants],
			["woman_trainers","fff1ce"],
			["woman_hair_bob" if id%3 else "woman_hair_ponytail","6b402e" if id%4 else "30212e"]]
		if sun or id%5==0: pieces.append(["woman_sunglasses","3f3653"])
	else:
		pieces = [["man_tee",top],["man_jeans",pants],["man_boots","272332" if police else "805442"]]
		if police or role=="visitor": pieces.append(["man_jacket",top])
		if police or sun or id%3==0: pieces.append(["man_cap",pants if police else top])
		else: pieces.append(["man_hair_short","452d39"])
		if not police and id%5==0: pieces.append(["man_beard_moustache","452d39"])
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
	dress({"body":"woman_1" if woman else "man_2","pieces":pieces})
	# Bone hitboxes belong to the creator demo. Leonida owns hit resolution.
	for attachment in skeleton.find_children("*","BoneAttachment3D",true,false):
		attachment.free()
	var atlas := load(DIR+"atlas.png") as Texture2D
	for part: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",true,false):
		var tint := Color.WHITE
		if part.material_override is BaseMaterial3D: tint = part.material_override.albedo_color
		part.material_override = catalog.ink(atlas,tint)
	scale = Vector3(1.20,1.07,1.14)*(0.985+0.014*(id%4))
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.advance(0)
	player.seek(fmod(id*0.13,player.current_animation_length),true)

func _exit_tree() -> void:
	if DisplayServer.get_name()=="headless" and skeleton:
		for part: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",true,false):
			var old := part.mesh
			if old: part.mesh = null

func animate(direction: Vector2,speed: float,clock: float,action: String,aiming := false) -> void:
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
	if aiming:
		for side in ["Left","Right"]:
			var arm := skeleton.find_bone(side+"Arm")
			var wrist := skeleton.find_bone(side+"Hand")
			if arm<0 or wrist<0: continue
			var pose := skeleton.get_bone_global_pose(arm)
			var delta := skeleton.get_bone_global_pose(wrist).origin-pose.origin
			pose.basis = Basis(Quaternion(delta.normalized(),Vector3.BACK))*pose.basis
			skeleton.set_bone_global_pose(arm,pose)

# Work in the rig's local space. Keep both bone lengths from the seated
# animation and solve the elbow towards the outside of each arm.
func _turn(index: int,axis: Vector3,toward: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Quaternion(axis.normalized(),toward.normalized()))*pose.basis
	skeleton.set_bone_global_pose(index,pose)

func drive_pose(grip: Vector3,straddle: bool) -> void:
	var spine := skeleton.find_bone("Spine")
	var lean := clampf(0.14+(grip.z-0.51)*1.18,0.08,0.5)
	var back := skeleton.get_bone_global_pose(spine)
	back.basis = Basis(Vector3.RIGHT,lean)*back.basis
	skeleton.set_bone_global_pose(spine,back)
	for side: float in [-1,1]:
		var prefix := "Left" if side>0 else "Right"
		if straddle:
			var leg := skeleton.find_bone(prefix+"UpLeg")
			var thigh := skeleton.get_bone_global_pose(leg)
			thigh.basis = Basis(Vector3.UP,side*0.44)*thigh.basis
			skeleton.set_bone_global_pose(leg,thigh)
		var arm := skeleton.find_bone(prefix+"Arm")
		var elbow := skeleton.find_bone(prefix+"ForeArm")
		var hand := skeleton.find_bone(prefix+"Hand")
		var a := skeleton.get_bone_global_pose(arm).origin
		var b := skeleton.get_bone_global_pose(elbow).origin
		var c := skeleton.get_bone_global_pose(hand).origin
		var target := Vector3(side*grip.x,grip.y,grip.z)/scale
		var u := a.distance_to(b)
		var v := b.distance_to(c)
		var direction := a.direction_to(target)
		var length := clampf(a.distance_to(target),absf(u-v)+0.001,u+v-0.001)
		var along := (u*u-v*v+length*length)/(2*length)
		var out := Vector3(side*0.4,-1,0).slide(direction).normalized()
		var joint := direction*along+out*sqrt(maxf(0,u*u-along*along))
		_turn(arm,b-a,joint)
		var forearm := skeleton.get_bone_global_pose(hand).origin-a-joint
		_turn(elbow,forearm,direction*length-joint)
