class_name Sunlight extends Item

@onready var light_area: Area2D = $LightArea
@onready var light_area_sprite: AnimatedSprite2D = $LightArea/AnimatedSprite2D
@onready var damage_timer: Timer = $DamageTimer

const CONTINUOUS_DURABILITY_LOSS: float = 10
const DAMAGE: float = 15.0/11.0 # 750 damage at 0.2 seconds per cooldown for 10 seconds for all body parts

## Val for lost durability because durability is an int
var lost_durability: float = 0
var can_do_damage: bool = false
var player_parts: Array[PlayerPart]

func _on_activate() -> void:
	light_area.show()
	light_area.linear_damp_space_override = Area2D.SPACE_OVERRIDE_REPLACE
	light_area_sprite.play("default")
	lost_durability = 0
	can_do_damage = true
	damage_timer.start()

func _on_deactivate() -> void:
	light_area.hide()
	light_area.linear_damp_space_override = Area2D.SPACE_OVERRIDE_DISABLED
	can_do_damage = false
	damage_timer.stop()

func _physics_process(delta: float) -> void:
	if !can_do_damage:
		return
	
	if durability <= 0:
		return
	
	lost_durability += CONTINUOUS_DURABILITY_LOSS * delta
	if lost_durability > 2:
		lose_durability(floor(lost_durability))
		lost_durability = lost_durability - floor(lost_durability)

func _on_broken() -> void:
	can_do_damage = false
	damage_timer.stop()
	
	light_area.linear_damp_space_override = Area2D.SPACE_OVERRIDE_DISABLED
	
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0, 0.2)


func _on_light_area_body_entered(body: Node2D) -> void:
	if !body is PlayerPart and (body as PlayerPart).player != null:
		return
	
	if !player_parts.has(body):
		player_parts.append(body)
	

func _on_light_area_body_exited(body: Node2D) -> void:
	if !body is PlayerPart and (body as PlayerPart).player != null:
		return
	
	if player_parts.has(body):
		player_parts.remove_at(player_parts.find(body))


func _on_damage_timer_timeout() -> void:
	if can_do_damage and len(player_parts) > 0:
		var player: Player = player_parts[0].player
		for part in player_parts:
			player.take_damage(DAMAGE, part)
