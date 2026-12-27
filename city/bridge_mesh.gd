extends "res://city/pavement.gd"
## Immutable bridge ink in local coordinates. One draw per railing, with
## the same live alpha as the player passes under the span. Only the lamps
## change between night and day. A one-pixel fringe smooths the silhouettes.

func stroke(a:Vector2,b:Vector2,width:float,col:Color):
	var n:Vector2=a.direction_to(b).orthogonal()
	var inner:=maxf(.04,width*.5-.43)
	var base:=xy.size()
	for d in [-inner-.94,-inner,inner,inner+.94]:
		var c:=Color(col,0.) if absf(d)>inner else col
		xy.append(a+n*d)
		xy.append(b+n*d)
		rgba.append(c)
		rgba.append(c)
	for j in 3:
		var k:=base+2*j
		idx.append_array(PackedInt32Array([k,k+1,k+2,k+2,k+1,k+3]))

func rivet(at:Vector2,r:float,col:Color):
	var n:=maxi(12,int(r*2.))
	var base:=xy.size()
	xy.append(at)
	rgba.append(col)
	for j in n:
		var axis:=Vector2.from_angle(j*TAU/n)
		xy.append(at+axis*(r-.46))
		xy.append(at+axis*(r+.46))
		rgba.append(col)
		rgba.append(Color(col,0.))
		var k:=base+1+2*j
		var next:=base+1+2*((j+1)%n)
		idx.append_array(PackedInt32Array([base,k,next,k,k+1,next,next,k+1,next+1]))

func beam(a:Vector2,b:Vector2,w:float,c:Color):
	stroke(a,b,w+2.5,Color(.085,.13,.19,c.a))
	stroke(a,b,w,c)
	if w>4:
		var edge:=Vector2(0,w*.29)
		stroke(a-edge,b-edge,w*.21,Color(c.lightened(.3),c.a))

func bake(i:int,half:Vector2)->ArrayMesh:
	var a:Vector2= -half
	var b:Vector2=half
	var col:Color=[Color("335e80"),Color("ebddba"),Color("26847f"),Color("b85c4e")][i]
	var railcolor=Color("64758b",col.a)
	beam(a,b,13.,railcolor)
	var up=Vector2(0,-36.)
	for j in range(13):
		var q=a.lerp(b,j/12.)
		beam(q,q+up,4. if j%3 else 8.,col)
		if j%3==0 and i in [1,2]:
			rivet(q+up,4.,Color("ffe1a7",col.a))
	beam(a+up,b+up,7.,col)
	beam(a+up*.5,b+up*.5,2.,railcolor)
	if i==0 or i==3:
		var end_a=a
		var end_b=b
		for j in range(9):
			var point=a.lerp(b,j/8.)
			var rise=34.+(sin(j*PI/8.)*88. if i==3 else (88. if j>0 and j<8 else 30.))
			var above=point-Vector2(0,rise)
			if j:
				beam(end_b,above,9.,col)
				beam(end_a,above,5.,railcolor)
				if i==0: beam(end_b,point,4.,col)
			beam(point,above,6.,col)
			rivet(above,4.,Color(col.lightened(.26),col.a))
			end_a=point
			end_b=above
	for q in [a,b]:
		var head=q-Vector2(0,70 if i in [1,2] else 107)
		beam(q,head,14.,col)
		rivet(head,8.,Color("344357",col.a))
		rivet(head,5.,Color("ffe4a7",col.a))
	return make_mesh()
