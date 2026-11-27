class_name Progress
extends RefCounted
## SaveV1: each pack's best stable height and score (and its postcard photo's
## file), how often each object has stayed on a tower, the background. Nothing
## personal is stored.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and RecordBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"tower": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("tower")) != TYPE_DICTIONARY:
		d["tower"] = {}
	RecordBook.new(GameData.db(), d["tower"])


static func book(d: Dictionary) -> RecordBook:
	return RecordBook.new(GameData.db(), d["tower"])
