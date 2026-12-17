extends Node3D
# A low pass over the western surf. No solids on the beach, piers or road.
const Ship := preload("res://orbit/ship.gd")
const Family := preload("res://orbit/family.gd")
const Props := preload("res://orbit/props.gd")
const SITE := Vector2(-94,99)
var craft: Ship
var visitor: Family
var mail: Array[Node3D] = []
var nearby := false

func update(g: Node) -> void:
	var dist: float = g.pos.distance_to(SITE)
	visible = dist<102 and g.life.inside.is_empty()
	nearby = visible and dist<16 and not g.riding
	if not visible: return
	if not craft:
		craft = Ship.new()
		add_child(craft)
		craft.build()
		visitor = Family.new()
		add_child(visitor)
		visitor.build(g.fleet.catalog,1)
		visitor.position = g.ground(SITE)+Vector3.UP*0.04
		var envelope := Props.make(0)
		for j in 4:
			var note := Props.node(self,envelope,Vector3.ZERO)
			note.scale *= 0.53
			mail.append(note)
	var t: float = g.clock
	var aim := Vector3(SITE.x,0,SITE.y)
	craft.position = aim+Vector3(sin(t*0.35)*6,6.1+sin(t*0.74)*0.51,13.4+cos(t*0.39)*2.1)
	craft.rotation = Vector3(sin(t)*0.063,t*0.37,cos(t*0.52)*0.1)
	var delta: Vector2 = g.pos-SITE
	if dist<38: visitor.pose(delta,0,t,"wave" if nearby else "idle")
	for i in 4:
		var s := fposmod(t*0.2+i*0.25,1.0)
		var paper := mail[i]
		paper.position = (aim+Vector3(0,2.1,1.8)).lerp(craft.position,s)+Vector3(sin(s*8)*1.3,1.65*sin(PI*s),0)
		paper.rotation = Vector3(0,t*2+s,sin(s*6)*0.6)
