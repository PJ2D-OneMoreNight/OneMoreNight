extends "res://testes/auxiliares/teste_base.gd"


func test_run_normal_passa_pelos_niveis_por_ordem() -> void:
	igual(LevelManager.current_level_index, 0, "começa no primeiro")
	for indice in range(1, LevelManager.LEVEL_SCENES.size()):
		falso(LevelManager.is_last_level(), "ainda não é o último")
		verdade(LevelManager.advance_to_next_level(), "devia avançar")
		igual(LevelManager.current_level_index, indice, "nível seguinte")
		igual(LevelManager.current_level_number, indice + 1, "número do nível")
	verdade(LevelManager.is_last_level(), "chegou ao último")


func test_nao_avanca_depois_do_ultimo() -> void:
	esperar_erro("cannot advance past the last level")
	LevelManager.advance_to_next_level()
	LevelManager.advance_to_next_level()
	falso(LevelManager.can_advance_to_next_level(), "não há mais níveis")
	falso(LevelManager.advance_to_next_level(), "não devia avançar")


func test_tres_reinicios_por_nivel() -> void:
	for i in LevelManager.MAX_RESTARTS_PER_LEVEL:
		verdade(LevelManager.consume_level_restart(), "reinício %d" % (i + 1))
	falso(LevelManager.consume_level_restart(), "já não há reinícios")
	LevelManager.advance_to_next_level()
	verdade(LevelManager.consume_level_restart(), "o nível novo repõe os reinícios")


func test_endless_nunca_repete_o_nivel_seguido() -> void:
	LevelManager.start_endless_run()
	verdade(LevelManager.endless_transition_pending, "falta a transição")
	falso(LevelManager.is_last_level(), "o endless não tem último nível")
	for i in 200:
		var anterior := LevelManager.current_level_index
		LevelManager.advance_to_next_level()
		if LevelManager.current_level_index == anterior:
			verdade(false, "repetiu o nível %d" % anterior)
			return
	igual(LevelManager.current_level_number, 201, "o número do nível continua a subir")


func test_nova_run_sai_do_endless() -> void:
	LevelManager.start_endless_run()
	LevelManager.item_base_multipliers = {"x": 2.0}
	LevelManager.start_new_run()
	falso(LevelManager.is_endless, "endless desligado")
	falso(LevelManager.endless_transition_pending, "sem transição pendente")
	verdade(LevelManager.item_base_multipliers.is_empty(), "sem multiplicadores guardados")


func test_indice_fora_dos_limites_da_erro() -> void:
	esperar_erro("current level index is out of range")
	LevelManager.current_level_index = 99
	verdade(LevelManager.get_current_scene() == null, "não devia devolver cena")
