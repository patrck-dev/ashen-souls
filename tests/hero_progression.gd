extends SceneTree

const JOURNEY := preload("res://tools/playtest_p03_1.gd")
const SPECIES := preload("res://data/enemies/species_catalog.tres")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var profile := SoulContractProfile.new()
	if not profile.open("leveling") or not profile.buy(0) or not profile.prepare(704):
		push_error("P06: perfil descartável ausente")
		quit(1)
		return
	var arena := _arena(profile)
	var combat := arena.combat
	var curve := combat.hero_progression
	_expect(curve.thresholds == PackedFloat64Array([15.0, 60.0, 150.0, 300.0]), "limiares HAR-05")
	var heroes := combat.living_heroes()
	if heroes.size() != 4:
		push_error("P06: equipe incompleta")
		quit(1)
		return
	var knight := heroes[0]
	var duplicate := heroes[1]
	var support := heroes[2]
	var assassin := heroes[3]
	var summon := combat.add_hero(knight.loadout, Vector2(550, 340), knight.spawn_id)
	_kill_common(combat, summon.spawn_id)
	_kill_common(combat, -1)
	for hero in heroes:
		_expect(hero.run_xp == 2.0 and hero.run_level == 1, "XP coletivo e integral inclusive suporte")
	_expect(summon.run_xp == 0.0 and not summon.has_node("RunLevelBadge"), "invocação excluída")
	_check_composition(curve, assassin)

	var recruit := SoulRecruitment.new()
	var newcomer := recruit.spawn_loadout(combat, recruit.loadout_for(&"mage"),
		combat.find_recruit_position(recruit.loadout_for(&"mage")), profile.mastery)
	_expect(newcomer != null and newcomer.run_level == 1 and newcomer.run_xp == 0.0, "sem XP retroativa")
	var boss := combat.add_boss(Vector2(555, 400))
	combat.journey.state = CombatJourney.State.BOSS
	combat.journey.boss_id = boss.spawn_id
	boss.health.take_damage(boss.health.current)
	boss.health.take_damage(100.0)
	_expect(knight.run_xp == 12.0 and duplicate.run_xp == 12.0 and support.run_xp == 12.0
		and newcomer.run_xp == 10.0 and summon.run_xp == 0.0, "chefe concede +10 uma única vez antes da recompensa")
	combat.advance(0.0)
	_expect(combat.journey.state == CombatJourney.State.REWARD, "recompensa depois da XP")
	combat.journey.confirm_reward()
	combat.advance(10.0)
	_expect(combat.journey.depth_index == 1 and knight.run_xp == 12.0 and assassin.run_level == 5,
		"transição preserva nível e XP")
	curve.grant(knight, 500.0)
	curve.grant(duplicate, 500.0)
	_expect(knight.run_xp == 300.0 and duplicate.run_xp == 300.0 and knight.run_level == 5
		and curve.awakenings.count(&"knight") == 1 and knight.awakening_flash > 0.0
		and duplicate.awakening_flash == 0.0, "despertar único com duplicatas e cap de XP")
	_expect(profile.awakened_classes.is_empty() and not profile.finish(profile.cycle, combat.journey, null, curve),
		"nenhum progresso antes do terminal")
	var fresh := SoulContractProfile.new()
	_expect(fresh.open("leveling") and fresh.awakened_classes.is_empty(), "reabertura sem crédito por interrupção")

	knight.health.take_damage(knight.health.current)
	var support_xp := support.run_xp
	support.health.take_damage(support.health.current)
	_kill_common(combat, 0)
	_expect(knight.run_xp == 300.0 and curve.awakenings.has(&"knight"), "preserva despertar após morte posterior")
	_expect(support.run_xp == support_xp, "herói morto não recebe XP")
	var results: Array[RunResult] = []
	combat.run_finished.connect(func(outcome: RunResult) -> void: results.append(outcome))
	arena.tower.health.take_damage(arena.tower.health.current)
	_expect(results.size() == 1 and results[0].outcome == RunProgress.Outcome.DEFEAT
		and results[0].awakenings == curve.awakenings, "resultado em derrota lista despertares")
	var cycle := profile.cycle
	_expect(profile.finish(cycle, combat.journey, null, curve) and not profile.finish(cycle, combat.journey, null, curve),
		"crédito de despertar idempotente")
	fresh = SoulContractProfile.new()
	_expect(fresh.open("leveling") and fresh.awakened_classes == [&"assassin", &"knight"], "recarga por ID de classe")
	_expect(fresh.ashes == 0 and fresh.mastery_crystals == 0, "despertar sem pagamento")
	_check_lab(fresh)
	_check_defeat_order(fresh)
	_check_level_feedback(fresh)
	if not _failed:
		print("GODOT_HERO_PROGRESSION_OK")
	quit(1 if _failed else 0)


