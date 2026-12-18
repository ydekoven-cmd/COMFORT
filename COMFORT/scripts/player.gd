extends "res://scripts/fighter.gd"
# First-person player: move, jump, look, pick up/throw pillows, swing weapons.
# Movement speed is NEVER affected by what you carry.

const SPEED := 5.0
const JUMP_VELOCITY := 6.5
const MOUSE_SENSITIVITY := 0.002
const PICKUP_RANGE := 3.0
const THROW_SPEED := 22.0

# Weapon stats. To add a weapon, add an entry here and to WEAPON_ORDER.
#  damage / knockback = how hard it hits
#  cooldown = seconds between swings, windup = seconds before the hit lands
#  reach = how far it hits, shake = screen shake on hit
#  blade / head = sizes of the pieces that make up the toy weapon
const WEAPONS := {
	"Foam Sword": {
		"damage": 15.0, "knockback": 11.0, "cooldown": 0.4, "windup": 0.1,
		"reach": 2.7, "shake": 0.3, "color": Color(0.3, 0.8, 1.0),
		"blade": Vector3(0.12, 1.1, 0.12), "head": Vector3.ZERO,
	},
	"Inflatable Hammer": {
		"damage": 30.0, "knockback": 20.0, "cooldown": 1.0, "windup": 0.22,
		"reach": 2.9, "shake": 0.8, "color": Color(1.0, 0.4, 0.7),
		"blade": Vector3(0.08, 0.9, 0.08), "head": Vector3(0.5, 0.4, 0.4),
	},
}
const WEAPON_ORDER := ["Foam Sword", "Inflatable Hammer"]
const BuilderScript = preload("res://scripts/builder.gd")

var camera: Camera3D
var held_pillow: RigidBody3D = null
var weapon_pivot: Node3D
var weapon_index := 0
var next_swing_msec := 0
var shake := 0.0
var builder: Node3D
var health_label: Label
var build_label: Label
var status_label: Label
var hurt_overlay: ColorRect


func _ready() -> void:
	add_to_group("player")
	_build_body(Color(0.3, 0.6, 1.0), false)   # false = we can't see our own body

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.6, 0)
	camera.current = true
	add_child(camera)

	builder = BuilderScript.new()
	builder.player = self
	add_child(builder)

	weapon_pivot = Node3D.new()
	weapon_pivot.position = Vector3(0.45, -0.45, -0.7)
	camera.add_child(weapon_pivot)
	_select_weapon(0)

	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	hurt_overlay = ColorRect.new()
	hurt_overlay.color = Color(1, 0, 0, 0)
	hurt_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hurt_overlay)

	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cross)

	var help := Label.new()
	help.text = "WASD move | Space jump | Mouse look\nClick: swing weapon (or throw pillow if holding one)\nE pick up pillow | 1 / 2 switch weapon | B build mode\nR reset | Esc free mouse"
	help.position = Vector2(16, 16)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(help)

	health_label = Label.new()
	health_label.position = Vector2(16, 110)
	health_label.add_theme_font_size_override("font_size", 24)
	health_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(health_label)

	build_label = Label.new()
	build_label.position = Vector2(16, 150)
	build_label.add_theme_font_size_override("font_size", 20)
	build_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_label.visible = false
	layer.add_child(build_label)

	status_label = Label.new()
	status_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 40)
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.visible = false
	layer.add_child(status_label)


