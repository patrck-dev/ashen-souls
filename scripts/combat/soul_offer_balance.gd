extends Resource

## Ordem de SoulChoices.Category: ofensiva, suporte, torre, recrutamento, contrato, passiva de herói.
@export var base_weights: PackedFloat32Array
## Faixas em ordem crescente. X = mínimo inclusivo de recrutados vivos, Y = multiplicador.
@export var army_multipliers: PackedVector2Array


func army_multiplier(living_recruits: int) -> float:
	var multiplier := 1.0
	for bracket in army_multipliers:
		if living_recruits < bracket.x:
			break
		multiplier = bracket.y
	return multiplier