func _arena(profile: SoulContractProfile) -> AshenArena:
	var arena: AshenArena = JOURNEY.ARENA.instantiate()
	var journey := JOURNEY.prepare(arena)
	root.add_child(arena)
	var recruit := SoulRecruitment.new()
	arena.combat.starting_team = [recruit.loadout_for(&"knight"), recruit.loadout_for(&"knight"),
		recruit.loadout_for(&"cleric"), profile.mastery.apply_individual(recruit.loadout_for(&"assassin"),
			[&"hero.assassin.quick_hands", &"hero.assassin.sharpened_fangs"])]
	arena.combat.enable_hero_progression(profile.awakened_classes)
	arena.combat.enemy_ai = false
	arena.combat.hero_ai = false
	arena.combat.tower_attack = false
	arena.combat.start(ArenaCombat.Context.DIAGNOSTIC)
	arena.combat.set_physics_process(false)
	journey.begin()
	return arena


func _kill_common(combat: ArenaCombat, source: int) -> void:
	var common := combat.lightweight_enemies.spawn(SPECIES.lightweight_pool[0], Vector2(730, 200), 1)
	common.receive_damage(100.0, source)
	common.receive_damage(100.0, source)


func _check_composition(curve: HeroProgression, hero: CombatHero) -> void:
	var setup := hero.loadout
	var reference := LegacyAttributeAdapter.resolve_hero_level(setup.resolved_profile(), 0)
	_expect(reference.values[&"ATTRIBUTE.attack_interval"] == hero.basic_interval()
		and reference.values[&"ATTRIBUTE.move_speed"] == hero.movement_speed()
		and reference.values[&"ATTRIBUTE.max_hp"] == hero.health.maximum
		and reference.values[&"ATTRIBUTE.attack_damage"] == hero.effective_attack(), "equivalência exata no nível 1")
	curve.grant(hero, 12.75)
	_expect(hero.run_level == 1 and hero.run_xp == 14.75, "XP fracionária preservada")
	hero.set_status(&"blessing", SkillStatus.new(100.0, 0, 0.15))
	hero.set_status(&"anthem", SkillStatus.new(100.0, 0, 0.25))
	hero.health.take_damage(1.0)
	hero._cooldown = 0.71
	hero.special_remaining = 2.1
	hero.movement_recovery_remaining = 0.4
	var skill_cd := hero.skill_cooldown()
	curve.grant(hero, 0.25)
	_expect(hero.run_level == 2 and hero.run_xp == 15.0, "primeiro limiar")
	for boundary in [[3, 60.0], [4, 150.0], [5, 300.0]]:
		var level: int = boundary[0]
		var xp: float = boundary[1]
		hero.health.take_damage(1.0)
		curve.grant(hero, xp - hero.run_xp - 0.25)
		_expect(hero.run_level == level - 1 and hero.run_xp == xp - 0.25
			and hero.health.current < hero.health.maximum, "sem evolução abaixo do limiar")
		curve.grant(hero, 0.25)
		_expect(hero.run_level == level and hero.run_xp == xp, "evolui exatamente no limiar")
		_near(hero.health.current, hero.health.maximum, "cura integral a cada evolução")
	_near(hero.health.maximum, setup.max_hp * 1.4, "HP linear")
	_near(hero.health.current, hero.health.maximum, "cura completa")
	_near(hero.effective_attack(), setup.attack_damage * 1.4 * 1.15, "ATK linear antes de Blessing")
	_near(hero.movement_speed(), setup.move_speed * 1.2, "movimento linear")
	_near(hero.basic_interval() / hero.attack_rate_multiplier(), setup.attack_interval * 0.8 / 1.25,
		"intervalo reduzido uma vez e Anthem separado")
	_expect(hero.health.damage_enabled and hero._cooldown == 0.71 and hero.special_remaining == 2.1
		and hero.skill_cooldown() == skill_cd and hero.movement_recovery_remaining == 0.4, "sem invencibilidade ou reset")
	hero.advance_action_clock(0.2)
	_near(hero._cooldown, 0.46, "Anthem acelera o relógio básico em execução")
	_near(hero.special_remaining, 1.9, "relógio da skill avança sem Anthem")
	hero.remove_status(&"blessing")
	hero.remove_status(&"anthem")
	_near(hero.effective_attack(), setup.attack_damage * 1.4, "expiração de Blessing preserva nível")
	_near(hero.attack_rate_multiplier(), 1.0, "expiração de Anthem")
	_expect((hero.get_node("RunLevelBadge") as Label).tooltip_text.contains("300"), "tooltip de XP")


