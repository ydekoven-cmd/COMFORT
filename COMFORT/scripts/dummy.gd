extends RigidBody3D
# A training dummy: something to hit with pillows and weapons.

var _mat: StandardMaterial3D
var _base_color := Color(1.0, 0.6, 0.2)


func _ready() -> void:
	add_to_group("hittable")
	mass = 2.0
	linear_damp = 0.2
	angular_damp = 0.5

	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.45
	mesh.bottom_radius = 0.45
	mesh.height = 1.6
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color
	mesh.material = _mat
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	add_child(mesh_instance)

	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 1.6
	var shape := CollisionShape3D.new()
	shape.shape = cyl
	add_child(shape)


# Same "take_hit" as fighters, so every weapon works on dummies too.
func take_hit(dir: Vector3, force: float, _damage: float) -> void:
	var push := Vector3(dir.x, 0.5, dir.z).normalized()
	apply_central_impulse(push * force * mass)
	apply_torque_impulse(Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)) * mass)
	flash()


func flash() -> void:
	_mat.albedo_color = Color.WHITE
	create_tween().tween_property(_mat, "albedo_color", _base_color, 0.2)
