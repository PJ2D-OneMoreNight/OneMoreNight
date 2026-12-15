class_name Torch extends Item
## Wall torch. Burns the player once on touch, which also puts it out until the level restarts.
##
## The scene's origin is where the bracket meets a wall on its right. To hang it on a wall on its
## left, mirror the instance with scale.x = -1 (restarting a level only keeps a prop's transform).
## The grid cells it covers are blocked by painting them with "bad" tiles in the level's map.

const DAMAGE: float = 50.0

## How far (in pixels) around the solid body a touch counts, since the body itself keeps the player out.
const TOUCH_MARGIN: float = 4.0

const FLICKER_SPEED: float = 2.5
## How much the light grows and shrinks around its base values (0.25 = 25%).
const FLICKER_ENERGY_AMOUNT: float = 0.25
const FLICKER_SIZE_AMOUNT: float = 0.08
const EXTINGUISH_DURATION: float = 0.25
const EXTINGUISHED_COLOR := Color(0.6, 0.6, 0.6)

@onready var light: PointLight2D = $Light
@onready var fire: GPUParticles2D = $Fire
@onready var touch_area: Area2D = $TouchArea
@onready var body_collision: CollisionPolygon2D = $Body/CollisionPolygon2D
@onready var touch_collision: CollisionPolygon2D = $TouchArea/CollisionPolygon2D
@onready var _base_energy: float = light.energy
@onready var _base_light_scale: float = light.texture_scale

var _lit: bool = true
## Starts at a random point so the torches of a room do not pulse in sync.
var _flicker_time: float = randf() * 100.0

func _ready() -> void:
	super._ready()
	touch_collision.polygon = Geometry2D.offset_polygon(body_collision.polygon, TOUCH_MARGIN)[0]

func _process(delta: float) -> void:
	_flicker_time += delta * FLICKER_SPEED
	# A slow pulse plus a faster, weaker one, so it does not look mechanical. Stays within -1 and 1.
	var flicker := sin(_flicker_time) * 0.7 + sin(_flicker_time * 3.7) * 0.3
	light.energy = _base_energy * (1.0 + flicker * FLICKER_ENERGY_AMOUNT)
	light.texture_scale = _base_light_scale * (1.0 + flicker * FLICKER_SIZE_AMOUNT)

func _on_activate() -> void:
	if _lit:
		touch_area.set_deferred("monitoring", true)

func _on_deactivate() -> void:
	touch_area.set_deferred("monitoring", false)

func _on_touch_area_body_entered(body: Node2D) -> void:
	if not active or not _lit or body is not PlayerPart:
		return
	var part := body as PlayerPart
	# Still flying in as a bat.
	if not part.player.is_active:
		return

	_lit = false
	touch_area.set_deferred("monitoring", false)
	part.player.take_damage(DAMAGE, part, 1.0, self)
	lose_durability(1, false)

func _on_broken() -> void:
	modulate = EXTINGUISHED_COLOR
	set_process(false)
	fire.emitting = false
	var tween := create_tween()
	tween.tween_property(light, "energy", 0.0, EXTINGUISH_DURATION)
	tween.tween_callback(light.hide)
