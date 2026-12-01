extends RefCounted

const PATH := "res://assets/world/bridge_road_alignments.json"
static var _layouts: Dictionary = {}
static var _loaded := false

static func layouts() -> Dictionary:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(PATH):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if data is Dictionary:
				for name in data:
					var entry: Dictionary = data[name]
					var points := PackedVector2Array()
					for point in entry.points:
						points.append(Vector2(point[0], point[1]))
					_layouts[name] = {
						"center": Vector2(entry.center[0], entry.center[1]),
						"deck_index": int(entry.deck_index),
						"points": points,
					}
	return _layouts
