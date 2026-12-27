"""Rebuild the original field foley bank. Requires Python with numpy.
No samples, external downloads, music or gameplay RNG. All loop oscillators
finish at an integer period. Spectral bands are circular convolution.
"""
from pathlib import Path
import io, wave, json
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "senses" / "bank"
OUTPUT.mkdir(exist_ok=True)
SPECIES = json.loads((ROOT / "data/invaders.json").read_text("utf8"))
RATE = 24000
TAU = np.pi * 2
rng = np.random.default_rng(77184)
count = 0

def tape(duration):
    return np.arange(round(duration*RATE)) / RATE

def noise(t, low, high, slope=3.):
    hz = np.fft.rfftfreq(t.size, 1/RATE)
    g = 1 / (1 + (hz/high)**slope)
    g *= 1 - 1 / (1 + (hz/low)**slope)
    y = np.fft.irfft(np.fft.rfft(rng.normal(size=t.size)) * g, n=t.size)
    return y / max(.0001, y.std())

def pulse(t, onset, decay, attack=.0015):
    x = (t-onset).clip(min=0)
    return (1-np.exp(-x/attack))*np.exp(-x/decay)

def bend(t, f):
    return np.sin(TAU*np.cumsum(f+0*t)/RATE)

def store(name, y, peak=.52, loop=False):
    global count
    count += 1
    if not loop:
        n = int(.018*RATE)
        y[-n:] *= np.linspace(1.,0.,n)
        y[:20] *= np.linspace(0.,1.,20)
    y = y-y.mean(axis=0)
    y = np.tanh(y/max(.00001,np.std(y))/3.8)
    y = y * (peak/max(np.abs(y).max(),.001))
    assert np.isfinite(y).all() and np.abs(y).max()>.015
    file = io.BytesIO()
    with wave.open(file, 'wb') as track:
        track.setnchannels(1 if y.ndim==1 else y.shape[1])
        track.setsampwidth(2)
        track.setframerate(RATE)
        track.writeframes((y * 32767).astype("<i2").tobytes())
    path = OUTPUT / (name+".wav")
    if not path.is_file() or path.read_bytes()!=file.getvalue():
        path.write_bytes(file.getvalue())

def bed(name,length,build,peak):
    t=tape(length)
    # Correlate the base, keeping the high frequency details in stereo.
    base=build(t)
    y=np.stack([base*.79+build(t)*.51 for _ in range(2)],axis=1)
    store(name,y,peak,True)

def wind(t):
    gust=(.84+.14*np.sin(t*TAU/7)+.09*np.cos(t*TAU*5/7))
    return (noise(t,68,205)+.27*noise(t,340,740)+.06*noise(t,1100,3300))*gust

def shower(t):
    y=.42*noise(t,1650,7400)+.19*noise(t,440,1250)+.25*noise(t,81,710)
    # Tiny individual drops and a dense sheet of rain in the distance.
    taps=np.zeros_like(t)
    for _ in range(139):
        f=rng.uniform(590,3800)
        k=rng.integers(0,len(t))
        v=t[:960]
        a=rng.uniform(.15,1.25)
        taps[(np.arange(960)+k)%len(t)]+=a*pulse(v,0,.007,.00035)*np.sin(TAU*f*v*(1+12*v))
    return y+taps

def river(t):
    ripples=noise(t,91,380)+.58*noise(t,620,1670)+.22*noise(t,1600,5200)
    return ripples*(.7+.17*np.sin(t*TAU*3/8)+.16*np.sin(t*TAU*7/8)+.09*np.sin(t*TAU*15/8))

def insects(t):
    y=.19*noise(t,360,900)
    for i in range(20):
        start=rng.uniform(0,8)
        v=(t-start)%8.
        f=rng.uniform(2540,4700)
        mod=np.maximum(0,np.sin(TAU*v*rng.uniform(19.,27.)))
        y+=pulse(v,0,rng.uniform(.095,.32),.047)*mod*np.sin(TAU*(f*v+.19*np.sin(260*v)))
    return y

