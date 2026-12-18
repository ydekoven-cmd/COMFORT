extends RigidBody3D
# A pillow: can be picked up, thrown, and gives extra knockback on hit.

const KNOCKBACK_BOOST := 9.0   # extra speed given to what we hit (bigger = sillier)
const MIN_HIT_SPEED := 4.0     # slow pillows don't get the boost
const BOOST_WINDOW_MSEC := 3000

var held := false
var _last_velocity := Vector3.ZERO
var _boost_until_msec := 0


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


func throw(start: Vector3, velocity: Vector3) -> void:
	held = false
	global_position = start
	collision_layer = 1
	collision_mask = 1
	freeze = false
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_boost_until_msec = Time.get_ticks_msec() + BOOST_WINDOW_MSEC


func _on_body_entered(body: Node) -> void:
	if held or Time.get_ticks_msec() > _boost_until_msec:
		return
	if not body.is_in_group("dummy"):
		return
	var speed := _last_velocity.length()
	if speed < MIN_HIT_SPEED:
		return

	var target := body as RigidBody3D
	var dir := _last_velocity.normalized()
	dir.y = maxf(dir.y, 0.0) + 0.35   # pop them up a little
	dir = dir.normalized()
	var strength := clampf(speed / 15.0, 0.5, 1.5)
	target.apply_central_impulse(dir * KNOCKBACK_BOOST * target.mass * strength)
	target.apply_torque_impulse(Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)) * target.mass)
	target.call("flash")
	_boost_until_msec = 0   # one boost per throw
