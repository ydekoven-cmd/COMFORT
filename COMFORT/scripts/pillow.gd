extends RigidBody3D
# A pillow: can be picked up, thrown, and knocks back whatever it hits.

const KNOCKBACK_FORCE := 9.0   # push strength (bigger = sillier)
const DAMAGE := 8.0
const MIN_HIT_SPEED := 4.0     # slow pillows don't count as a hit
const HIT_WINDOW_MSEC := 3000  # after a throw, it can score one hit for this long

var held := false
var thrower: Node = null
var _last_velocity := Vector3.ZERO
var _hit_until_msec := 0
var _ignore_thrower_until_msec := 0


func _ready() -> void:
	add_to_group("pillow")
	mass = 0.5
	linear_damp = 0.1
	angular_damp = 1.0
	contact_monitor = true
	max_contacts_reported = 4
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC

	var pm := PhysicsMaterial.new()
	pm.bounce = 0.4
	pm.friction = 0.8
	physics_material_override = pm

	var size := Vector3(0.7, 0.25, 0.5)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.95)
	mesh.material = mat
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	add_child(shape)

	body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	# Remember last frame's speed: by the time a hit is reported, the
	# physics engine has already slowed us down.
	if not held:
		_last_velocity = linear_velocity


func pick_up() -> void:
	held = true
	freeze = true
	collision_layer = 0
	collision_mask = 0


# from_node = who threw it (so it doesn't hit its own thrower right away)
func throw(start: Vector3, velocity: Vector3, from_node: Node = null) -> void:
	held = false
	thrower = from_node
	global_position = start
	collision_layer = 1
	collision_mask = 1
	freeze = false
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_hit_until_msec = Time.get_ticks_msec() + HIT_WINDOW_MSEC
	_ignore_thrower_until_msec = Time.get_ticks_msec() + 400


func _on_body_entered(body: Node) -> void:
	var now := Time.get_ticks_msec()
	if held or now > _hit_until_msec:
		return
	if not body.is_in_group("hittable"):
		return
	if body == thrower and now < _ignore_thrower_until_msec:
		return
	var speed := _last_velocity.length()
	if speed < MIN_HIT_SPEED:
		return

	var dir := Vector3(_last_velocity.x, 0, _last_velocity.z).normalized()
	var strength := clampf(speed / 15.0, 0.5, 1.5)
	body.call("take_hit", dir, KNOCKBACK_FORCE * strength, DAMAGE * strength)
	_hit_until_msec = 0   # one hit per throw
