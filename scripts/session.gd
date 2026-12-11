extends Node
## Session config that survives scene changes (no accounts, no server).

enum Mode { LOCAL, HOST, CLIENT }

var mode: int = Mode.LOCAL
var players_expected: int = 2
var difficulty: int = 1
var room_code: String = ""
var story_id: String = ""
var last_result: Dictionary = {}

func make_room_code() -> String:
	var digits := ""
	for i in 4:
		digits += str(randi() % 10)
	room_code = digits
	return room_code

func reset() -> void:
	last_result = {}