# Builds the toy weapon in front of the camera.
func _select_weapon(index: int) -> void:
	weapon_index = index
	for child in weapon_pivot.get_children():
		child.queue_free()
	var w: Dictionary = WEAPONS[WEAPON_ORDER[index]]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = w["color"]

	var blade_size: Vector3 = w["blade"]
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = blade_size
	blade_mesh.material = mat
	var blade := MeshInstance3D.new()
	blade.mesh = blade_mesh
	blade.position = Vector3(0, blade_size.y / 2.0, 0)
	weapon_pivot.add_child(blade)

	var head_size: Vector3 = w["head"]
	if head_size != Vector3.ZERO:
		var head_mesh := BoxMesh.new()
		head_mesh.size = head_size
		head_mesh.material = mat
		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		head.position = Vector3(0, blade_size.y + head_size.y / 2.0, 0)
		weapon_pivot.add_child(head)

	weapon_pivot.rotation = Vector3(deg_to_rad(20), 0, 0)
	weapon_pivot.visible = held_pillow == null and not builder.active


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)

	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if event.button_index == MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if builder.active:
				builder.place()
			elif held_pillow != null:
				_throw_pillow()
			else:
				_swing()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			builder.remove()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and builder.active:
			builder.cycle_piece(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and builder.active:
			builder.cycle_piece(1)

	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			_pick_up_pillow()
		elif event.physical_keycode == KEY_B:
			_toggle_build_mode()
		elif event.physical_keycode == KEY_Q and builder.active:
			builder.rotate_piece()
		elif event.physical_keycode == KEY_1:
			_number_key(0)
		elif event.physical_keycode == KEY_2:
			_number_key(1)
		elif event.physical_keycode == KEY_3:
			_number_key(2)
		elif event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		elif event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# Number keys pick a build piece in build mode, otherwise a weapon.
func _number_key(index: int) -> void:
	if builder.active:
		builder.select_piece(index)
	elif index < WEAPON_ORDER.size():
		_select_weapon(index)


func _toggle_build_mode() -> void:
	if dead or held_pillow != null:
		return   # put your pillow down (throw it) before building
	builder.set_active(not builder.active)
	weapon_pivot.visible = not builder.active


func _physics_process(delta: float) -> void:
	if dead:
		return

	var input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): input.y += 1.0
	if Input.is_physical_key_pressed(KEY_A): input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): input.x += 1.0
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var jump := JUMP_VELOCITY if Input.is_physical_key_pressed(KEY_SPACE) else 0.0
	_step(direction, SPEED, delta, jump)

	# Keep the held pillow in front of the camera
	if held_pillow != null:
		held_pillow.global_position = camera.global_position + camera.global_transform.basis * Vector3(0.45, -0.35, -0.9)
		held_pillow.global_rotation = camera.global_rotation


func _process(delta: float) -> void:
	super._process(delta)

	# Screen shake
	shake = move_toward(shake, 0.0, delta * 2.0)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.15
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.15

	var protected_text := "   (protected!)" if Time.get_ticks_msec() < protected_until_msec else ""
	health_label.text = "HP: %d   Weapon: %s   Materials: %d%s" % [ceili(health), WEAPON_ORDER[weapon_index], builder.materials, protected_text]
	build_label.visible = builder.active
	if builder.active:
		build_label.text = builder.get_status_text()


# ---------- Weapon swinging ----------

func _swing() -> void:
	var now := Time.get_ticks_msec()
	if dead or now < next_swing_msec:
		return
	var w: Dictionary = WEAPONS[WEAPON_ORDER[weapon_index]]
	next_swing_msec = now + int(float(w["cooldown"]) * 1000.0)

	var tween := create_tween()
	tween.tween_property(weapon_pivot, "rotation:x", deg_to_rad(-100), w["windup"])
	tween.tween_callback(_apply_swing_hits.bind(w))
	tween.tween_property(weapon_pivot, "rotation:x", deg_to_rad(20), 0.25)


# Hits everything inside a cone in front of the camera.
func _apply_swing_hits(w: Dictionary) -> void:
	if dead:
		return
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var hit_something := false

	for node in get_tree().get_nodes_in_group("hittable"):
		if node == self:
			continue
		var target := node as Node3D
		var center := target.global_position
		if node is CharacterBody3D:
			center.y += 0.9   # aim at the middle of the body, not the feet
		var to := center - origin
		var dist := to.length()
		if dist > float(w["reach"]) or dist < 0.01:
			continue
		if forward.dot(to / dist) < 0.5:   # must be roughly in front of us
			continue
		target.call("take_hit", flat, w["knockback"], w["damage"])
		hit_something = true

	if hit_something:
		shake = maxf(shake, w["shake"])


# ---------- Pillows ----------

func _pick_up_pillow() -> void:
	if dead or held_pillow != null or builder.active:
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
		weapon_pivot.visible = false


func _throw_pillow() -> void:
	if dead or held_pillow == null:
		return
	var forward := -camera.global_transform.basis.z
	var aim := (forward + Vector3.UP * 0.1).normalized()
	var start := camera.global_position + forward * 0.8
	var inherit := Vector3(velocity.x, 0, velocity.z)  # thrown pillows keep your running speed
	held_pillow.throw(start, aim * THROW_SPEED + inherit, self)
	held_pillow = null
	weapon_pivot.visible = true


# ---------- Reactions (called by fighter.gd) ----------

func _on_hurt(_damage: float, _force: float) -> void:
	shake = maxf(shake, 0.6)
	hurt_overlay.color.a = 0.4
	create_tween().tween_property(hurt_overlay, "color:a", 0.0, 0.3)


func _on_died() -> void:
	builder.set_active(false)
	if held_pillow != null:
		held_pillow.throw(global_position + Vector3(0, 1.2, 0), Vector3.ZERO, null)
		held_pillow = null
	weapon_pivot.visible = true
	status_label.text = "KNOCKED OUT!\nRespawning..."
	status_label.visible = true


func _on_respawned() -> void:
	status_label.visible = false
