extends RefCounted
## Each weapon uses the catalog key, never a mutable slot number or art template.
const LABEL=["普通","轻度","中度","高度","完全"]
const TINT=[Color.WHITE,Color("57f6e5"),Color("64d8ff"),Color("ba87ff"),Color("ef91ff")]
static var rules:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/void_weapons.json"))

static func stage(charge:int)->int:
	for i in range(4,0,-1):
		if charge>=rules.thresholds[i]:return i
	return 0

static func multiplier(level:int)->float:
	return 1.+rules.damage_pct[level]*.01

static func status(charge:int)->String:
	var n:=stage(charge)
	var progress:="%d / %d"%[charge,rules.thresholds[n+1]] if n<4 else "已完成"
	return "%s   %s   伤害 +%d%%"%[LABEL[n]+"异化" if n else "未异化",progress,rules.damage_pct[n]]

