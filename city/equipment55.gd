extends RefCounted
const Model=preload("res://camp/render.gd")
const IDS=["core","barricade","gun","lab","tower","mortar","spikes","radar","hmg","wall","lamp","generator","solar","windmill","anomaly_gen","containment","workbench","converter","fabricator","food_synth","med_station","potion_brewer","cannon","storage"]
static func online(g,b):
	var d=g.s.field
	if b.is_empty() or b.hp<=0: return false
	if b.kind in ["gun","mortar","cannon"]:return true
	# Membership uses the same object as the current power grid. Comparing
	# every dictionary in the camp for every drawn prop was quadratic.
	if b.has("id"):
		if not is_same(g.field.base_by_id.get(b.id),b):return false
	elif not g.field.base_nodes.has(b):return false
	match b.kind:
		"generator":return d.fuel>0
		"solar":return not g.night()
		"windmill","containment":return true
		"anomaly_gen":return d.energy>0
		"hmg":return b.get("staffed",false) and d.load<=d.power
	return d.load<=d.power

static func draw(v,kind,p:Vector2,w:float,tint:Color,b:Dictionary={}):
	var idx:=IDS.find(kind)
	if idx<0:
		v.prop(v.art_id(kind),p,w,tint)
		return
	Model.draw(v,idx,p,w,tint,b,online(v.game,b))