def flame(t):
    y=.52*noise(t,70,480)+.21*noise(t,750,3700)
    crackle=noise(t,1400,7900)
    for _ in range(47):
        y+=crackle*pulse((t-rng.uniform(0,4))%4.,0,rng.uniform(.0022,.014),.0003)*rng.uniform(.4,3.)
    return y

bed('wind',7,wind,.095)
bed('rain',6,shower,.135)
bed('water',8,river,.105)
bed('night',8,insects,.044)
bed('burn',4,flame,.119)
for rotor in [False,True]:
    t=tape(3)
    cycles=14 if rotor else 34
    drift=.06*np.sin(TAU*t/3)+.028*np.sin(TAU*t*4/3)
    p=TAU*(t*cycles+drift)
    tone=sum(np.sin(p*i+np.sqrt(i))*np.exp(-.19*i) for i in range(2,16))
    y=tone+.36*noise(t,50,680)*(.75+.5*np.sin(p))
    if rotor:y+=2.5*noise(t,44,187)*(.6+.5*np.sin(p))
    else:y+=.28*np.sin(p)+.13*noise(t,1120,2490)
    store("rotor" if rotor else "engine",y,.169,True)

# Base register, vocal articulation, resonance and number of transients.
# Stable creature IDs, independent of display order and level.
VOICES={
 1:(790,27.,2250,3), 2:(221,31,1025,2), 3:(345,17,1840,2),
 6:(450,33,1430,4), 7:(164,22,840,3), 8:(203,13,1010,3),
 4:(137,9,700,2), 5:(576,8,2150,2), 11:(965,19,3200,5),
 10:(429,13,1600,1), 12:(109,16,720,4), 13:(418,36,2520,2),
 14:(83,4,660,2), 15:(250,9,1370,3), 17:(94,14,472,2),
 16:(230,21,910,5), 23:(97,26,814,4), 24:(59,5,390,3),
 19:(159,7,1260,4), 21:(326,48,2570,5), 22:(79,18,349,2),
 25:(195,12,923,4), 26:(202,22,1322,6), 27:(88,19,532,3),
 28:(70,11,677,3), 29:(48,3.4,270,2), 30:(126,7,834,4)
}
assert set(VOICES)=={v['id'] for v in SPECIES}

