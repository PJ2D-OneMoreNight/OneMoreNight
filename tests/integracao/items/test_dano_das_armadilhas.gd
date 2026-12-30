extends "res://testes/auxiliares/teste_base.gd"
## Dano exato de cada armadilha. O contacto é simulado: chama-se a função que o sinal da
## física chamaria, por isso os valores são sempre os mesmos.

const Sala := preload("res://testes/auxiliares/sala.gd")
const MULTIPLICADOR: float = 1.5

var mapa: Map
var eadgyth: Player


func antes_de_cada() -> void:
	mapa = Sala.criar(self)
	eadgyth = Sala.jogadora(mapa)


func _armadilha(caminho: String) -> Item:
	var item := criar_cena(caminho) as Item
	item.multiplier = MULTIPLICADOR
	return item


## Dano que a Eadgyth leva quando se chama [param acao].
func _dano_de(acao: Callable) -> float:
	var antes := eadgyth.damage_taken
	acao.call()
	return eadgyth.damage_taken - antes


func test_cabeca_leva_mais_dano() -> void:
	perto(_dano_de(eadgyth.take_damage.bind(10.0, eadgyth.body_lower)), 10.0, "corpo")
	perto(_dano_de(eadgyth.take_damage.bind(10.0, eadgyth.head)), 15.0, "cabeça")
	perto(DamageManager.score, 25.0, "pontos")
	perto(DamageManager.blood, 25.0, "sangue")


func test_punhal_aumenta_o_dano_seguinte() -> void:
	eadgyth.increase_damage_taken_multiplier(0.1)
	perto(_dano_de(eadgyth.take_damage.bind(100.0, eadgyth.body_lower)), 110.0, "mais 10%")
	eadgyth.deactivate()
	perto(eadgyth.damage_taken_multiplier, 1.0, "o reinício repõe")


func test_alho() -> void:
	var alho := _armadilha("res://src/items/garlic/garlic.tscn") as Garlic
	perto(_dano_de(alho._on_body_entered.bind(eadgyth.body_lower)), Garlic.DAMAGE * MULTIPLICADOR, "dano")
	igual(alho.durability, 0, "rebenta")
	perto(_dano_de(alho._on_body_entered.bind(eadgyth.body_lower)), 0.0, "só rebenta uma vez")


func test_alho_bloodied_espera_pelo_rastilho() -> void:
	var alho := _armadilha("res://src/items/bloodied/garlic/bloodied_garlic.tscn") as BloodiedGarlic
	perto(_dano_de(alho._on_body_entered.bind(eadgyth.body_lower)), 0.0, "o toque não dá dano")
	falso(alho.fuse_timer.is_stopped(), "rastilho aceso")
	var corpos: Array[Node2D] = [eadgyth.body_lower, eadgyth.get_body_parts()[0]]
	alho.global_position = eadgyth.body_lower.global_position
	perto(
		_dano_de(alho._explode.bind(corpos)),
		Garlic.DAMAGE * alho.damage_multiplier * MULTIPLICADOR,
		"um só golpe, mesmo com duas partes do corpo"
	)


func test_estacas() -> void:
	var estacas := _armadilha("res://src/items/spikes/spikes.tscn") as Spikes
	estacas.activate()
	estacas._on_trigger_area_body_entered(eadgyth.body_lower)
	perto(eadgyth.damage_taken, 0.0, "há um atraso antes de saírem")
	perto(_dano_de(estacas._trigger_spikes), Spikes.INITIAL_IMPALE_DAMAGE * MULTIPLICADOR, "dano")
	igual(estacas.durability, estacas.max_durability - 1, "gasta 1")


func test_estacas_bloodied() -> void:
	var estacas := _armadilha("res://src/items/bloodied/spikes/bloodied_spikes.tscn") as BloodiedSpikes
	estacas.activate()
	estacas._on_trigger_area_body_entered(eadgyth.body_lower)
	perto(_dano_de(estacas._trigger_spikes), estacas.get_burst_damage() * MULTIPLICADOR, "dano")
	perto(_dano_de(estacas._strike_part.bind(eadgyth.body_lower)), 0.0, "uma vez por parte")


func test_maca_de_prata() -> void:
	var maca := _armadilha("res://src/items/silver_mace/silver_mace.tscn") as SilverMace
	maca.activate()
	perto(_dano_de(maca._on_damage_area_body_entered.bind(eadgyth.body_lower)), SilverMace.DAMAGE * MULTIPLICADOR, "dano")
	igual(maca.durability, maca.max_durability - SilverMace.HIT_DURABILITY_LOSS, "durabilidade")
	perto(_dano_de(maca._on_damage_area_body_entered.bind(eadgyth.body_lower)), 0.0, "espera entre golpes")


