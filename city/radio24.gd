extends RefCounted
## Dialogue uses the simulation clock. A message never takes input focus or
## moves a map pin. Trigger flags and the active subtitle survive a reload.
const R=preload("res://hero/roster.gd")
const BEATS=[
	[5,"调度员 林岚","燕子，听见吗？全城的钟都停了。只有你那块表还在走。"],
	[33,"林岚","给我二十四分钟，把这座城的信号从另一边切断。"],
	[114,"林岚","医院收到一辆救护车的呼叫。车牌对得上，可那辆车就在楼下。"],
	[283,"燕子","路灯一盏接一盏地灭了。有什么东西正沿着电缆爬过来。"],
	[483,"林岚","第一路断开了。你听，雨声只剩一份了。"],
	[590,"燕子","我的频道里有人在求救。用的是我的声音。"],
	[753,"林岚","记住认证口令。你说『雨停了』，我答『去看海』。"],
	[965,"陌生信号","雨停了。燕子，来空港接我。别带别人。"],
	[1000,"燕子","我可没说过前半句。林岚，你还在吗？"],
	[1130,"林岚","去看海。我还在。它能抄走声音，猜不到谁先开口。"],
	[1240,"林岚","最后一路接在空港。你能拆掉那扇门，我也能从这头断线。"],
	[1413,"燕子","海那边的灯亮了。林岚，别挂，陪我数完最后几秒。"]]

static func tick(w):
	var s=w.s
	if not s.has("radio"): s.radio={"seen":{},"until":0.,"who":"","line":""}
	var r=s.radio
	if s.time<r.until+1. or s.time>=1439.: return
	var key=""
	var who="林岚"
	var line=""
	if s.time>=5. and s.time<=30. and not r.seen.has("5"):
		key="5"
		who=BEATS[0][1]
		line=BEATS[0][2]
	elif s.rescued>0 and not r.seen.has("rescued"):
		key="rescued"
		line="刚救出来的人认得那辆救护车。他说车里的司机是他自己。"
	elif s.nests.size()<10 and not r.seen.has("first"):
		key="first"
		line="刚才有一路回声消失了。你拆掉的裂隙不会再送来援兵。"
	elif s.nests.is_empty() and not r.seen.has("clear"):
		key="clear"
		who="燕子"
		line="十个频段全静了。清掉街上的余敌，就只剩空港那扇门。"
	elif s.camp_level>0 and not r.seen.has("base"):
		key="base"
		line="收到营地的识别灯了。只要它还亮着，迷路的人就有方向。"
	elif s.camp_level>0 and w.core().is_empty() and not r.seen.has("lost"):
		key="lost"
		line="灯灭了。等级记录我这里还有，找个地方重新架起核心。"
	elif s.player.distance_to(w.gate)<760 and not r.seen.has("gate"):
		key="gate"
		line="门口那东西有实体。别和它耗，打碎门就能切断投影。"
	else:
		for beat in BEATS:
			if beat[0]>s.time: break
			if s.time-beat[0]>25 or r.seen.has(str(beat[0])): continue
			key=str(beat[0])
			who=beat[1]
			line=beat[2]
			break
	if key.is_empty(): return
	# Pick the lead once. The impostor must keep imitating the same voice,
	# even when a different client is viewing a replay or joins mid-round.
	if not r.has("operator"):r.operator=R.tag(s.players.get(1,{}))
	var lead:=R.read(r.operator)
	if who=="燕子":who=lead.call
	line=line.replace("燕子",lead.call)
	if key=="283":line=lead.line
	elif lead.radio.has(key):line=lead.radio[key]
	if key=="5":who="基金会调度 · 林岚"
	r.seen[key]=true
	r.until=s.time+6.
	r.who=who
	r.line=line
	s.field.news.push_front({"title":who+" · "+line,"p":null,"time":s.time})
	if s.field.news.size()>18: s.field.news.pop_back()

static func ending(s)->String:
	match s.outcome:
		"gate": return "空港的门碎了。无线电里只剩一声『去看海』。"
		"survive": return "城里的钟又走了。林岚在海边等你们。" if s.rescued>0 else "城里的钟又走了。林岚说，海边的路灯全亮了。"
		"extract": return "撤离舱合上前，你听到另一个自己接过了呼号。"
		"dead": return "频道里又响起了"+R.read(s.get("radio",{}).get("operator",R.tag(s.get("players",{}).get(1,{})))).call+"的声音。这次，林岚没有回答。"
	return ""