def creature(spec,attack):
    idx=spec["id"]
    family=spec["clan"]
    base,rate,body,bursts=VOICES[idx]
    life=(.28 if attack else .42)+spec['level']*.041
    t=tape(life)
    u=t/life
    x=np.sin(TAU*rate*t)
    grain=noise(t,body*.62,body*1.77)
    rumble=noise(t,57,267)
    breath=noise(t,235,1600)
    clicks=noise(t,2400,7100)
    envelope=pulse(t,0.,life*(.25 if attack else .32),.005 if attack else .031)
    rhythm=sum(pulse(t,i*life*.61/bursts,life*.25/bursts,.0012) for i in range(bursts))
    bend_factor=(.88+.72*np.exp(-u*5) if attack else .85+.37*np.sin(u*np.pi*1.54))
    h=base*(bend_factor+.058*x+.018*rumble)
    if family=='虫群':
        y=(.52*grain+.47*clicks+.67*bend(t,h*2.+140*x))*rhythm
        y+=(.9*bend(t,h)+.58*breath)*envelope*(.56+.42*x)
        if idx==16:y+=rumble*rhythm*1.15
    elif family=='异变':
        jaw=np.tanh(1.45*bend(t,h)+.83*bend(t,h*2.11)+.55*bend(t,h*4.65))
        y=(jaw+grain*.34+breath*.43)*envelope*(.83+.23*x)
        y+=rhythm*(.22*clicks+.34*rumble)
        if idx==27:y+=.39*envelope*(bend(t,h*.84)+bend(t,h*1.38))
    elif family=='机械':
        y=(.59*clicks+.58*grain+1.08*bend(t,base*(4.22+.12*x)))*rhythm
        y+=(bend(t,h*1.91)+.43*bend(t,h*3.08)+.74*rumble)*envelope
        y+=.68*noise(t,370,840)*pulse(t,life*.53,.041)
    elif family=='深渊':
        swell=.59*bend(t,h*2.2)+.75*bend(t,h)+.93*rumble+.38*grain
        y=swell*envelope*(.79+.33*x)+.28*breath*rhythm
        y+=.44*np.roll(y,len(t)//7)+.19*np.roll(y,len(t)//4)
        if idx==19:y+=.33*y[::-1]
    else:
        # Inharmonic partials of glass, gongs and metal chimes.
        ghost=sum(bend(t,h*factor)*a for factor,a in [(1,1.),(1.57,.27),(2.62,.51),(3.295,.22)])
        y=ghost*envelope+.36*grain*rhythm+.32*breath*envelope
        if idx==15:y+=.62*rhythm*np.sin(TAU*body*t)
        y+=.29*np.roll(y,len(t)//8)
    if attack:
        y+=(.59*rumble+.33*breath+.19*clicks)*pulse(t,.032,.052)
    else:y+=.18*breath*pulse(t,.09,.117,.064)
    store(("strike_" if attack else "call_")+f"{idx:02d}",y,.129 if attack else .121)

for species in SPECIES:
    creature(species,False)
    creature(species,True)

for key in ["pebble","toss","switch_lamp","resonance","servo","ally_fire","rustle","splash","rockstep","gravel","thunder"]:
    length={'pebble':.39,'toss':.25,'switch_lamp':.096,'resonance':.54,'servo':.297,'ally_fire':.24,'rustle':.37,'splash':.29,'rockstep':.21,'gravel':.21,'thunder':2.48}[key]
    t=tape(length)
    grit=noise(t,1750,7530)
    mid=noise(t,380,2320)
    base=noise(t,69,294)
    y=np.zeros_like(t)
    if key=="pebble":
        for onset,a,f in [(0,1.,1110),(.098,.69,1680),(.165,.53,1930),(.213,.34,2120),(.259,.23,2200)]:
            y+=a*(.42*mid+.18*grit+np.sin(TAU*f*t)+.48*np.sin(TAU*f*1.73*t))*pulse(t,onset,.016,.00046)
    elif key=="toss":y=(.44*mid+.64*base)*pulse(t,0,.057,.035)
    elif key=="switch_lamp":
        y=(.71*grit+.29*mid+np.sin(TAU*1845*t))*(pulse(t,0,.009,.00043)+.63*pulse(t,.03,.007))
    elif key=="resonance":
        y=(bend(t,360+1420*t)+.59*bend(t,621-500*t)+base*.44)*pulse(t,0,.131,.083)
        y+=.29*grit*pulse(t,.08,.23,.098)
    elif key in ['ally_fire','servo']:
        y=(grit*.57+mid*.52+base)*pulse(t,0,.031,.00085)
        f=103. if key=='servo' else 147.
        y+=.73*bend(t,f+490*np.exp(-t*100))*pulse(t,.003,.072)
        y+=.31*mid*pulse(t,.105,.016)
    elif key=='rustle':y=(.46*grit+mid*.64)*(pulse(t,0,.037,.031)+pulse(t,.114,.073,.007))
    elif key=='splash':y=base*pulse(t,0,.024)+(.34*grit+.76*mid)*pulse(t,.03,.071,.019)
    elif key=='rockstep':y=base*pulse(t,0,.045)+(.16*grit+.56*mid)*pulse(t,.012,.039,.006)
    elif key=='gravel':y=.49*base*pulse(t,0,.036)+(.47*grit+.54*mid)*(pulse(t,0,.024)+.61*pulse(t,.057,.049))
    else:
        y=(noise(t,36,104)+.35*base+.038*mid)*(pulse(t,0,.56,.13)+.48*pulse(t,.73,.51,.18)+.2*pulse(t,1.56,.32,.12))
    peak={'pebble':.13,'servo':.115,'ally_fire':.099,'rockstep':.064,'gravel':.059,'splash':.071,'thunder':.143}.get(key,.078)
    store(key,y,peak)
print("Built",count,"effects and beds in",OUTPUT)
