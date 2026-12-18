extends "res://scripts/fighter.gd"
# A simple training bot: chases the player when close, then whacks them.
# Slower than the player, so you can always run away.

const SPEED := 3.5
const AGGRO_RANGE := 14.0     # starts chasing when you get this close
const ATTACK_RANGE := 2.2
const WINDUP := 0.5           # warning time (bot turns yellow) before the hit
const COOLDOWN := 1.4
const DAMAGE := 12.0
const KNOCKBACK_FORCE := 10.0

var target = null
var attacking := false
var next_attack_msec := 0
var hp_label: Label3D


func _ready() -> void:
	_build_body(Color(0.9, 0.3, 0.3), true)
	hp_label = Label3D.new()
	hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_label.position = Vector3(0, 2.3, 0)
	hp_label.font_size = 48
	hp_label.pixel_size = 0.01
	add_child(hp_label)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if target == null:
		target = get_tree().get_first_node_in_group("player")

	var direction := Vector3.ZERO
	if target != null and not target.dead:
		var to: Vector3 = target.global_position - global_position
		to.y = 0
		var dist := to.length()
		if dist < AGGRO_RANGE and dist > 0.01:
			look_at(global_position + to, Vector3.UP)
			if dist > ATTACK_RANGE * 0.8 and not attacking:
				direction = to.normalized()
			if dist <= ATTACK_RANGE and not attacking and Time.get_ticks_msec() >= next_attack_msec:
				_attack()
	_step(direction, SPEED, delta)


func _process(delta: float) -> void:
	super._process(delta)
	hp_label.text = "HP %d" % ceili(health)


func _attack() -> void:
	attacking = true
	next_attack_msec = Time.get_ticks_msec() + int(COOLDOWN * 1000.0)
	body_mat.albedo_color = Color(1.0, 1.0, 0.3)   # warning: about to swing!
	await get_tree().create_timer(WINDUP).timeout
	if not dead:
		body_mat.albedo_color = base_color
		if target != null and not target.dead:
			var to: Vector3 = target.global_position - global_position
			to.y = 0
			if to.length() <= ATTACK_RANGE * 1.3:
				target.take_hit(to.normalized(), KNOCKBACK_FORCE, DAMAGE)
	attacking = false