func test_maca_bloodied_depende_da_parte() -> void:
	var maca := _armadilha("res://src/items/bloodied/silver_mace/bloodied_silver_mace.tscn") as BloodiedSilverMace
	var perna := eadgyth.body_parts.get_node("LeftLegUpper") as PlayerPart
	perto(maca.get_part_damage_scale(eadgyth.head), maca.head_damage_scale, "cabeça")
	perto(maca.get_part_damage_scale(eadgyth.body_lower), maca.body_damage_scale, "tronco")
	perto(maca.get_part_damage_scale(perna), maca.legs_damage_scale, "pernas")


func test_cacadeira() -> void:
	var arma := _armadilha("res://src/items/shotgun/shotgun.tscn") as Shotgun
	perto(_dano_de(arma.shoot), 0.0, "sem ninguém à frente")
	arma._on_attack_area_body_entered(eadgyth.body_lower)
	perto(_dano_de(arma.shoot), Shotgun.DAMAGE * MULTIPLICADOR, "dano")
	igual(arma.durability, arma.max_durability - 2, "cada tiro gasta 1")


func test_cacadeira_bloodied() -> void:
	var arma := _armadilha("res://src/items/bloodied/shotgun/bloodied_shotgun.tscn") as BloodiedShotgun
	arma._on_attack_area_body_entered(eadgyth.body_lower)
	arma.unstable_shot_chance = 0.0
	perto(_dano_de(arma.shoot), Shotgun.DAMAGE * arma.damage_scale * MULTIPLICADOR, "tiro normal")
	perto(_dano_de(arma._shoot_unstable), 1000.0, "o tiro instável vale o objetivo do nível")
	igual(arma.durability, 0, "e parte a arma")
	verdade(AchievementManager.is_unlocked(AchievementManager.HIT_BY_UNSTABLE_ID), "conquista")


func test_crucifixo_tem_minimo_e_maximo() -> void:
	var cruz := _armadilha("res://src/items/crucifix/crucifix.tscn") as Crucifix
	cruz.activate()
	eadgyth.body_lower.linear_velocity = Vector2.ZERO
	perto(_dano_de(cruz._on_trigger_area_body_entered.bind(eadgyth.body_lower)), 0.0, "devagar não dá dano")
	eadgyth.body_lower.linear_velocity = Vector2(5000, 0)
	perto(
		_dano_de(cruz._on_trigger_area_body_entered.bind(eadgyth.body_lower)),
		Crucifix.MAX_COLLISION_DAMAGE * MULTIPLICADOR, "dano máximo"
	)


func test_crucifixo_bloodied_aquece_e_arrefece() -> void:
	var cruz := _armadilha("res://src/items/bloodied/crucifix/bloodied_crucifix.tscn") as BloodiedCrucifix
	cruz.activate()
	for i in 20:
		cruz._on_trigger_area_body_entered(eadgyth.body_lower)
	perto(cruz.damage_scale, cruz.max_damage_scale, "não passa do máximo")
	cruz._physics_process(1.0)
	perto(cruz.damage_scale, cruz.max_damage_scale - cruz.damage_scale_decay_per_second, "desce num segundo")
	cruz._physics_process(100.0)
	perto(cruz.damage_scale, cruz.starting_damage_scale, "não desce abaixo do início")


func test_trampolim_nao_da_dano() -> void:
	var trampolim := _armadilha("res://src/items/jumper/jumper.tscn") as Jumper
	trampolim.activate()
	igual(trampolim.durability, 15, "durabilidade vezes o multiplicador")
	perto(_dano_de(trampolim._on_trigger_area_body_entered.bind(eadgyth.body_lower)), 0.0, "dano")
	igual(trampolim.durability, 14, "gasta 1")
	falso(trampolim.armed, "fica à espera")


func test_trampolim_bloodied_salta_mais_nos_cantos() -> void:
	var trampolim := _armadilha("res://src/items/bloodied/jumper/bloodied_jumper.tscn") as BloodiedJumper
	var centro := trampolim.sprite.global_position
	perto(trampolim.get_force_scale(centro), trampolim.center_force_scale, "centro")
	perto(trampolim.get_force_scale(centro + Vector2(80, 0)), trampolim.edge_force_scale, "canto direito")
	perto(trampolim.get_force_scale(centro - Vector2(500, 0)), trampolim.edge_force_scale, "não passa do máximo")
