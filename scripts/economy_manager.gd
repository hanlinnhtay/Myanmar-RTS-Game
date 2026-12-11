class_name EconomyManager
extends RefCounted
## Event-driven, Gold-only economy. No per-frame processing is required.

signal gold_changed(player_id: int, new_amount: int, delta: int)

const PLAYER_COUNT := 8
const STARTING_GOLD := 800
const UNIT_GOLD_COSTS := {
	"worker": 50, "swordsman": 45, "archer": 50, "spearman": 40,
	"shieldman": 55, "cavalry": 100, "elephant": 180, "monk": 120,
	"cannon": 200, "transport": 100, "cannon_boat": 220
}
const BUILDING_GOLD_COSTS := {
	"palace": 0, "barracks": 180, "stable": 250, "temple": 220,
	"harbor": 250, "siege": 300, "wall": 15, "gate": 80,
	"bow_tower": 150, "cannon_tower": 280, "mine": 250
}

var player_gold: Array[int] = []

func initialize(player_count: int = PLAYER_COUNT, starting_gold: int = STARTING_GOLD) -> void:
	player_gold.resize(maxi(1, player_count))
	for i in player_gold.size():
		player_gold[i] = starting_gold

func get_gold(player_id: int) -> int:
	if player_id < 0 or player_id >= player_gold.size():
		return 0
	return player_gold[player_id]

func can_afford(player_id: int, amount: int) -> bool:
	return amount >= 0 and get_gold(player_id) >= amount

func spend(player_id: int, amount: int) -> bool:
	if amount < 0 or not can_afford(player_id, amount):
		return false
	player_gold[player_id] -= amount
	gold_changed.emit(player_id, player_gold[player_id], -amount)
	return true

func add_gold(player_id: int, amount: int) -> bool:
	if player_id < 0 or player_id >= player_gold.size() or amount <= 0:
		return false
	player_gold[player_id] += amount
	gold_changed.emit(player_id, player_gold[player_id], amount)
	return true

func set_gold(player_id: int, amount: int) -> bool:
	if player_id < 0 or player_id >= player_gold.size() or amount < 0:
		return false
	var change := amount - player_gold[player_id]
	if change == 0:
		return true
	player_gold[player_id] = amount
	gold_changed.emit(player_id, amount, change)
	return true
