extends CharacterBody3D
# Base class for anything that fights (the player and the bots).
# Handles: health, knockback, death, respawning and respawn protection.
# Player and bots both "extend" this, so they all get hit the same way.

const GRAVITY := 22.0
const MAX_HEALTH := 100.0
const GROUND_ACCEL := 35.0        # how quickly walking speed changes on the ground
const AIR_ACCEL := 10.0           # steering in the air
const KNOCK_DECAY_GROUND := 20.0  # how fast knockback slows down on the ground
const KNOCK_DECAY_AIR := 4.0      # in the air you fly further
const RESPAWN_DELAY := 3.0
const PROTECTION_MSEC := 2000     # invulnerable time after respawning

var health := MAX_HEALTH
var dead := false
var spawn_point := Vector3.ZERO
var walk_velocity := Vector3.ZERO   # movement from walking
var knockback := Vector3.ZERO       # movement from being hit
var protected_until_msec := 0
var show_body := true
var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var base_color := Color.WHITE


# Call this from _ready() of the player / bot to create the body.
func _build_body(color: Color, visible_body: bool) -> void:
	add_to_group("hittable")
	add_to_group("fighter")
	base_color = color
	show_body = visible_body

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)

	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.8
	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = color
	mesh.material = body_mat
	body_mesh = MeshInstance3D.new()
	body_mesh.mesh = mesh
	body_mesh.position = Vector3(0, 0.9, 0)
	body_mesh.visible = visible_body
	add_child(body_mesh)


# Moves the fighter. direction = where they want to walk (flat, length 0 to 1).
# jump_velocity > 0 makes them jump if standing on the ground.
func _step(direction: Vector3, speed: float, delta: float, jump_velocity: float = 0.0) -> void:
	if is_on_floor():
		if jump_velocity > 0.0:
			velocity.y = jump_velocity
	else:
		velocity.y -= GRAVITY * delta

	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	walk_velocity = walk_velocity.move_toward(direction * speed, accel * delta)

	var decay := KNOCK_DECAY_GROUND if is_on_floor() else KNOCK_DECAY_AIR
	knockback = knockback.move_toward(Vector3.ZERO, decay * delta)

	velocity.x = walk_velocity.x + knockback.x
	velocity.z = walk_velocity.z + knockback.z
	move_and_slide()


# Anything that hits a fighter calls this.
# dir = direction to push (flat), force = how hard, damage = health lost.
func take_hit(dir: Vector3, force: float, damage: float) -> void:
	if dead or Time.get_ticks_msec() < protected_until_msec:
		return
	health -= damage
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	knockback = (knockback + flat * force).limit_length(25.0)
	velocity.y = maxf(velocity.y, force * 0.45)   # pop up into the air
	_flash()
	_on_hurt(damage, force)
	if health <= 0.0:
		_die()


func _flash() -> void:
	body_mat.albedo_color = Color.WHITE
	create_tween().tween_property(body_mat, "albedo_color", base_color, 0.25)


func _die() -> void:
	dead = true
	visible = false
	collision_layer = 0
	velocity = Vector3.ZERO
	knockback = Vector3.ZERO
	walk_velocity = Vector3.ZERO
	_on_died()
	await get_tree().create_timer(RESPAWN_DELAY).timeout
	_respawn()


func _respawn() -> void:
	global_position = spawn_point
	health = MAX_HEALTH
	dead = false
	visible = true
	collision_layer = 1
	protected_until_msec = Time.get_ticks_msec() + PROTECTION_MSEC
	_on_respawned()


# Blink while protected so everyone can see it.
func _process(_delta: float) -> void:
	if show_body and body_mesh != null:
		if Time.get_ticks_msec() < protected_until_msec:
			body_mesh.visible = (Time.get_ticks_msec() / 100) % 2 == 0
		else:
			body_mesh.visible = true


# Hooks: the player and bots override these to react.
func _on_hurt(_damage: float, _force: float) -> void:
	pass

func _on_died() -> void:
	pass

func _on_respawned() -> void:
	pass
