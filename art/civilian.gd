extends "res://assets/characters/psx_creator/character.gd"

const PALETTE := ["e96572","4cd4be","9d85cb","f4bd54","f7dfba","4e86bc","afebdc"]
const DENIM := ["223452","3a5479","9a5849","e5c489"]
var previous := -1.0

func configure(catalog: RefCounted,id: int,role: String) -> void:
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
	dress({"body":"woman_1" if woman else "man_2","pieces":pieces})
	# Bone hitboxes belong to the creator demo. Leonida owns hit resolution.
	for attachment in skeleton.find_children("*","BoneAttachment3D",true,false):
		attachment.free()
	var atlas := load(DIR+"atlas.png") as Texture2D
	for part: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",true,false):
		var tint := Color.WHITE
		if part.material_override is BaseMaterial3D: tint = part.material_override.albedo_color
		part.material_override = catalog.ink(atlas,tint)
	scale = Vector3.ONE*(0.985+0.014*(id%4))
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.advance(0)
	player.seek(fmod(id*0.13,player.current_animation_length),true)

func _exit_tree() -> void:
	if DisplayServer.get_name()=="headless" and skeleton:
		for part: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",true,false):
			var old := part.mesh
			if old: part.mesh = null

func animate(direction: Vector2,speed: float,clock: float,action: String) -> void:
	var dt := clampf(clock-previous,0,0.1)
	if direction.length_squared()>0.0001:
		var angle := atan2(direction.x,direction.y)
		rotation.y = angle if previous<0 else lerp_angle(rotation.y,angle,1.0-exp(-dt*15.0))
	previous = clock
	if action.is_empty(): action = "run" if speed>3.9 else ("walk" if speed>0.1 else "idle")
	if action!=playing: play(action)
	var rate := 1.0
	if action=="walk": rate = clampf(speed/1.55,0.75,1.55)
	if action=="run": rate = clampf(speed/5.1,0.8,1.4)
	player.advance(dt*rate)
