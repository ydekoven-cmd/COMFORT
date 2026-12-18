extends Node3D
# Fort building: aim at a surface, see a ghost preview, click to place.
# Pieces snap to a small grid and rotate in 90 degree steps.
# Placed pieces are solid (StaticBody3D) and cost building materials.

const GRID := 0.5            # snap size in metres
const PLACE_RANGE := 9.0     # how far you can build from yourself
const START_MATERIALS := 30

# To add a new piece, add an entry here. Sizes should be multiples of 0.5.
const PIECES := [
	{"name": "Cardboard Box", "size": Vector3(1, 1, 1), "cost": 3, "color": Color(0.75, 0.55, 0.35), "bounce": 0.1},
	{"name": "Pillow Wall", "size": Vector3(2, 1.5, 0.5), "cost": 4, "color": Color(1.0, 0.85, 0.9), "bounce": 0.9},
	{"name": "Cushion", "size": Vector3(0.5, 0.5, 0.5), "cost": 1, "color": Color(0.6, 0.9, 0.75), "bounce": 0.6},
]

var player = null            # set by the player script
var active := false          # are we in build mode?
var materials := START_MATERIALS
var selected := 0
var rotation_steps := 0      # 0 to 3 (each step = 90 degrees)
var can_place := false

var ghost: MeshInstance3D
var ghost_mesh: BoxMesh
var ghost_mat: StandardMaterial3D
var ghost_center := Vector3.ZERO
var ghost_size := Vector3.ONE


func _ready() -> void:
	ghost_mesh = BoxMesh.new()
	ghost_mat = StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.albedo_color = Color(0.3, 1.0, 0.4, 0.5)
	ghost_mesh.material = ghost_mat
	ghost = MeshInstance3D.new()
	ghost.mesh = ghost_mesh
	ghost.top_level = true      # position in the world, not relative to the player
	ghost.visible = false
	add_child(ghost)


func set_active(on: bool) -> void:
	active = on
	ghost.visible = false


func select_piece(index: int) -> void:
	if index >= 0 and index < PIECES.size():
		selected = index


func cycle_piece(direction: int) -> void:
	selected = posmod(selected + direction, PIECES.size())


func rotate_piece() -> void:
	rotation_steps = (rotation_steps + 1) % 4


func get_status_text() -> String:
	var def: Dictionary = PIECES[selected]
	return "BUILD MODE\nPiece: %s (cost %d)   Materials: %d\nClick place | Right-click remove | Q rotate\nWheel or 1-3 change piece | B exit" % [def["name"], def["cost"], materials]


func _physics_process(_delta: float) -> void:
	if active:
		_update_ghost()


# Size of the selected piece after rotating (90 degrees swaps width and depth).
func _rotated_size() -> Vector3:
	var s: Vector3 = PIECES[selected]["size"]
	if rotation_steps % 2 == 1:
		return Vector3(s.z, s.y, s.x)
	return s


# Shoots a ray from the camera. Ignores players, bots, pillows and dummies
# so we only build against the floor, walls and other fort pieces.
func _raycast() -> Dictionary:
	var cam: Camera3D = player.camera
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z) * PLACE_RANGE
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [player.get_rid()]
	for i in range(5):
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return hit
		if hit["collider"] is StaticBody3D:
			return hit
		exclude.append(hit["rid"])
	return {}


func _update_ghost() -> void:
	var hit := _raycast()
	if hit.is_empty():
		ghost.visible = false
		can_place = false
		return

	var size := _rotated_size()
	var half := size / 2.0
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]

	# Sideways position: push out from the surface we're aiming at,
	# then snap the piece's corner to the grid so edges line up.
	var cx := p.x + n.x * half.x
	var cz := p.z + n.z * half.z
	cx = snappedf(cx - half.x, GRID) + half.x
	cz = snappedf(cz - half.z, GRID) + half.z

	# Height: sit on top of what we aim at (or hang below it)
	var bottom: float
	if n.y > 0.5:
		bottom = snappedf(p.y, GRID)
	elif n.y < -0.5:
		bottom = snappedf(p.y - size.y, GRID)
	else:
		bottom = floorf(p.y / GRID) * GRID

	ghost_center = Vector3(cx, bottom + half.y, cz)
	ghost_size = size

	# Is the spot free? (shrunk a little so touching surfaces don't count)
	var shape := BoxShape3D.new()
	shape.size = size - Vector3.ONE * 0.1
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, ghost_center)
	var free := get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

	var cost: int = PIECES[selected]["cost"]
	can_place = free and materials >= cost

	ghost_mesh.size = size
	ghost.global_position = ghost_center
	ghost_mat.albedo_color = Color(0.3, 1.0, 0.4, 0.5) if can_place else Color(1.0, 0.3, 0.3, 0.5)
	ghost.visible = true


func place() -> void:
	if not active or not can_place:
		return
	var def: Dictionary = PIECES[selected]
	materials -= int(def["cost"])

	var body := StaticBody3D.new()
	body.position = ghost_center
	body.add_to_group("structure")
	body.set_meta("cost", def["cost"])

	var pm := PhysicsMaterial.new()
	pm.bounce = def["bounce"]
	body.physics_material_override = pm

	var mesh := BoxMesh.new()
	mesh.size = ghost_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = def["color"]
	mesh.material = mat
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)

	var box := BoxShape3D.new()
	box.size = ghost_size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)

	player.get_parent().add_child(body)
	can_place = false   # the spot is taken now; the ghost updates next frame


# Right-click: take down the fort piece you're aiming at and get materials back.
func remove() -> void:
	if not active:
		return
	var hit := _raycast()
	if hit.is_empty():
		return
	var body = hit["collider"]
	if body.is_in_group("structure"):
		materials += int(body.get_meta("cost"))
		body.queue_free()
