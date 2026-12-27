extends RefCounted
## Shared registration between the offline skinning pass and live hit masks.
const WIDTH=224
const HEIGHT=208
const ORIGIN=Vector2(112,143)
const COUNT=16
const LUNGE=[-.07,.23,.18,.065]
const BASE=[84.,76.,102.,89.,86.,102.,105.,105.,105.,105.,105.]
const LIFETIME=.78
static func cell(row:int,frame:int)->Rect2:
	return Rect2(frame*WIDTH,row*HEIGHT,WIDTH,HEIGHT)
static func frame(u:Dictionary,dead:bool,delta:float)->int:
	if dead:return 12+clampi(int((LIFETIME-u.left)*9.2),0,3)
	if u.flash>0.:return 10 if u.flash-delta>.043 else 11
	if u.attack>0.:return 6+clampi(int((.28-u.attack+delta)*14.286),0,3)
	return posmod(int(u.step*1.5),6)

