extends "res://testes/auxiliares/teste_base.gd"


func test_dano_soma_pontos_e_sangue() -> void:
	DamageManager.add_damage(120.5)
	DamageManager.add_damage(30.0)
	perto(DamageManager.score, 150.5, "pontos")
	perto(DamageManager.blood, 150.5, "sangue")
	igual(DamageManager.get_blood(), 150, "sangue arredondado para baixo")


func test_dano_invalido_nao_conta() -> void:
	esperar_erro("damage must be a finite number")
	DamageManager.add_damage(0.0)
	DamageManager.add_damage(-50.0)
	DamageManager.add_damage(NAN)
	DamageManager.add_damage(INF)
	igual(DamageManager.score, 0.0, "pontos")


func test_objetivo_de_cada_nivel() -> void:
	var esperados := {1: 1000.0, 2: 1500.0, 3: 2500.0, 4: 3000.0, 5: 3500.0, 10: 6000.0}
	for nivel: int in esperados:
		perto(DamageManager.get_threshold_for_level(nivel), esperados[nivel], "nível %d" % nivel)


func test_objetivo_sobe_sempre() -> void:
	for nivel in range(1, 50):
		verdade(
			DamageManager.get_threshold_for_level(nivel + 1) > DamageManager.get_threshold_for_level(nivel),
			"o nível %d devia pedir mais do que o anterior" % (nivel + 1)
		)


func test_nivel_zero_da_erro() -> void:
	esperar_erro("level number must be positive")
	igual(DamageManager.get_threshold_for_level(0), 1000.0, "valor por omissão")


func test_ranks_nos_limites() -> void:
	var casos := [
		[0.0, "F"], [999.9, "F"], [1000.0, "D"], [1199.9, "D"], [1200.0, "C"],
		[1400.0, "B"], [1600.0, "A"], [1999.9, "A"], [2000.0, "S"], [99999.0, "S"],
	]
	for caso: Array in casos:
		igual(DamageManager.get_rank(caso[0], 1000.0), caso[1], "rank com %s" % caso[0])


func test_rank_usa_o_nivel_atual_por_omissao() -> void:
	LevelManager.current_level_number = 2
	igual(DamageManager.get_rank(1000.0), "F", "1000 não chega no nível 2")
	igual(DamageManager.get_rank(1500.0), "D", "1500 chega no nível 2")


func test_gastar_sangue_nao_tira_pontos() -> void:
	DamageManager.add_damage(1500.0)
	verdade(DamageManager.spend_blood(1000), "devia conseguir gastar")
	igual(DamageManager.get_blood(), 500, "sangue que sobra")
	perto(DamageManager.score, 1500.0, "pontos")


func test_nao_se_gasta_sangue_que_nao_ha() -> void:
	DamageManager.add_damage(999.0)
	falso(DamageManager.spend_blood(1000), "não devia conseguir gastar")
	falso(DamageManager.spend_blood(-1), "não devia aceitar valores negativos")
	igual(DamageManager.get_blood(), 999, "sangue fica igual")


func test_devolver_sangue() -> void:
	DamageManager.add_damage(1000.0)
	DamageManager.spend_blood(1000)
	DamageManager.refund_blood(1000)
	DamageManager.refund_blood(-500)
	igual(DamageManager.get_blood(), 1000, "sangue devolvido")


func test_passar_de_nivel_paga_o_objetivo() -> void:
	DamageManager.add_damage(1300.0)
	DamageManager.pay_level_threshold(1)
	igual(DamageManager.get_blood(), 300, "sangue que sobra")
	DamageManager.pay_level_threshold(1)
	igual(DamageManager.get_blood(), 0, "nunca fica negativo")


func test_recomecar_nivel_repoe_pontos_e_sangue() -> void:
	DamageManager.add_damage(1200.0)
	DamageManager.start_level()
	DamageManager.add_damage(400.0)
	DamageManager.reset_current_level()
	perto(DamageManager.score, 1200.0, "pontos do início do nível")
	perto(DamageManager.blood, 1200.0, "sangue do início do nível")


func test_recomecar_nao_devolve_sangue_gasto() -> void:
	DamageManager.add_damage(1500.0)
	DamageManager.start_level()
	DamageManager.spend_blood(1000)
	DamageManager.reset_current_level()
	igual(DamageManager.get_blood(), 500, "a compra mantém-se")


func test_nova_run_limpa_tudo() -> void:
	DamageManager.add_damage(700.0)
	DamageManager.damage_multipliers[0] = 9.0
	DamageManager.start_new_run()
	igual(DamageManager.score, 0.0, "pontos")
	igual(DamageManager.blood, 0.0, "sangue")
	igual(DamageManager.damage_multipliers, DamageManager.BASE_DAMAGE_MULTIPLIERS, "multiplicadores")


func test_highscores_ordenados_e_no_maximo_dez() -> void:
	for pontos in [300, 100, 1200, 500, 900, 700, 200, 1100, 400, 800, 1000, 600]:
		DamageManager.start_new_run()
		DamageManager.add_damage(pontos)
		DamageManager.save_highscore()
	igual(DamageManager.highscores.size(), 10, "quantidade")
	igual(DamageManager.highscores[0], 1200.0, "o melhor fica em primeiro")
	igual(DamageManager.highscores[9], 300.0, "o décimo")


func test_a_mesma_run_so_guarda_um_highscore() -> void:
	DamageManager.start_new_run()
	DamageManager.add_damage(1000.0)
	DamageManager.save_highscore()
	DamageManager.add_damage(500.0)
	DamageManager.save_highscore()
	igual(DamageManager.highscores, [1500.0] as Array[float], "fica só o mais recente")


func test_run_sem_pontos_nao_guarda_highscore() -> void:
	DamageManager.save_highscore()
	verdade(DamageManager.highscores.is_empty(), "a lista devia ficar vazia")


func test_highscores_voltam_do_disco() -> void:
	DamageManager.add_damage(850.0)
	DamageManager.save_highscore()
	DamageManager.highscores.clear()
	DamageManager._load_highscores()
	igual(DamageManager.highscores, [850.0] as Array[float], "lidos do ficheiro")
