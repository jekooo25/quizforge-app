class_name LeaderboardScoring
extends RefCounted
## One scoring contract shared by the battle client and leaderboard tests.
##
## The server will use the same rules when ranked submissions are added. Keep
## these values together so a balance change cannot leave the two sides apart.

const CORRECT_POINTS := 100
const MAX_SPEED_BONUS := 50
const STREAK_BONUS_PER_CORRECT := 10
const MAX_STREAK_BONUS := 50


static func speed_bonus(remaining_time: float, round_time: float, timed: bool) -> int:
	if not timed or round_time <= 0.0:
		return 0
	var fraction := clampf(remaining_time / round_time, 0.0, 1.0)
	return clampi(roundi(float(MAX_SPEED_BONUS) * fraction), 0, MAX_SPEED_BONUS)


static func streak_bonus(consecutive_correct: int) -> int:
	if consecutive_correct <= 0:
		return 0
	return mini(consecutive_correct * STREAK_BONUS_PER_CORRECT, MAX_STREAK_BONUS)


static func points_for_answer(correct: bool, timed: bool, remaining_time: float,
		round_time: float, consecutive_correct: int) -> int:
	if not correct:
		return 0
	return CORRECT_POINTS + speed_bonus(remaining_time, round_time, timed) \
		+ streak_bonus(consecutive_correct)
