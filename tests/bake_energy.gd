extends SceneTree
# Offline sprite atlas. The moving eddies, motes and glow cost one quad at runtime.
func _initialize():
	var sheet=Image.create_empty(384,384,false,Image.FORMAT_RGBA8)
	for k in 16:
		var phase=k*TAU/16.
		var offset=Vector2i(k%4,k/4)*96
		for y in 96:
			for x in 96:
				var q=(Vector2(x,y)-Vector2(47.5,47.5))/22.
				var r=q.length()
				var a=q.angle()-phase
				var flow=a+r*2.9+.14*sin(3.*a-2.*r+phase)
				var edge=r+.044*sin(a*3.-r*6.)+.024*cos(a*5.+phase)
				var base=Color("310f74").lerp(Color("008ba8"),.5+.5*cos(flow))
				var side=.5+.5*sin(flow)
				var bright=Color("ac47ff").lerp(Color("16ffed"),smoothstep(.25,.75,side))
				var arc=pow(.5+.5*cos(2.*flow),4.)
				var surf=1.-smoothstep(.94,1.02,edge)
				var col=base*.68+bright*(.24+.33*arc)
				col+=bright*(.6*exp(-90.*pow(edge-.83,2.))+.7*arc)
				col+=Color("f3ffff")*(.92*exp(-9.*r*r)+.25*exp(-7.*absf(edge-.82)))
				var cloud=bright*(.58+.5*arc)
				var alpha=.56*exp(-3.*maxf(r-.92,0.))
				if edge>1.:
					var curl=smoothstep(.4,1.,arc)*exp(-80.*pow(edge-1.21,2.))
					cloud+=bright*curl
					alpha+=.75*curl
				col=cloud.lerp(col,surf)
				alpha=lerpf(alpha,1.,1.-smoothstep(1.,1.12,edge))
				for j in 4:
					var spot=Vector2.from_angle(phase+j*1.58)*(1.17+.30*sin(phase+j*4.))
					var dv=(q-spot).abs()
					var glint=exp(-16.*(minf(dv.x,dv.y)*3.+dv.length()*.32))
					col+=Color("d7ffff")*glint*2.
					alpha+=glint*1.7
				col.a=clampf(alpha*(1.-smoothstep(1.57,2.06,r)),0.,1.)
				sheet.set_pixelv(offset+Vector2i(x,y),col)
	var e=sheet.save_png("res://ui/void_energy.png")
	quit(e)

