extends "res://testes/auxiliares/teste_base.gd"

var _popup_original


## Troca o popup por um vazio: aqui só interessa o que fica desbloqueado.
class PopupVazio extends Node:
	func show_achievement(_conquista: Dictionary) -> void:
		pass


func antes_de_cada() -> void:
	_popup_original = AchievementManager._popup
	AchievementManager._popup = juntar(PopupVazio.new())


func depois_de_cada() -> void:
	# As chamadas ao popup são adiadas para o fim do frame.
	await esperar_frames(2)
	AchievementManager._popup = _popup_original


func test_ids_unicos_e_campos_preenchidos() -> void:
	var ids := {}
	for conquista in AchievementManager.get_achievements():
		var id: String = conquista["id"]
		falso(ids.has(id), "id repetido: %s" % id)
		ids[id] = true
		falso(String(conquista["title"]).is_empty(), "%s sem título" % id)
		falso(String(conquista["description"]).is_empty(), "%s sem descrição" % id)
		if conquista.has("image"):
			verdade(ResourceLoader.exists(conquista["image"]), "%s: imagem não existe" % id)
		if conquista.has("level_number"):
			verdade(
				conquista["level_number"] <= LevelManager.LEVEL_SCENES.size(), "%s: nível não existe" % id
			)


func test_rank_s_tambem_da_o_a() -> void:
	AchievementManager.report_rank(1, "S")
	verdade(AchievementManager.is_unlocked("level_1_rank_a"), "rank A")
	verdade(AchievementManager.is_unlocked("level_1_rank_s"), "rank S")
	igual(AchievementManager.get_unlocked_count(), 2, "só as do nível 1")


func test_rank_b_nao_da_nada() -> void:
	AchievementManager.report_rank(1, "B")
	AchievementManager.report_rank(1, "não existe")
	igual(AchievementManager.get_unlocked_count(), 0, "nenhuma")


func test_pontuacao_total() -> void:
	AchievementManager.report_total_score(9999.9)
	falso(AchievementManager.is_unlocked("total_score_10000"), "ainda não")
	AchievementManager.report_total_score(10000.0)
	verdade(AchievementManager.is_unlocked("total_score_10000"), "aos 10000")


func test_so_avisa_uma_vez() -> void:
	var avisos := [0]
	var contar := func(_conquista: Dictionary) -> void: avisos[0] += 1
	AchievementManager.achievement_unlocked.connect(contar)
	AchievementManager.unlock(AchievementManager.GAME_COMPLETED_ID)
	AchievementManager.unlock(AchievementManager.GAME_COMPLETED_ID)
	AchievementManager.achievement_unlocked.disconnect(contar)
	igual(avisos[0], 1, "avisos")


func test_id_desconhecido_da_erro() -> void:
	esperar_erro("there is no achievement")
	AchievementManager.unlock("nao_existe")
	igual(AchievementManager.get_unlocked_count(), 0, "nenhuma")


func test_conquistas_voltam_do_disco() -> void:
	AchievementManager.unlock(AchievementManager.START_ENDLESS_ID)
	AchievementManager._unlocked.clear()
	AchievementManager._load()
	verdade(AchievementManager.is_unlocked(AchievementManager.START_ENDLESS_ID), "lida do ficheiro")
