extends CharacterBody3D
# First-person player: move, jump, look, pick up and throw pillows.
# Movement speed is NEVER affected by what you carry.

const SPEED := 9.0
const JUMP_VELOCITY := 8.0
const GRAVITY := 22.0
const MOUSE_SENSITIVITY := 0.0025
const PICKUP_RANGE := 3.0
const THROW_SPEED := 22.0

var camera: Camera3D
var held_pillow: RigidBody3D = null


func _ready() -> void:
	# Body shape (a capsule)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)

	# Camera at head height
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.6, 0)
	camera.current = true
	add_child(camera)

	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cross)

	var help := Label.new()
	help.text = "WASD move | Space jump | Mouse look\nE pick up pillow | Left click throw\nR reset | Esc free mouse"
	help.position = Vector2(16, 16)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(help)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)

	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_throw_pillow()

	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			_pick_up_pillow()
		elif event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		elif event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	# Gravity and jumping
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = JUMP_VELOCITY

	# Walking (instant response, no slowdown from loot)
	var input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): input.y += 1.0
	if Input.is_physical_key_pressed(KEY_A): input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): input.x += 1.0
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	move_and_slide()

	# Keep the held pillow in front of the camera
	if held_pillow != null:
		held_pillow.global_position = camera.global_position + camera.global_transform.basis * Vector3(0.45, -0.35, -0.9)
		held_pillow.global_rotation = camera.global_rotation


func _pick_up_pillow() -> void:
	if held_pillow != null:
		return
	var best: RigidBody3D = null
	var best_dist := PICKUP_RANGE
	for node in get_tree().get_nodes_in_group("pillow"):
		var p := node as RigidBody3D
		if p.held:
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	if best != null:
		best.pick_up()
		held_pillow = best


func _throw_pillow() -> void:
	if held_pillow == null:
		return
	var forward := -camera.global_transform.basis.z
	var aim := (forward + Vector3.UP * 0.1).normalized()
	var start := camera.global_position + forward * 0.8
	var inherit := Vector3(velocity.x, 0, velocity.z)  # thrown pillows keep your running speed
	held_pillow.throw(start, aim * THROW_SPEED + inherit)
	held_pillow = null
