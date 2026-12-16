class_name SunlightBeam extends Item

@onready var trapdoor: ItemPart = $Trapdoor
@onready var trapdoor_sprite_broken_left: GPUParticles2D = $TrapdoorBrokenLeft
@onready var trapdoor_sprite_broken_right: GPUParticles2D = $TrapdoorBrokenRight
@onready var cooldown_timer: Timer = $CooldownTimer
@onready var sunlight: Sunlight = $Sunlight

var can_take_hit: bool = true

func _ready() -> void:
	sunlight.deactivate()
	
	super._ready()

func _on_activate() -> void:
	pass

func _on_deactivate() -> void:
	pass

func lose_durability(amount: int = 1, _show_bar: bool = true) -> int:
	if !can_take_hit:
		return durability
	var res = super.lose_durability(amount, false)
	can_take_hit = false
	cooldown_timer.start()
	return res

func _on_cooldown_timer_timeout() -> void:
	can_take_hit = true


func _on_broken() -> void:
	modulate = Color.WHITE
	trapdoor.hide()
	trapdoor.set_collision_layer_value(3, false)
	trapdoor_sprite_broken_left.restart()
	trapdoor_sprite_broken_right.restart()
	sunlight.activate()
