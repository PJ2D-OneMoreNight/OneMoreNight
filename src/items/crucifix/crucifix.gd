class_name Crucifix extends Item

@onready var collision_body: StaticBody2D = $StaticBody2D
@onready var vertical_collision: CollisionShape2D = $StaticBody2D/VerticalCollision
@onready var horizontal_collision: CollisionShape2D = $StaticBody2D/HorizontalCollision
@onready var background: Sprite2D = $background
@onready var trigger_area: Area2D = $TriggerArea
@onready var crucifix_audio: AudioStreamPlayer2D = $CrucifixAudio

const CRUCIFIX_COLLISION_LAYER: int = 16
const MIN_COLLISION_DAMAGE: float = 5.0
const MAX_COLLISION_DAMAGE: float = 20.0
const IMPACT_DAMAGE_SCALE: float = 0.005
const KNOCKBACK_STRENGTH: float = 4000.0
const BACKGROUND_HIT_ALPHA: float = 0.8
const BACKGROUND_HIT_SCALE: float = 1.25
const BACKGROUND_HIT_GROW_DURATION: float = 0.12
const BACKGROUND_HIT_SHRINK_DURATION: float = 0.18

var _collision_active: bool = false
var _prop_collision_masks: Dictionary[ItemPart, int] = {}
var _background_base_scale: Vector2
var _background_base_modulate: Color
var _background_tween: Tween

func _init() -> void:
	grid_shape = [
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
		[1, 1, 1, 1, 1],
	]

func _ready() -> void:
	super._ready()
	_background_base_scale = background.scale
	_background_base_modulate = background.modulate

func _on_activate() -> void:
	if durability <= 0:
		return
	_collision_active = true
	_connect_prop_parts()
	collision_body.set_deferred("collision_layer", CRUCIFIX_COLLISION_LAYER)
	trigger_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	_collision_active = false
	collision_body.set_deferred("collision_layer", 0)
	trigger_area.set_deferred("monitoring", false)
	vertical_collision.set_deferred("disabled", true)
	horizontal_collision.set_deferred("disabled", true)
	_restore_prop_collision_masks()

func make_sprite() -> void:
	background.hide()
	scale = Vector2(1.5, 1.5)

func _process(_delta: float) -> void:
	background.scale = _background_base_scale + sin(float(Engine.get_frames_drawn())/50) * 0.005 * Vector2.ONE

func _on_broken() -> void:
	_collision_active = false
	
	var tween: Tween = create_tween()
	tween.tween_property(background, "modulate", Color.TRANSPARENT, 0.3)
	collision_body.set_deferred("collision_layer", 0)
	trigger_area.set_deferred("monitoring", false)
	_restore_prop_collision_masks()

func _connect_prop_parts() -> void:
	for node in get_tree().root.find_children("*", "ItemPart", true, false):
		var part := node as ItemPart
		if part == null or not is_instance_valid(part.item):
			continue
		if not part.item.is_in_group("props") or part is PlayerPart:
			continue

		var callback := _on_prop_part_body_entered.bind(part)
		if not part.body_entered.is_connected(callback):
			part.body_entered.connect(callback)
		if (part.collision_mask & CRUCIFIX_COLLISION_LAYER) == 0:
			_prop_collision_masks[part] = part.collision_mask
			part.set_deferred(
				"collision_mask", part.collision_mask | CRUCIFIX_COLLISION_LAYER
			)

func _restore_prop_collision_masks() -> void:
	for part in _prop_collision_masks:
		if is_instance_valid(part):
			part.set_deferred("collision_mask", _prop_collision_masks[part])
	_prop_collision_masks.clear()

func _on_prop_part_body_entered(body: Node, part: ItemPart) -> void:
	if not _collision_active or body != collision_body:
		return
	if not is_instance_valid(part.item) or not part.item.is_in_group("props"):
		return

	part.item.lose_durability()
	_animate_background_on_hit()
	lose_durability()

func _on_trigger_area_body_entered(body: Node2D) -> void:
	if not _collision_active or body is not PlayerPart:
		return

	var part := body as PlayerPart
	if not is_instance_valid(part.player):
		return

	SFX_PITCH.play_sfx_2d(crucifix_audio)
	var outward_direction := part.global_position - vertical_collision.global_position
	if outward_direction.is_zero_approx():
		outward_direction = Vector2.UP
	else:
		outward_direction = outward_direction.normalized()

	part.player.apply_knockback_direction(part, outward_direction, KNOCKBACK_STRENGTH)
	var impact_damage: float = (
		part.mass * part.linear_velocity.length() * IMPACT_DAMAGE_SCALE
	)
	_animate_background_on_hit()
	lose_durability()
	if impact_damage >= MIN_COLLISION_DAMAGE:
		part.player.take_damage(minf(impact_damage, MAX_COLLISION_DAMAGE), part, multiplier, self)

func _animate_background_on_hit() -> void:
	if _background_tween and _background_tween.is_running():
		_background_tween.kill()

	_background_tween = create_tween()
	_background_tween.set_parallel(true)
	_background_tween.tween_property(
		background, "scale", _background_base_scale * BACKGROUND_HIT_SCALE,
		BACKGROUND_HIT_GROW_DURATION
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_background_tween.tween_property(
		background, "modulate",
		Color(
			_background_base_modulate.r,
			_background_base_modulate.g,
			_background_base_modulate.b,
			BACKGROUND_HIT_ALPHA
		),
		BACKGROUND_HIT_GROW_DURATION
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_background_tween.set_parallel(false)
	_background_tween.tween_property(
		background, "scale", _background_base_scale, BACKGROUND_HIT_SHRINK_DURATION
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_background_tween.parallel().tween_property(
		background, "modulate", _background_base_modulate, BACKGROUND_HIT_SHRINK_DURATION
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
