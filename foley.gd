extends Node
## Short, locally synthesized one-shots. A separate voice pool per effect keeps
## a running step, a gun report and the impact from cutting each other off.

const RATE := 24000
# Duration (seconds), linear peak per voice, maximum concurrent voices.
# Limit high-rate repeats per weapon so a burst cannot steal another effect.
const EFFECTS := {
	"tool_rue":[.34,.092,1],
	"tool_ratchet":[.42,.115,1],
	"tool_echo":[.45,.071,1],
	"tool_polaris":[.38,.065,1],
	"tool_strike":[.51,.135,1],
	"tool_alt_rue":[.52,.08,1],
	"tool_alt_ratchet":[.49,.095,1],
	"tool_alt_echo":[.59,.09,1],
	"tool_alt_polaris":[.50,.07,1],
	"shot": [0.211, 0.124, 2],
	"pistol":[.24,.129,2],
	"smg":[.153,.093,2],
	"shotgun":[.60,.165,1],
	"rifle":[.27,.123,2],
	"sniper":[.88,.155,1],
	"lmg":[.315,.138,2],
	"throw":[.265,.093,1],
	"rocket":[.51,.135,1],
	"slash":[.216,.085,1],
	"explosion":[.6,.156,2],
	"skill":[.24,.05,1],
	"slide":[.34,.092,1],
	"hit": [0.094, 0.060, 2],
	"xp": [.12,.072,2],
	"kill": [0.216, 0.079, 2],
	"jump": [0.208, 0.061, 1],
	"land": [0.180, 0.070, 1],
	"step": [0.117, 0.036, 2],
	"hurt": [0.259, 0.090, 1],
	"reload": [0.578, 0.068, 1],
}

var mixer
var _voices := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# A headless authority has no output. Do not allocate WAVs or leave
	# an in-flight voice waiting for the dummy mixer when the scene quits.
	if DisplayServer.get_name()=="headless":return
	# Never advance the gameplay RNG while building or playing sounds.
	_rng.seed = 774201
	for key in EFFECTS:
		var spec: Array = EFFECTS[key]
		var clip := _synthesize(key, spec[0], spec[1])
		var pool: Array[AudioStreamPlayer] = []
		for index in int(spec[2]):
			var voice := AudioStreamPlayer.new()
			voice.stream = clip
			add_child(voice)
			pool.append(voice)
		_voices[key] = pool
	mixer=preload("res://senses/mixer.gd").new()
	add_child(mixer)
	mixer.boot(_voices)


func silence():
	if mixer:mixer.silence()
	for pool in _voices.values():
		for voice in pool:
			if voice.playing:voice.stop()

func fire(i:int,quiet:=false):
	play(["pistol","smg","shotgun","rifle","sniper","lmg","throw","rocket","slash"][i],-8. if quiet else 0.)

func play(key: String,db:=0.) -> void:
	if not _voices.has(key): return
	for voice in _voices.get(key, []):
		if not voice.playing:
			voice.volume_db=db
			voice.pitch_scale = _rng.randf_range(0.953, 1.045)
			voice.play()
			return


# Soft attack on every transient, including the delayed parts of a reload.
func _pulse(t: float, start: float, decay: float, attack := 0.002) -> float:
	var age := t - start
	if age <= 0.0:
		return 0.0
	return smoothstep(0.0, attack, age) * exp(-age / decay)


