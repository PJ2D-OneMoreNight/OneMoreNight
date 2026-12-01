class_name BloodiedGarlic extends Garlic
## Bloodied garlic bomb: touching it lights a fuse instead of exploding at once.
## While the fuse burns a countdown shows above it and the blast area is
## highlighted in red. When [member fuse_timer] ends it blows up in
## [member explosion_area] and deals [member damage_multiplier] times the
## regular damage. Until then it is a solid body, like the other items.

@export var damage_multiplier: float = 3.0
@export var explosion_knockback_speed: float = 3500.0
## Final scale of the explosion sprite (the regular garlic uses 0.25).
@export var explosion_sprite_scale: float = 0.6
@export var explosion_duration: float = 0.25
@export var fuse_blink_color: Color = Color(1.0, 0.2, 0.2)
@export var fuse_blink_time: float = 0.12
## Color of the highlighted blast area while the fuse burns.
@export var explosion_zone_color: Color = Color(1.0, 0.1, 0.1, 0.25)
## Time the highlighted blast area takes to appear.
@export var explosion_zone_fade_time: float = 0.2

## Solid body of the bomb. Disabled once it explodes.
@onready var body_collision: CollisionShape2D = $Body/CollisionShape2D
## Every body inside this area when the fuse ends is hit by the explosion.
@onready var explosion_area: Area2D = $ExplosionArea
@onready var explosion_shape: CollisionShape2D = $ExplosionArea/CollisionShape2D
## Red highlight of the blast area, drawn with the radius of [member explosion_shape].
@onready var explosion_zone: Node2D = $ExplosionArea/ExplosionZone
@onready var countdown_label: Label = $CountdownLabel
## Its wait time is the fuse duration.
@onready var fuse_timer: Timer = $FuseTimer

var _fuse_tween: Tween
var _zone_tween: Tween
var _fuse_lit: bool = false
var _icon_base_modulate: Color

func _ready() -> void:
	super._ready()
	_icon_base_modulate = icon.modulate
	explosion_area.monitoring = false
	# Drawn first so the red area stays behind the bomb.
	move_child(explosion_area, 0)
	explosion_zone.draw.connect(_draw_explosion_zone)
	explosion_zone.hide()
	countdown_label.hide()

func _on_activate() -> void:
	super._on_activate()
	if not _triggered:
		body_collision.set_deferred("disabled", false)

func _on_deactivate() -> void:
	if is_node_ready():
		_put_out_fuse()
		body_collision.set_deferred("disabled", true)

func _physics_process(_delta: float) -> void:
	if _fuse_lit:
		countdown_label.text = str(ceili(fuse_timer.time_left))

func _on_body_entered(body: Node2D) -> void:
	if _triggered or _fuse_lit:
		return

	var part := body as ItemPart
	if part == null or not is_instance_valid(part.item):
		return

	_light_fuse()

func _light_fuse() -> void:
	_fuse_lit = true
	trigger_area.set_deferred("monitoring", false)
	explosion_area.set_deferred("monitoring", true)
	fuse_timer.start()

	countdown_label.text = str(ceili(fuse_timer.wait_time))
	countdown_label.show()

	explosion_zone.modulate = Color.TRANSPARENT
	explosion_zone.show()
	explosion_zone.queue_redraw()
	_zone_tween = create_tween()
	_zone_tween.tween_property(explosion_zone, "modulate", Color.WHITE, explosion_zone_fade_time)

	_fuse_tween = create_tween().set_loops()
	_fuse_tween.tween_property(icon, "modulate", fuse_blink_color, fuse_blink_time)
	_fuse_tween.tween_property(icon, "modulate", _icon_base_modulate, fuse_blink_time)

func _put_out_fuse() -> void:
	_fuse_lit = false
	fuse_timer.stop()
	explosion_area.set_deferred("monitoring", false)
	if _fuse_tween:
		_fuse_tween.kill()
	if _zone_tween:
		_zone_tween.kill()
	icon.modulate = _icon_base_modulate
	explosion_zone.hide()
	countdown_label.hide()

func _draw_explosion_zone() -> void:
	var circle := explosion_shape.shape as CircleShape2D
	if circle == null:
		return
	explosion_zone.draw_circle(Vector2.ZERO, circle.radius, explosion_zone_color)
	var outline_color := Color(explosion_zone_color, minf(explosion_zone_color.a * 2.0, 1.0))
	explosion_zone.draw_arc(Vector2.ZERO, circle.radius, 0.0, TAU, 64, outline_color, 2.0)

func _on_fuse_timer_timeout() -> void:
	if _triggered:
		return
	_triggered = true
	var bodies := explosion_area.get_overlapping_bodies()
	_put_out_fuse()
	body_collision.set_deferred("disabled", true)
	_explode(bodies)

func _explode(bodies: Array[Node2D]) -> void:
	var center: Vector2 = explosion_shape.global_position
	# Closest part of each player inside the blast, so each player is hit only once.
	var player_hits: Dictionary[Player, PlayerPart] = {}

	for body in bodies:
		var part := body as ItemPart
		if part == null or not part.is_inside_tree() or not is_instance_valid(part.item):
			continue
		if part.item == self:
			continue

		if part is PlayerPart:
			var player_part := part as PlayerPart
			if not is_instance_valid(player_part.player):
				continue
			var closest: PlayerPart = player_hits.get(player_part.player)
			if closest == null or (
				part.global_position.distance_to(center)
				< closest.global_position.distance_to(center)
			):
				player_hits[player_part.player] = player_part
		else:
			var direction: Vector2 = (part.global_position - center).normalized()
			if direction.is_zero_approx():
				direction = Vector2.UP
			part.linear_velocity *= 0.1
			part.apply_central_impulse(
				part.mass * direction * explosion_knockback_speed * part.gravity_scale * 0.2
			)

	for player in player_hits:
		var hit_part: PlayerPart = player_hits[player]
		player.apply_knockback_from(hit_part, center, explosion_knockback_speed)
		player.take_damage(DAMAGE * damage_multiplier, hit_part, multiplier, self)

	# Breaking it plays the explosion sound and animation (see _on_broken).
	lose_durability(1, false)

func _on_broken() -> void:
	SFX_PITCH.play_sfx_2d(explosion_audio)
	icon.show()
	icon.play(&"explode")

	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(
		explosion, "scale", Vector2.ONE * explosion_sprite_scale, explosion_duration
	)
	tween.tween_property(explosion, "modulate", Color.TRANSPARENT, explosion_duration)
	tween.set_parallel(false)
	tween.tween_callback(_free_after_explosion)
