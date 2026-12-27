extends RefCounted
static var stack:={}
static var stats:={}
static var active:=false
static func start(label:String):
	if active:stack[label]=Time.get_ticks_usec()
static func stop(label:String):
	if active and label in stack:stats.get_or_add(label,[]).append(Time.get_ticks_usec()-stack[label])
static func sample(key:String,value):
	stats.get_or_add(key,[]).append(value)
static func show():
	for tag in stats:
		var v:Array=stats[tag]
		v.sort()
		var n:=v.size()
		print("COST ",tag," avg=",roundi(float(v.reduce(func(x,y):return x+y))/n)," mid=",v[n/2]," p95=",v[int(.95*n)]," peak=",v[-1]," n=",n)
