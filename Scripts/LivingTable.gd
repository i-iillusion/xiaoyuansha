# 普通圆桌的只读视图：编号固定，仅最终死亡者离开距离圆环。
# 后续空间规则可替换查询，不修改玩家的身份编号或回合数组。
class_name LivingTable
extends RefCounted

const UNREACHABLE: int = 1000000

static func ordered(players: Array, preserve_space: bool = false) -> Array[Player]:
	var result: Array[Player] = []
	for p in players:
		if p != null and not p.is_dead():
			result.append(p)
	if not preserve_space: result.sort_custom(func(a, b): return a.seat_index < b.seat_index)
	return result

static func distance(players: Array, source: Player, target: Player, preserve_space: bool = false) -> int:
	if preserve_space:
		var n := 0
		var a := -1
		var b := -1
		for p in players:
			if p != null and not p.is_dead():
				if a < 0 and p == source: a = n
				if b < 0 and p == target: b = n
				n += 1
		if a < 0 or b < 0:
			return UNREACHABLE
		var gap_fast := absi(a - b)
		return mini(gap_fast, n - gap_fast)
	var circle = ordered(players, false)
	var idx_a = circle.find(source)
	var idx_b = circle.find(target)
	if idx_a < 0 or idx_b < 0:
		return UNREACHABLE
	var gap = absi(idx_a - idx_b)
	return mini(gap, circle.size() - gap)
