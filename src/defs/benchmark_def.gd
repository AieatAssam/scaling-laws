class_name BenchmarkDef
extends ContentDef
## Achievement. Unlocks once when all `conditions` hold; `effects` apply once and persist across resets.

## One of: bronze, silver, gold, platinum, diamond, cosmic.
@export var badge: String = "bronze"
@export var conditions: Array[Dictionary] = []
@export var effects: Array[Dictionary] = []
## Sets are evaluated after their component badges so the reward lands in the same tick.
@export var order: int = 0


func reward_text() -> String:
	if id.begins_with("beacon_"):
		return "%s beacon" % id.trim_prefix("beacon_").capitalize()
	return Fx.effects_text(effects)
