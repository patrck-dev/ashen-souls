extends Resource

## Ordem de SoulChoices.Category: ofensiva, suporte, torre, recrutamento, contrato, passiva de herói.
@export var base_weights: PackedFloat32Array
## Faixas em ordem crescente. X = mínimo inclusivo de recrutados vivos, Y = multiplicador.
@export var army_multipliers: PackedVector2Array
## Base group probability, before army size, Pact of Rebirth and the guarantee.
@export_range(0.0, 1.0, 0.01) var recruitment_base_probability := 0.30
@export_range(0, 10, 1) var max_consecutive_enhancement_offers := 2


func army_multiplier(living_recruits: int) -> float:
	var multiplier := 1.0
	for bracket in army_multipliers:
		if living_recruits < bracket.x:
			break
		multiplier = bracket.y
	return multiplier


## Apply legacy recruitment modifiers to the group's relative odds, not each slot.
func recruitment_probability(living_recruits: int, recruitment_factor := 1.0) -> float:
	var base := clampf(recruitment_base_probability, 0.0, 1.0)
	var weight := base * maxf(0.0, army_multiplier(living_recruits) * recruitment_factor)
	var total := weight + 1.0 - base
	return weight / total if total > 0.0 else 0.0
