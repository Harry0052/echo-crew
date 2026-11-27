class_name Pal
extends RefCounted
## Echo Crew palette. The four blueprint tokens are SLATE, CYAN, GOLD and ICE;
## everything else is derived to sit with them. Switch groups also carry their
## own shapes (circle, triangle, square), never colour alone.

const SLATE := Color("24344B")
const CYAN := Color("67C5E8")
const GOLD := Color("F4C66A")
const ICE := Color("DDE5E9")

const INK := Color("EEF3F6")          # text on the dark background
const INK_SOFT := Color("A9BACB")
const INK_DARK := Color("172234")     # text on light chips and gold buttons
const SLATE_DEEP := Color("1A2638")
const SLATE_SOFT := Color("2E4260")
const SLATE_PALE := Color("3D5578")
const FLOOR := Color("2B3D57")
const FLOOR_LINE := Color("34496A")
const WALL := Color("4A6488")
const WALL_TOP := Color("5E7BA3")
const CYAN_DEEP := Color("2F8DB4")
const GOLD_DEEP := Color("C9952F")
const CORAL := Color("F2907E")
const MINT := Color("7FD8B0")
const CRATE := Color("C79A6B")
const CRATE_DEEP := Color("8E6A45")
const WHITE := Color("FFFFFF")
const SHADOW := Color("0E1624")

## The three switch groups: colour and shape.
const GROUP_COLOR := {"A": Color("F4C66A"), "B": Color("7FD8B0"), "C": Color("F2907E")}
const GROUP_SHAPE := {"A": "circle", "B": "triangle", "C": "square"}
const MEDAL := {"gold": Color("F4C66A"), "silver": Color("C9D3DC"), "bronze": Color("D9925A")}


static func ui() -> Dictionary:
	return {
		"bg": SLATE,
		"surface": SLATE_SOFT,
		"surface_alt": SLATE_PALE,
		"primary": GOLD,
		"on_primary": INK_DARK,
		"accent": CYAN,
		"on_accent": INK_DARK,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL,
		"success": MINT,
		"outline": Color(1, 1, 1, 0.16),
	}
