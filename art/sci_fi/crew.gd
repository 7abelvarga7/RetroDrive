extends Node3D
# The existing civilian skeleton supplies the body, shoes, garments and clips.
# The sculpted heads use local coordinates on the animated head joint.
const Art := preload("res://art/sci_fi/ink_mesh.gd")
const Rig := preload("res://art/civilian.gd")
const NAMES := ["RICK","MORTY","SUMMER","JERRY","BETH","SPACE BETH"]
const TOP := ["86e5e9","ffdd33","ed64ae","526532","ee4562","39384e"]
const BOTTOM := ["684736","385994","f7f3ed","426277","234980","28293c"]
const HAIR := ["a8e7ff","674338","c9762c","633f3d","ffdb68","f8ce59"]
const SIZE := [1.08,0.79,0.96,1.0,0.98,1.0]
const SKIN := Color("f6c4a4")
const INK := Color("322439")
const PAPER := Color("fff7ec")
var rig := Rig.new()
var who := 0
var eyes: MeshInstance3D
var jaw: MeshInstance3D
var blink := 0.0
var acting := ""
var base_scale := Vector3.ONE

func build(bank: RefCounted,id: int) -> void:
	who = id
	name = NAMES[id].replace(" ","")
	var lady := id in [2,4,5]
	var clothes := [["woman_tank_top" if id==2 else "woman_hoodie",TOP[id]],
		["woman_jeans",BOTTOM[id]],["woman_trainers","fbf8de"]] if lady else [
		["man_tee",TOP[id]],["man_jeans",BOTTOM[id]],["man_boots","282037" if id!=1 else "f4f4ef"]]
	if id==0: clothes.append(["man_jacket","fffcf3"])
	var colors := {"skin":SKIN,"shirt":Color(TOP[id]),"pants":Color(BOTTOM[id]),"hair":Color(HAIR[id]),"shoes":INK}
	add_child(rig)
	rig.configure(bank,16 if lady else 1,"cast",{"palette":colors,"look":0,"hair":0,"pieces":clothes})
	rig.idle_phase = 1.37*id
	base_scale = Vector3(1.0 if id!=0 else 0.92,1.0,1.0)*float(SIZE[id])
	scale = base_scale
	var skull := attach("Head")
	var hair := Color(HAIR[id])
	var skin := Color("e6c6b7") if id==0 else SKIN
	var b := Art.new()
	var center := Vector3(0,0.145,0.022)
	var wide := 0.223 if id==1 else 0.183
	var high := 0.264 if id==0 else 0.220
	b.ball(center,Vector3(wide,high,wide),skin,18,12)
	b.ball(center+Vector3(0,high*0.49,-0.052),Vector3(wide+0.013,high*0.66,wide*0.93),hair,16)
	if id==0:
		# An uneven fan of swept blue tufts and a continuous brow.
		for i in 13:
			var a := lerpf(-2.01,2.01,i/12.0)
			var n := Vector3(sin(a),cos(a),-0.19)
			b.tube(center+n*0.155,center+n*(0.39+0.052*sin(i*4.2)),0.089,hair,0.003,6)
		for side in [-1,1]:
			b.tube(center+Vector3(side*0.09,0.07,-0.09),center+Vector3(side*0.23,0.20,-0.27),0.11,hair,0.006,6)
		b.tube(Vector3(-0.163,0.25,0.208),Vector3(0.163,0.25,0.208),0.025,hair)
	elif id==2:
		b.ball(Vector3(0.06,0.32,-0.202),Vector3(0.095,0.075,0.072),Color("fca589"))
		b.ball(Vector3(0.128,0.18,-0.342),Vector3(0.125,0.294,0.132),hair,12,10)
	elif id>=4:
		for s in [-1,1]:
			if id==5 and s==1: continue
			b.ball(Vector3(s*0.151,0.117,-0.068),Vector3(0.088,0.259,0.13),hair)
		if id==5:
			b.tube(Vector3(-0.16,0.36,-0.015),Vector3(0.16,0.286,0.12),0.037,Color("53def7"))
			b.tube(Vector3(0.136,0.003,0.15),Vector3(0.123,0.125,0.179),0.014,INK)
			b.tube(Vector3(0.193,0.122,0.046),Vector3(0.193,0.065,0.046),0.023,Color("68f6fc"))
	elif id==1:
		b.ball(Vector3(0,0.25,-0.037),Vector3(0.231,0.141,0.233),hair,16)
	else:
		for i in 5:
			b.ball(Vector3((i-2)*0.069,0.304-absf(i-2)*0.026,0.093),Vector3(0.082,0.066,0.084),hair)
	for s in [-1,1]:
		b.ball(Vector3(s*wide,0.113,0.039),Vector3(0.035,0.05,0.03),skin)
		if id!=0: b.tube(Vector3(s*0.034,0.25,wide+0.02),Vector3(s*0.14,0.242,wide),0.009,hair)
	var nose := Vector3(0,0.105,wide+0.062)
	b.ball(nose,Vector3(0.034,0.046,0.044 if id!=0 else 0.079),skin)
	if id==0: b.ball(Vector3(-0.05,-0.029,0.211),Vector3(0.016,0.042,0.013),Color("9cc877"))
	b.make(skull)
	var face := Art.new()
	for side in [-1,1]:
		var p := Vector3(side*0.082,0,0)
		face.ball(p,Vector3(0.082,0.087,0.061),INK)
		face.ball(p+Vector3.BACK*0.005,Vector3(0.079,0.084,0.062),PAPER)
		face.ball(p+Vector3(-side*0.012,0,0.065),Vector3.ONE*0.014,INK,7,5)
		if lady:
			for i in 3:
				var d := Vector3((i-1)*0.46*side,1,0).normalized()
				face.tube(p+d*0.081,p+d*0.106,0.006,INK,0.003,4)
	eyes = face.make(skull,Vector3(0,0.162,wide-0.006))
	var lip := Art.new()
	lip.ball(Vector3.ZERO,Vector3(0.068,0.011,0.013),Color("b63654") if lady else INK)
	jaw = lip.make(skull,Vector3(0,0.037,wide+0.008))
	var kit := Art.new()
	if id==0:
		for side in [-1,1]:
			kit.box(Vector3(side*0.133,0.052,0.017),Vector3(0.107,0.585,0.239),PAPER,Basis(Vector3.BACK,side*0.10))
		kit.box(Vector3(0,0.162,0.156),Vector3(0.169,0.442,0.047),Color(TOP[0]))
		kit.box(Vector3(0,-0.056,0.181),Vector3(0.206,0.049,0.025),INK)
		kit.box(Vector3(0,-0.056,0.201),Vector3(0.061,0.054,0.018),Color("ffcf53"))
		kit.box(Vector3(0.13,0.271,0.151),Vector3(0.067,0.084,0.016),Color("69e2e8"))
	if id==3: kit.box(Vector3(0,0.173,0.01),Vector3(0.353,0.059,0.252),Color("c4b175"))
	if id==5:
		for s in [-1,1]: kit.box(Vector3(0.216*s,0.353,0),Vector3(0.139,0.129,0.26),Color("626284"))
		kit.box(Vector3(0,0.002,0),Vector3(0.362,0.09,0.251),INK)
		kit.box(Vector3(0,0.002,0.137),Vector3(0.12,0.056,0.057),Color("889d9c"))
		kit.box(Vector3(0,0.214,0.124),Vector3(0.063,0.54,0.048),Color("a57e64"),Basis(Vector3.BACK,0.55))
	if not kit.points.is_empty(): kit.make(attach("Spine"))
	pose(Vector2.DOWN,0,0,"idle")

func attach(joint: String) -> BoneAttachment3D:
	var slot := BoneAttachment3D.new()
	rig.skeleton.add_child(slot)
	slot.bone_name = joint
	return slot

func pose(face: Vector2,speed: float,time: float,action := "",jump := 0.0) -> void:
	acting = action
	rig.animate(face,speed,time,action,false,jump>0.04)
	blink = fposmod(time+who*0.56,3.8+who*0.19)
	eyes.scale.y = 0.12 if blink<0.09 else 1.0
	jaw.scale.y = 1.2+absf(sin(time*13))*2.4 if action=="talk" else 1.0
	rig.rotation.z = 0.027*sin(time*4) if action=="wave" else 0.0
	rig.rotation.x = -minf(0.19,jump*0.13)
