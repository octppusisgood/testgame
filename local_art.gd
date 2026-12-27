extends RefCounted
## PNGs belong to the game folder next to the external content pack. A draft
## can refer to the same bytes as the live pack. No script or resource paths
## are evaluated. Textures are shared by records and never serialized in saves.
const Guard=preload("res://content_guard.gd")
const PARTS=["body_png","action_png","magazine_png"]
const LIMIT=8*1024*1024

static func filename_ok(name:String)->bool:
	if not name.ends_with(".png"): return false
	var stem=name.trim_suffix(".png")
	if stem.length()>96 or not stem.is_valid_identifier(): return false
	for i in stem.length():
		if stem.unicode_at(i)>=128: return false
	var lower=stem.to_lower()
	if lower in ["nul","con","prn","aux"]: return false
	return not (lower.length()==4 and lower.left(3) in ["lpt","com"] and lower.right(1).is_valid_int())

static func dim_ok(w:int,h:int,icon:bool)->bool:
	if icon: return w==h and w>=16 and w<=1024
	return w in [480,960,1440,1920] and 480*h==w*176

static func u32(data:PackedByteArray,offset:int)->int:
	return (int(data[offset])<<24)|(int(data[offset+1])<<16)|(int(data[offset+2])<<8)|int(data[offset+3])

static func load_png(bank:Dictionary,name:String,icon:bool)->bool:
	if not filename_ok(name): return Guard.reject("本地原画文件名无效 · "+name)
	if bank.has(name):
		var tex:Texture2D=bank[name]
		return dim_ok(tex.get_width(),tex.get_height(),icon) or Guard.reject("图片用途与尺寸不符 · "+name)
	var base=OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
	var path=base.path_join("UserArt").path_join(name)
	var input=FileAccess.open(path,FileAccess.READ)
	if input==null: return Guard.reject("缺少 UserArt/"+name)
	if input.get_length()<33 or input.get_length()>LIMIT: return Guard.reject("图片文件大小无效 · "+name)
	var data=input.get_buffer(input.get_length())
	input.close()
	if u32(data,0)!=0x89504e47 or u32(data,4)!=0x0d0a1a0a or u32(data,12)!=0x49484452: return Guard.reject("需要 PNG 格式 · "+name)
	if not dim_ok(u32(data,16),u32(data,20),icon): return Guard.reject("原画尺寸有误 · "+name)
	var image=Image.new()
	if image.load_png_from_buffer(data)!=OK or image.is_empty(): return Guard.reject("原画解码失败 · "+name)
	if not dim_ok(image.get_width(),image.get_height(),icon): return Guard.reject("原画尺寸不符 · "+name)
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	bank[name]=ImageTexture.create_from_image(image)
	return true

static func apply(bank:Dictionary,row:Dictionary,gun:bool)->bool:
	if gun:
		if row.get("body_png","")=="":
			if row.get("action_png","")!="" or row.get("magazine_png","")!="": return Guard.reject("本地枪械缺少枪身层")
			return true
		if row.kind!="gun" or (row.art==2 and row.get("magazine_png","")!=""): return Guard.reject("原画与动作模板不兼容")
		var layers=[]
		for part in PARTS:
			var name=row.get(part,"")
			if name!="" and not load_png(bank,name,false): return false
			layers.append(bank.get(name,null))
		row.art_layers=layers
	elif row.get("icon_png","")!="":
		if not load_png(bank,row.icon_png,true): return false
		row.art_icon=bank[row.icon_png]
		row.sprite=-2
	return true

