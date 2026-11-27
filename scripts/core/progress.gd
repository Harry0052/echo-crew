class_name Progress
extends RefCounted
## SaveV1: the rooms solved (fewest loops, medal, best solution), the loop in
## progress in each room, the crew colour. Nothing personal is stored.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and EchoBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"echo": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("echo")) != TYPE_DICTIONARY:
		d["echo"] = {}
	var b := EchoBook.new(GameData.db(), d["echo"])
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in b.s["solved"]:
			if not (d["completed_level_ids"] as Array).has(str(id)):
				(d["completed_level_ids"] as Array).append(str(id))


static func book(d: Dictionary) -> EchoBook:
	return EchoBook.new(GameData.db(), d["echo"])
