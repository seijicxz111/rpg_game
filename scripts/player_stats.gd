## player_stats.gd
## Autoload as "PlayerStats"

extends Node

# ── Signals ───────────────────────────────────────────────────
signal xp_changed(current_xp: int, xp_to_next: int)
signal level_changed(new_level: int)
signal leveled_up(new_level: int, grants: Dictionary)
signal stats_changed  # emitted whenever a stat point is spent
signal weapon_upgrade_changed(new_level: int)

# ── Level / XP ────────────────────────────────────────────────
var level: int = 1
var xp: int    = 0

const MAX_LEVEL: int   = 50
const BASE_XP: int     = 80
const XP_GROWTH: float = 1.5
const HEALTH_PER_LEVEL: int = 4
const MAX_WEAPON_UPGRADE_LEVEL: int = 5
const WEAPON_UPGRADE_DAMAGE_PER_LEVEL: int = 2

# ── Stat Points ───────────────────────────────────────────────
var stat_points: int = 0   # unspent points available to allocate

# ── Stats ─────────────────────────────────────────────────────
var str_stat: int = 1   # Strength  — attack damage, knockback
var agi_stat: int = 1   # Agility   — move speed, stamina max, stamina regen
var vit_stat: int = 1   # Vitality  — max HP, damage reduction
var dex_stat: int = 1   # Dexterity — crit chance, crit damage
var int_stat: int = 1   # Intel     — reserved for mage path
var weapon_upgrade_level: int = 0

# ── Stat effect values (read by player.gd / combat) ───────────
func get_damage_bonus() -> float:
	return minf((str_stat - 1) * 0.03, 1.20)

func get_flat_damage_bonus() -> int:
	return mini(floori(float(str_stat - 1) / 4.0), 24)

func get_level_damage_bonus() -> int:
	return floori(float(maxi(level, 1) - 1) / 2.0)

func get_weapon_upgrade_level() -> int:
	return weapon_upgrade_level

func get_weapon_damage_bonus() -> int:
	return weapon_upgrade_level * WEAPON_UPGRADE_DAMAGE_PER_LEVEL

func can_upgrade_weapon() -> bool:
	return weapon_upgrade_level < MAX_WEAPON_UPGRADE_LEVEL

func upgrade_weapon() -> bool:
	if not can_upgrade_weapon():
		return false
	weapon_upgrade_level += 1
	weapon_upgrade_changed.emit(weapon_upgrade_level)
	stats_changed.emit()
	return true

func get_knockback_bonus() -> float:
	return minf((str_stat - 1) * 0.04, 0.60)

func get_speed_bonus() -> float:
	return (agi_stat - 1) * 0.03          # +3% move speed per AGI point

func get_stamina_bonus() -> int:
	return (agi_stat - 1) * 5             # +5 max stamina per AGI point

func get_stamina_regen_bonus() -> float:
	return (agi_stat - 1) * 1.0           # +1 regen/sec per AGI point

func get_hp_bonus() -> int:
	return (vit_stat - 1) * 6             # +6 max HP per VIT point

func get_damage_reduction() -> float:
	return min((vit_stat - 1) * 0.01, 0.40)  # +1% reduction per VIT, cap 40%

func get_crit_chance_bonus() -> float:
	return minf((dex_stat - 1) * 0.006, 0.16)

func get_crit_damage_bonus() -> float:
	return minf((dex_stat - 1) * 0.015, 0.30)

func get_attack_speed_bonus() -> float:
	return minf((dex_stat - 1) * 0.010, 0.20)

func get_accuracy_bonus() -> float:
	return minf((dex_stat - 1) * 0.006, 0.08)

func get_evasion_bonus() -> float:
	return minf((dex_stat - 1) * 0.005, 0.07)

# ── Spend a stat point ────────────────────────────────────────
func spend_point(stat: String) -> bool:
	if stat_points <= 0:
		return false
	match stat:
		"str": str_stat += 1
		"agi": agi_stat += 1
		"vit": vit_stat += 1
		"dex": dex_stat += 1
		"int": int_stat += 1
		_: return false
	stat_points -= 1
	stats_changed.emit()
	return true

func reset_allocated_stats() -> void:
	var refunded_points := maxi(str_stat - 1, 0) + maxi(agi_stat - 1, 0) + maxi(vit_stat - 1, 0) + maxi(dex_stat - 1, 0) + maxi(int_stat - 1, 0)
	str_stat = 1
	agi_stat = 1
	vit_stat = 1
	dex_stat = 1
	int_stat = 1
	stat_points += refunded_points
	emit_current_values()

func _ready() -> void:
	emit_current_values()

# ── XP formula ────────────────────────────────────────────────
func _total_xp_for_level(n: int) -> int:
	if n <= 1:
		return 0
	return roundi(BASE_XP * pow(n - 1, XP_GROWTH))

func xp_in_level() -> int:
	if level >= MAX_LEVEL:
		return 0
	return xp - _total_xp_for_level(level)

func xp_needed_this_level() -> int:
	if level >= MAX_LEVEL:
		return 1
	return _total_xp_for_level(level + 1) - _total_xp_for_level(level)

func xp_to_next_level() -> int:
	if level >= MAX_LEVEL:
		return 0
	return maxi(xp_needed_this_level() - xp_in_level(), 0)

# ── Add XP ────────────────────────────────────────────────────
func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	if level >= MAX_LEVEL:
		xp_changed.emit(xp_in_level(), xp_needed_this_level())
		return
	xp = mini(xp + amount, _total_xp_for_level(MAX_LEVEL))
	while level < MAX_LEVEL and xp >= _total_xp_for_level(level + 1):
		level += 1
		stat_points += 1   # earn 1 point per level
		var grants := { "health": HEALTH_PER_LEVEL }
		level_changed.emit(level)
		leveled_up.emit(level, grants)
		print("[PlayerStats] Level up! Now level %d (+%d HP) | Next level: %d XP" % [level, HEALTH_PER_LEVEL, xp_needed_this_level()])
	xp_changed.emit(xp_in_level(), xp_needed_this_level())

func emit_current_values() -> void:
	xp_changed.emit(xp_in_level(), xp_needed_this_level())
	level_changed.emit(level)
	stats_changed.emit()
	weapon_upgrade_changed.emit(weapon_upgrade_level)

# ── Save / Load ───────────────────────────────────────────────
func get_save_data() -> Dictionary:
	return {
		"level": level, "xp": xp,
		"stat_points": stat_points,
		"str": str_stat, "agi": agi_stat, "vit": vit_stat,
		"dex": dex_stat, "int": int_stat,
		"weapon_upgrade_level": weapon_upgrade_level,
	}

func apply_save_data(data: Dictionary) -> void:
	level       = clampi(int(data.get("level", 1)), 1, MAX_LEVEL)
	xp          = clampi(int(data.get("xp", 0)), 0, _total_xp_for_level(MAX_LEVEL))
	stat_points = maxi(int(data.get("stat_points", 0)), 0)
	str_stat    = clampi(int(data.get("str", 1)), 1, MAX_LEVEL)
	agi_stat    = clampi(int(data.get("agi", 1)), 1, MAX_LEVEL)
	vit_stat    = clampi(int(data.get("vit", 1)), 1, MAX_LEVEL)
	dex_stat    = clampi(int(data.get("dex", 1)), 1, MAX_LEVEL)
	int_stat    = clampi(int(data.get("int", 1)), 1, MAX_LEVEL)
	weapon_upgrade_level = clampi(int(data.get("weapon_upgrade_level", 0)), 0, MAX_WEAPON_UPGRADE_LEVEL)
	emit_current_values()