func _check_lab(profile: SoulContractProfile) -> void:
	var lab := HeroLab.new()
	lab.classes = SoulRecruitment.CATALOG.classes
	lab.mastery = MasteryProgress.new(SoulContractProfile.MASTERY_CATALOG)
	root.add_child(lab)
	var lineup: Array[HeroLoadout] = [SoulRecruitment.new().loadout_for(&"bard")]
	lab.reset(lineup)
	lab.selected = lab.combat.living_heroes()[0]
	lab._diagnostic_level.value = 5
	lab._diagnose_level()
	_expect(lab.selected.run_level == 5 and lab.selected.run_xp == 300.0
		and lab.combat.session_context() == ArenaCombat.Context.HERO_LAB
		and not lab.combat.allows_profile_progress(), "Hero Lab usa o mesmo estado em memória")
	var reload := SoulContractProfile.new()
	_expect(reload.open("leveling") and reload.awakened_classes == profile.awakened_classes
		and not reload.awakened_classes.has(&"bard"), "Lab não persiste despertar")
	lab.free()


func _check_defeat_order(profile: SoulContractProfile) -> void:
	for boss_first in [true, false]:
		var arena := _arena(profile)
		var combat := arena.combat
		var hero := combat.living_heroes()[0]
		var boss := combat.add_boss(Vector2(550, 400))
		combat.journey.state = CombatJourney.State.BOSS
		combat.journey.boss_id = boss.spawn_id
		if boss_first:
			boss.health.take_damage(boss.health.current)
		arena.tower.health.take_damage(arena.tower.health.current)
		if not boss_first:
			boss.health.take_damage(boss.health.current)
		_expect(combat.journey.ending == CombatJourney.Ending.DEFEAT and hero.run_xp == (10.0 if boss_first else 0.0),
			"derrota no mesmo passo, crédito somente pela baixa já processada")
		arena.free()
	var fresh := _arena(profile)
	var known_hero := fresh.combat.living_heroes()[0]
	_expect(known_hero.run_level == 1 and known_hero.run_xp == 0.0, "classe desperta recomeça no nível 1")
	fresh.combat.hero_progression.grant(known_hero, 300.0)
	_expect(known_hero.run_level == 5 and known_hero.awakening_flash == 0.0
		and fresh.combat.hero_progression.awakenings.is_empty(), "nível 5 sem repetir despertar já salvo")
	fresh.free()


func _check_level_feedback(profile: SoulContractProfile) -> void:
	var arena := _arena(profile)
	var combat := arena.combat
	var hero := combat.living_heroes()[0]
	var curve := combat.hero_progression
	var badge := hero.get_node("RunLevelBadge") as HeroLevelBadge
	var fx := combat.visuals.action_visuals
	var old_text := TranslationServer.translate(&"P06_LEVEL_SHORT") % 1
	var new_text := TranslationServer.translate(&"P06_LEVEL_SHORT") % 2
	_expect(HeroLevelBadge.EFFECT.valid_sheet() and HeroLevelBadge.EFFECT.frame_count == 24,
		"spritesheet de evolução válido")
	_expect(badge.text == old_text and fx._active.is_empty(), "spawn não anima")
	curve.grant(hero, 14.0)
	hero.advance_hit_and_animation(0.0)
	_expect(badge.text == old_text and fx._active.is_empty(), "XP sem evolução não anima")
	curve.grant(hero, 1.0)
	_expect(hero.run_level == 2 and badge.text == old_text, "nível real imediato, texto aguarda pico")
	hero.advance_hit_and_animation(0.0)
	_expect(fx._active.size() == 1, "um VFX na evolução")
	var duration := HeroLevelBadge.EFFECT.sequence_duration()
	var peak_time := duration * HeroLevelBadge.PEAK_FRACTION
	fx.advance(peak_time)
	hero.advance_hit_and_animation(peak_time)
	_expect(badge.text == new_text and is_equal_approx(badge.scale.x, 1.4), "troca no pico")
	curve.grant(hero, 1.0)
	hero.advance_hit_and_animation(0.0)
	_expect(fx._active.size() == 1 and is_equal_approx(badge.scale.x, 1.4), "XP não reinicia")
	curve.grant(hero, 300.0)
	hero.advance_hit_and_animation(0.0)
	_expect(hero.run_level == 5 and fx._active.size() == 1, "salto de níveis sem sobrepor VFX")
	fx.advance(duration)
	hero.advance_hit_and_animation(duration)
	_expect(badge.text == TranslationServer.translate(&"P06_LEVEL_SHORT") % 5
		and badge.scale == Vector2.ONE and badge.modulate == Color("#fff0ae")
		and fx._active.is_empty(), "finaliza no nível real, cor máxima e sem VFX residual")
	arena.free()


func _near(actual: float, expected: float, message: String) -> void:
	_expect(is_equal_approx(actual, expected), message)


func _expect(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error("P06: " + message)
