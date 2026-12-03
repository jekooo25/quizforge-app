class_name BattleRules
extends RefCounted
## Shared battle outcome rules. Keep the win threshold here so the battle,
## tests, and future result views cannot drift apart.

const TARGET_CORRECT_RATIO := 0.7


static func required_correct(question_count: int) -> int:
	return ceili(TARGET_CORRECT_RATIO * float(maxi(1, question_count)))


static func damage_per_correct(enemy_max_hp: int, question_count: int) -> int:
	return ceili(float(maxi(1, enemy_max_hp)) / float(required_correct(question_count)))


static func max_safe_wrong(question_count: int) -> int:
	# Keep the player alive through every run that stays within the 30% wrong
	# allowance. One is the floor for very short demo encounters.
	return maxi(1, int(floor(float(maxi(1, question_count)) * (1.0 - TARGET_CORRECT_RATIO))))


static func damage_per_wrong(player_max_hp: int, question_count: int) -> int:
	var safe_wrong := max_safe_wrong(question_count)
	return maxi(1, int(floor(float(maxi(2, player_max_hp) - 1) / float(safe_wrong))))


static func wins(correct_count: int, question_count: int) -> bool:
	return correct_count >= required_correct(question_count)
