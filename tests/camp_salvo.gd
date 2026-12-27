extends SceneTree
const Salvo=preload("res://camp/salvo.gd")
const Model=preload("res://camp/render.gd")
const Upgrade=preload("res://camp/upgrades.gd")
const COUNTS={2:[1,2,3,4,6,8],5:[1,2,3,4,6,8],8:[1,2,2,3,4,6],22:[1,1,2,2,3,4]}
var checks:=0
var errors:=0
func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		if errors<10:push_error(label)
		errors+=1
func _initialize():
	for kind in preload("res://city/equipment55.gd").IDS:
		expect(Upgrade.STYLES[kind].size()==6,kind+" · names")
	for level in 6:
		expect(Model.Fixtures.LAMPS[level].size()==[2,3,4,6,7,11][level],"lamp bank")
		expect(Model.Fixtures.FANS[level].size()==[1,1,2,1,2,4][level],"cooling fans")
		for id in 24:expect(Model.height(id,level)>0.,"height")
	for source in ["motion","rotors"]:
		var atlas:=Image.new()
		expect(atlas.load_png_from_buffer(FileAccess.get_file_as_bytes("res://camp/"+source+".png"))==OK,"raw sheet")
		var first:=0 if source=="motion" else 3
		for level in range(first,first+3):
			for k in COUNTS:
				var tips:Array=Salvo.Ports.OUTLETS[k][level]
				var count:int=COUNTS[k][level]
				var name:="%s %s Lv%d"%[source,k,level]
				expect(tips.size()==count,name+" count")
				var used:Dictionary={}
				for i in count:
					var j:=Salvo.barrel_index(k,count,i)
					expect(j>=0 and j<count and not used.has(j),name+" cycle")
					used[j]=true
				expect((count-1)*Salvo.STEP[k]+.06<({2:.45,5:6.,8:.2,22:8.})[k],name+" cadence")
				for frame in 32:
					var dir:=Salvo.forward(frame)
					expect(Salvo.displacement(k,level,.91,dir).is_zero_approx(),name+" return")
					var tile:int=(level%3)*192+Model.ARTICULATED[k]*32+frame
					var start:=Vector2i(tile%24,tile/24)*168
					for tip:Vector3 in tips:
						var projected:=Salvo.project(tip,dir)-Vector2.UP*.85*Salvo.Z_PROJ
						var theta:=PI*.25-frame*PI/16.
						var local:=Vector2(tip.x,tip.y).rotated(theta)
						expect(projected.distance_to(Model.iso(local.x,local.y,tip.z))<.0001,name+" axes")
						var pixel:=Vector2i((Vector2(.5,Salvo.Ports.ANCHOR)+projected/Salvo.Ports.SPAN)*168.)
						var safe:=Rect2i(3,3,162,162).has_point(pixel)
						expect(safe,name+" muzzle inset")
						if safe:
							var hit:=false
							for dx in range(-2,3):
								for dy in range(-2,3):
									if atlas.get_pixelv(start+pixel+Vector2i(dx,dy)).a>.31:hit=true
							expect(hit,name+" empty muzzle frame %d"%frame)
	print("CAMP_SALVO checks=",checks," errors=",errors)
	quit(1 if errors else 0)

