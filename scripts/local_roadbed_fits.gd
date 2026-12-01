extends RefCounted

const DATA := "res://assets/world/roadbed_fits.json"
static var _loaded := false
static var _vertices: Dictionary = {}
static var _cells: Dictionary = {}

static func _load() -> void:
	_loaded = true
	_load_vertices(DATA)
	_load_vertices("res://assets/world/bridge_channel_fits.json")

static func _load_vertices(path: String) -> void:
	if not FileAccess.file_exists(path): return
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not rows is Array: return
	for row in rows:
		var at := Vector2i(int(row[0]), int(row[1]))
		_vertices[at] = float(row[2])
		for corner in [at, at - Vector2i.RIGHT, at - Vector2i.DOWN, at - Vector2i.ONE]:
			_cells[Vector2i((Vector2(corner) / 16.0).floor())] = true


static func height_at(point: Vector2, ground: Callable) -> float:
	if not _loaded: _load()
	var q := point / 3.0
	var at := Vector2i(q.floor())
	if not _cells.has(Vector2i((Vector2(at) / 16.0).floor())): return ground.call(point)
	var f := q - Vector2(at)
	if f.is_zero_approx(): return vertex_height(at, ground)
	var b := vertex_height(at + Vector2i.RIGHT, ground)
	var c := vertex_height(at + Vector2i.DOWN, ground)
	if f.x + f.y <= 1.0:
		var a := vertex_height(at, ground)
		return a * (1.0 - f.x - f.y) + b * f.x + c * f.y
	var d := vertex_height(at + Vector2i.ONE, ground)
	return d * (f.x + f.y - 1.0) + b * (1.0 - f.y) + c * (1.0 - f.x)

static func vertex_height(at: Vector2i, ground: Callable) -> float:
	return float(ground.call(Vector2(at) * 3.0)) + float(_vertices.get(at, 0.0))

static func has_height_page(key: Vector2i) -> bool:
	if not _loaded: _load()
	return _cells.has(key)
