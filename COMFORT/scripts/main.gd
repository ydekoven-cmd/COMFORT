extends Node3D
# Main level: builds the arena, lights, player, bots, pillows and dummies.

const PlayerScript = preload("res://scripts/player.gd")
const PillowScript = preload("res://scripts/pillow.gd")
const DummyScript = preload("res://scripts/dummy.gd")
const BotScript = preload("res://scripts/bot.gd")


func _ready() -> void:
	_build_environment()
	_build_arena()

	var player := PlayerScript.new()
	player.position = Vector3(0, 1, 9)
	player.spawn_point = player.position   # where we respawn
	add_child(player)

	# Two bots to fight (they wait until you get close)
	for bot_x in [-7.0, 7.0]:
		var bot := BotScript.new()
		bot.position = Vector3(bot_x, 1, -5)
		bot.spawn_point = bot.position
		add_child(bot)

	# Pillows near the player's starting spot
	for x in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		var pillow := PillowScript.new()
		pillow.position = Vector3(x, 1.0, 6.0)
		add_child(pillow)

	# Training dummies to knock over
	for i in range(5):
		var dummy := DummyScript.new()
		dummy.position = Vector3(-6.0 + i * 3.0, 1.0, -11.0)
		add_child(dummy)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.8, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_arena() -> void:
	# Floor
	_add_block(Vector3(0, -0.5, 0), Vector3(30, 1, 30), Color(0.85, 0.7, 0.9))
	# Walls
	var wall_color := Color(0.95, 0.9, 0.7)
	_add_block(Vector3(0, 2, -15), Vector3(30, 4, 1), wall_color)
	_add_block(Vector3(0, 2, 15), Vector3(30, 4, 1), wall_color)
	_add_block(Vector3(15, 2, 0), Vector3(1, 4, 30), wall_color)
	_add_block(Vector3(-15, 2, 0), Vector3(1, 4, 30), wall_color)
	# Cardboard-box style obstacles and a low platform to jump on
	var box_color := Color(0.75, 0.55, 0.35)
	_add_block(Vector3(-6, 0.75, 0), Vector3(2, 1.5, 2), box_color)
	_add_block(Vector3(6, 0.5, 1.25), Vector3(3, 1, 1.5), box_color)
	_add_block(Vector3(0, 0.25, 0), Vector3(5, 0.5, 3), Color(0.9, 0.5, 0.5))


# Helper: makes a solid, visible box (mesh + collision) at a position.
func _add_block(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos

	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)

	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)

	add_child(body)
