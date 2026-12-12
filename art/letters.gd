extends RefCounted
# Five columns of seven bits. Also used for the painted storefronts.
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,:!?+-/$'()%<>*&"
const GLYPHS := [
	"7e0909097e","7f49494936","3e41414122","7f4141221c","7f49494941","7f09090901",
	"3e41495172","7f0808087f","41417f4141","2040413f01","7f08142241","7f40404040",
	"7f020c027f","7f0408107f","3e4141413e","7f09090906","3e4151215e","7f09192946",
	"4649494931","01017f0101","3f4040403f","1f2040201f","7f2018207f","6314081463",
	"0304780403","6151494543","3e5149453e","00427f4000","6249514946","2241494936",
	"1814127f10","2745454539","3e49494932","0109710503","3649494936","264949493e",
	"0000000000","0060600000","0040200000","0036360000","00005f0000","0201510906",
	"08083e0808","0808080808","6010080403","244a7f5224","0000030000","001c224100",
	"0041221c00","6313086463","0814224100","0041221408","14083e0814","3649552250"]
static func column(ch: String, i: int) -> int:
	var index := CHARS.find(ch)
	if index < 0:
		return 0
	return GLYPHS[index].substr(i*2,2).hex_to_int()

const ACCENTED := "ÁÉÍÓÖŐÚÜŰ"
const BASE := "AEIOOOUUU"
const ACUTE := [0,0,4,2,0]
const UMLAUT := [0,2,0,2,0]
const DOUBLE_ACUTE := [4,2,0,4,2]

static func display_column(ch: String, x: int) -> int:
	var index := ACCENTED.find(ch)
	if index < 0:
		return column(ch,x) << 3
	var mark: int = ACUTE[x]
	if ch in "ÖÜ":
		mark = UMLAUT[x]
	elif ch in "ŐŰ":
		mark = DOUBLE_ACUTE[x]
	return (column(BASE[index],x) << 3) | mark
