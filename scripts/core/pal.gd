class_name Pal
extends RefCounted
## Tower Toss palette. The four blueprint tokens are STEEL, HONEY, CORAL and
## CLOUD; everything else is derived to sit with them.

const STEEL := Color("4B5C71")
const HONEY := Color("E7B96D")
const CORAL := Color("E97C68")
const CLOUD := Color("E9F0ED")

const INK := Color("22303F")
const INK_SOFT := Color("4A5A6B")
const WHITE := Color("FFFFFF")
const STEEL_DEEP := Color("34414F")
const STEEL_SOFT := Color("7D8FA3")
const HONEY_DEEP := Color("8F6516")
const CORAL_DEEP := Color("B4483A")
const MINT := Color("4FB79A")
const PAPER := Color("F7FAF8")
const SHADOW := Color(0.1, 0.14, 0.2, 0.25)


static func ui() -> Dictionary:
	return {
		"bg": CLOUD,
		"surface": WHITE,
		"surface_alt": PAPER,
		"primary": HONEY,
		"on_primary": INK,
		"accent": STEEL,
		"on_accent": WHITE,
		"text": INK,
		"text_dim": INK_SOFT,
		"danger": CORAL_DEEP,
		"success": MINT,
		"outline": Color(0.13, 0.19, 0.25, 0.16),
	}
