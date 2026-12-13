extends RefCounted
# Five columns of seven bits. Also used for the painted storefronts.
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,:!?+-/$'()%<>*&"
const GLYPHS := [
	0x7e0909097e,0x7f49494936,0x3e41414122,0x7f4141221c,0x7f49494941,0x7f09090901,
	0x3e41495172,0x7f0808087f,0x41417f4141,0x2040413f01,0x7f08142241,0x7f40404040,
	0x7f020c027f,0x7f0408107f,0x3e4141413e,0x7f09090906,0x3e4151215e,0x7f09192946,
	0x4649494931,0x01017f0101,0x3f4040403f,0x1f2040201f,0x7f2018207f,0x6314081463,
	0x0304780403,0x6151494543,0x3e5149453e,0x00427f4000,0x6249514946,0x2241494936,
	0x1814127f10,0x2745454539,0x3e49494932,0x0109710503,0x3649494936,0x264949493e,
	0x0000000000,0x0060600000,0x0040200000,0x0036360000,0x00005f0000,0x0201510906,
	0x08083e0808,0x0808080808,0x6010080403,0x244a7f5224,0x0000030000,0x001c224100,
	0x0041221c00,0x6313086463,0x0814224100,0x0041221408,0x14083e0814,0x3649552250]
static func column(ch: String, i: int) -> int:
	var index := CHARS.find(ch)
	if index < 0:
		return 0
	return (GLYPHS[index] >> (32-8*i)) & 255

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
