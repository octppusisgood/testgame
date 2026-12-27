extends RefCounted
## Compiled extension point. JSON supplies data only. Register a trusted handler
## here, then expose its key in the studio schema. No file paths are executed.
static func handlers()->Dictionary:
	return {"surplus":Callable(apply_surplus)}

static func apply_surplus(f,i:int,rule:Dictionary,value:float,context:Dictionary):
	# Example handler. Restore reserve ammo, subject to an optional per-trigger cap.
	if f.is_firearm(i):
		var cap=int(rule.get("attrs",{}).get("refund_cap",100))
		f.add_ammo(i,context.ammo,clampi(roundi(value),0,maxi(0,cap)))

