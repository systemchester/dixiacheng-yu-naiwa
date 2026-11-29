extends RefCounted

# Each company groups enemies by the encounter AI they can portray: infantry, scout, caster, runner, shield.
const COMPANIES := [
	[
		[["bell_sentinel", "铸狱钟卫"], ["furnace_overseer", "黑炉监工"]],
		[["chain_headsman", "断链刽子手"], ["rivet_core", "熔钉虫群核心"]],
		[["steam_riveter", "蒸汽铆钉工"], ["page_scribe", "残页书记"]],
		[["sluice_golem", "八角闸门傀儡"], ["wheel_commander", "转轮司令"], ["hollow_subject", "空盔试验体"]],
		[["bronze_bulwark", "铜脊盾徒"]],
	],
	[
		[["sarcophagus_porter", "石棺搬运者"], ["wax_vassal", "蜡封侍从"]],
		[["stele_lancer", "断碑枪卒"], ["bone_dealer", "骨牌赌徒"], ["seam_wraith", "缝衣匠魂"]],
		[["silent_acolyte", "哑钟祭徒"], ["mourning_statue", "失名哭雕"], ["mirror_pallbearer", "倒影抬棺人"]],
		[["bronze_lord", "铜面墓主"]],
		[["burial_guard", "密葬铁卫"]],
	],
	[
		[["salt_delver", "岩盐矿徒"], ["cable_hauler", "矿缆拖曳者"], ["soot_sweeper", "煤尘清运工"]],
		[["vein_warden", "矿脉守门者"]],
		[["jade_magnet", "翡翠磁傀"], ["lookout_rig", "探井瞭望机"], ["prism_witness", "水晶证人"]],
		[["crystal_driller", "裂晶钻卫"], ["blast_prisoner", "爆岩囚徒"]],
		[["obsidian_cutter", "黑曜切割者"]],
	],
	[
		[["still_apprentice", "蒸馏学徒甲"]],
		[["drip_walker", "滴漏移行体"], ["formula_raider", "配方掠夺者"], ["vial_pikeman", "釉瓶长枪手"]],
		[["powder_scribe", "粉剂抄写员"], ["vial_gel", "凝胶试管体"], ["sulfur_tutor", "黄粉授课人"]],
		[["cauldron_keeper", "酸釜看门人"], ["cracked_crucible", "裂壶检定官"]],
		[["glaze_guard", "黑釉玻璃卫"]],
	],
	[
		[["crimson_sentry", "绯旗哨卫"], ["blade_salvager", "断刃回收人"]],
		[["fang_guard", "逆牙甲士"], ["bronze_helm", "铜缝盔灵"]],
		[["frame_arbalist", "空架弩卒"], ["spring_slinger", "复位弹弓机"]],
		[["ring_pugilist", "震环拳卫"], ["lance_commander", "矛冠司令"], ["chain_executioner", "锁阵处刑官"]],
		[["fallen_rampart", "坍塌壁垒"]],
	],
]

const DUNGEON_COMPANIES := {1: [0, 2], 2: [3], 3: [1, 4], 6: [1, 3]}
const HEIGHTS := [105.0, 92.0, 98.0, 115.0, 111.0]
const RADII := [27.0, 24.0, 25.0, 32.0, 30.0]

static func pick(dungeon: int, role: int, in_tower: bool) -> Dictionary:
	var groups: Array = DUNGEON_COMPANIES.get(dungeon, [])
	if in_tower:
		groups = [0, 1, 2, 3, 4]
	if groups.is_empty():
		return {}
	var company: Array = COMPANIES[groups.pick_random()]
	var entries: Array = company[role]
	if entries.is_empty():
		return {}
	var entry: Array = entries.pick_random()
	return {"species": entry[0], "title": entry[1], "height": HEIGHTS[role], "radius": RADII[role], "speed": 1.0}
