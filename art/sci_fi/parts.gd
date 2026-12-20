extends RefCounted
const SLOTS := ["Cockpit","Wings","Turbines","Warp coil","Livery","Tractor","Shield","Pulse","Rift tether"]
const OPTIONS := [["Bubble","Survey"],["Kite","Delta"],["Cruise","Sprint"],["Stock","Slipstream"],
	["Coral","Lagoon","Grape","Lemon"],["Short","Long"],["Light","Heavy"],["Single","Twin"],["Stock","Stabilized"]]
const HINTS := ["Survey raises the flight camera","Delta turns faster","Sprint raises top speed",
	"Slipstream shortens transit","Paint and stripe color","Long collects cargo from 18 m",
	"Heavy uses less charge but weighs more","Twin pulse clears two layers","Stabilized eases descent"]
const PAINT := ["ff6851","24c4cc","ab78fd","ffce44"]
var items: Array[int] = [0,0,0,0,0,0,0,0,0]

func change(slot: int, delta: int) -> void:
	items[slot] = posmod(items[slot]+delta,OPTIONS[slot].size())

func speed() -> float:
	return 28.0+items[2]*10-items[6]*3

func turn() -> float:
	return 1.65+items[1]*0.75-items[2]*0.14

func reach() -> float:
	return 7.0+items[5]*11

func transit_time() -> float:
	return 5.5-items[3]*2