func _synthesize(key: String, duration: float, peak: float) -> AudioStreamWAV:
	var count := int(RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var high := 0.0
	var mid := 0.0
	var low := 0.0
	var maximum := 0.001
	for i in count:
		var t := float(i) / RATE
		# Subtract adjacent low-pass bands to avoid hiss and subsonic noise.
		var noise := _rng.randf_range(-1.0, 1.0)
		high += 0.56 * (noise - high)
		mid += 0.23 * (high - mid)
		low += 0.056 * (mid - low)
		var grain := high - mid
		var body := mid - low
		var s := 0.0
		match key:
			"tool_rue":
				s=(grain+body*.64)*(_pulse(t,.0,.033)+_pulse(t,.066,.043))
				s+=.28*sin(TAU*(824.-1038.*t)*t)*_pulse(t,.016,.067)
			"tool_ratchet":
				s=(low*2.3+body)*_pulse(t,.02,.079,.037)
				s+=(.94*grain+.76*low+sin(3864.*t)*.27+sin(6847.*t)*.14)*_pulse(t,.126,.051)
			"tool_echo":
				s=(sin(TAU*(606.+904.*t)*t)+.36*sin(TAU*(591.+741.*t)*t))*_pulse(t,.01,.117,.018)
				s+=low*_pulse(t,.08,.104)
			"tool_polaris","tool_alt_polaris":
				var freq:=860. if key=="tool_polaris" else 1197.
				s=.58*sin(TAU*freq*t)*(_pulse(t,.01,.031)+_pulse(t,.121,.039))
				s+=(low*1.63+body*.66)*_pulse(t,.14,.064)
			"tool_strike":
				s=(low*1.8+body+.34*sin(TAU*(142.*t-172.*t*t)))*_pulse(t,.035,.134,.004)
				s+=.48*grain*_pulse(t,.012,.038)
			"tool_alt_rue":
				s=(.26*body+sin(TAU*(419.+666.*t)*t))*_pulse(t,.017,.102,.019)
				s+=.65*sin(TAU*(749.+317.*t)*t)*_pulse(t,.16,.082)
			"tool_alt_ratchet":
				for j in 5:s+=(grain+.48*body+.18*sin(7122.*t))*_pulse(t,j*.061,.018)
				s+=low*_pulse(t,.276,.063)
			"tool_alt_echo":
				s=(sin(TAU*(435.-560.*t)*t)+.39*sin(TAU*(432.+277.*t)*t))*_pulse(t,.05,.18,.051)
				s+=low*1.9*_pulse(t,.192,.052)
			"shot":
				# Muzzle crack, falling pressure pulse, then a short reflection.
				s = (1.15 * grain + 2.5 * body) * _pulse(t, 0.0, 0.019, 0.0013)
				s += (0.54 * sin(TAU * (82.0 * t + 2.0 * (1.0 - exp(-81.0 * t)))) + 2.3 * low) * _pulse(t, 0.0, 0.049)
				s += (0.55 * body + low) * _pulse(t, 0.039, 0.044, 0.006)
			"pistol","smg","shotgun","rifle","sniper","lmg":
				var item=["pistol","smg","shotgun","rifle","sniper","lmg"].find(key)
				var base=[152.,173.,71.,117.,78.,65.][item]
				var tail=[.028,.017,.097,.058,.133,.072][item]
				var grit=[.9,1.35,.48,1.28,1.4,.67][item]
				var crack=.61*grain*grit+body*.92+low*1.08
				s=crack*_pulse(t,0.,.012+tail*.14,.00085)
				s+=(low*1.41+.29*sin(TAU*(base*t+1.15*(1.-exp(-100.*t)))))*_pulse(t,0.,tail)
				s+=crack*.39*_pulse(t,.017+tail*.46,tail*.77)
				if item in [2,4]:
					var a=.232 if item==2 else .354
					var b=.44 if item==2 else .653
					s+=(grain*.28+body*.57)*(_pulse(t,a,.034)+_pulse(t,b,.018))
					s+=.34*low*_pulse(t,a,.061,.022)
				if item==5: s+=.4*body*_pulse(t,.075,.041)
			"rocket","explosion":
				s=(2.5*low+.61*body+.19*grain)*_pulse(t,0.,.16,.003)
				s+=.23*sin(TAU*(45.*t+.95*(1.-exp(-80.*t))))*_pulse(t,0.,.12)
				if key=="rocket": s+=.82*body*_pulse(t,.03,.18,.04)
			"throw","slash","skill","slide":
				s=(low*1.5+body*.62+grain*.11)*_pulse(t,.015,.076,.045)
				if key=="slide": s+=(grain*.14+body*.59)*_pulse(t,.105,.103,.08)
				if key=="slash": s+=.42*grain*_pulse(t,.11,.024)
				if key=="skill": s+=body*_pulse(t,.132,.012)
			"hit":
				s = (0.8 * grain + body + 0.4 * sin(TAU * (370.0 - 1100.0 * t) * t)) * _pulse(t, 0.0, 0.017)
			"xp":
				s=(.37*body+sin(TAU*(610.*t+5200.*t*t))+.21*sin(TAU*2011.*t))*_pulse(t,.002,.029,.006)
			"kill":
				s = (1.7 * body + 0.55 * sin(TAU * (164.0 - 250.0 * t) * t)) * _pulse(t, 0.0, 0.039)
				s += (1.8 * low + 0.32 * body) * _pulse(t, 0.055, 0.045)
			"jump":
				s = (2.0 * low + body) * _pulse(t, 0.0, 0.053, 0.009)
				s += (body + 0.32 * grain) * _pulse(t, 0.025, 0.055, 0.051)
			"land":
				s = (0.40 * sin(TAU * (98.0 - 120.0 * t) * t) + 1.9 * low) * _pulse(t, 0.0, 0.044)
				s += (0.85 * body + 0.2 * grain) * _pulse(t, 0.012, 0.034)
			"step":
				s = (low * 1.7 + body * 0.65) * _pulse(t, 0.0, 0.022)
				s += (body + 0.4 * grain) * _pulse(t, 0.033, 0.025, 0.009)
			"hurt":
				s = (low + 0.38 * sin(TAU * (120.0 - 155.0 * t) * t)) * _pulse(t, 0.0, 0.086, 0.006)
				s += 0.8 * body * _pulse(t, 0.0, 0.038)
			"reload":
				# Magazine release, insertion and bolt return.
				var clicks := _pulse(t, 0.0, 0.012) + _pulse(t, 0.261, 0.023) + _pulse(t, 0.463, 0.012)
				s = (grain + body + 0.18 * sin(TAU * 917.0 * t)) * clicks
				s += low * 2.4 * _pulse(t, 0.264, 0.029)
				s += (0.5 * grain + body) * _pulse(t, 0.394, 0.034, 0.021)
		s *= smoothstep(0.0, 0.018, float(count - 1 - i) / RATE)
		samples[i] = s
		maximum = maxf(maximum, absf(s))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var gain := 32767.0 * peak / maximum
	for i in count:
		pcm.encode_s16(i * 2, int(samples[i] * gain))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.stereo = false
	clip.data = pcm
	return clip
