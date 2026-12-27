extends RefCounted
# A reused, draw-ordered copy of just the visible enemy frames. Sample only
# when a shot is actually emitted, using the transform the player saw.
class Frame:
	var unit:Dictionary
	var dst:Rect2
	var src:Rect2
	var mirrored:bool
	var texture:Texture2D
	var feet:Vector2
var frames:Array[Frame]=[]
var count:=0
var to_local:=Transform2D.IDENTITY
var masks:={}
func begin(transform:Transform2D):
	count=0
	to_local=transform.affine_inverse()

func remember(unit:Dictionary,feet:Vector2,tex:Texture2D,dest:Rect2,region:Rect2):
	if count==frames.size():frames.append(Frame.new())
	var f:=frames[count]
	count+=1
	f.unit=unit
	f.feet=feet
	f.texture=tex
	f.src=region
	# Godot mirrors negative-width draw_texture_rect_region calls in place.
	f.mirrored=dest.size.x<0.
	f.dst=Rect2(dest.position,dest.size.abs())

func bitmap(tex:Texture2D)->BitMap:
	if not masks.has(tex):
		var path:="res://hero/masks/"+tex.resource_path.get_file().get_basename()+".res"
		masks[tex]=load(path)
	return masks[tex]

func pick(cursor:Vector2)->Dictionary:
	var pt:=to_local*cursor
	for i in range(count-1,-1,-1):
		var f:=frames[i]
		if not f.dst.has_point(pt) or f.unit.hp<=0:continue
		var uv:Vector2=(pt-f.dst.position)/f.dst.size
		if f.mirrored:uv.x=1.-uv.x
		var mask:=bitmap(f.texture)
		var atlas:Vector2=f.src.position+(uv*f.src.size).min(f.src.size-Vector2.ONE*.001)
		var pixel:=Vector2i(atlas*Vector2(mask.get_size())/f.texture.get_size())
		if mask.get_bitv(pixel):
			return {"unit":f.unit,"offset":pt-f.feet}
	return {}

