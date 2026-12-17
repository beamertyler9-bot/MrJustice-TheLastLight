extends Node3D
## Draws enemy spells with Mr. Justice's own spell effects (spell_presentation.gd): the
## same projectiles and trails, sigils, impact bursts and sky strikes. It keeps a
## presentation of its own so enemy spells animate whether or not the hero can use magic
## yet, and never touch his effect budget.

const Presentation = preload("res://scripts/spell_presentation.gd")

var game
var presentation
var _bolts: Array = []

static func of(owner_game) -> Node3D:
	if owner_game == null or not is_instance_valid(owner_game): return null
	var host: Node3D = owner_game.get_node_or_null("EnemySpellHost")
	if host == null:
		host = load("res://scripts/enemy_spell_host.gd").new()
		host.name = "EnemySpellHost"
		host.game = owner_game
		owner_game.add_child(host)
	return host

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	presentation = Presentation.new()
	presentation.setup(self)

## A projectile for a spell, already placed at its start.
func bolt(spell: Dictionary, at: Vector3) -> Node3D:
	var node: Node3D = presentation.projectile_node(spell)
	if node == null: return null
	node.global_position = at
	_bolts.append({"node": node, "age": 0.0})
	return node

func glyph(at: Vector3, spell: Dictionary, kind: String, life: float, radius: float) -> Node3D:
	return presentation.glyph(at, spell, kind, life, radius)

func sky_strike(ground: Vector3, spell: Dictionary, life: float) -> Node3D:
	return presentation.sky_strike(ground + Vector3.UP * 9.0, ground, spell, life, 1.0)

func _process(dt: float) -> void:
	if dt <= 0.0: return
	for i in range(_bolts.size() - 1, -1, -1):
		var entry: Dictionary = _bolts[i]
		var node: Variant = entry.node
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			_bolts.remove_at(i); continue
		entry.age = float(entry.age) + dt
		presentation.animate_projectile({"node": node, "position": node.global_position, "age": entry.age}, dt)
	presentation.tick(dt)

func _exit_tree() -> void:
	if presentation != null: presentation.clear()
