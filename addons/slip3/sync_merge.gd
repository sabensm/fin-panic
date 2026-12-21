class_name Slip3Merge
extends RefCounted
## Merges progress across a player's devices. Pure (no nodes, no files), so tests/kit_test.gd can play two
## devices against each other.
##
## Every device keeps one record:
##   {device, epoch, own: {key: net change this device made}, vals: {key: value}, stamps: {key: ms of last change}}
## and progress is rebuilt from all records of the newest epoch, key by key, by the key's rule:
##   sum     default + every device's own net change   (wallets, counters: spends on two devices both count)
##   max/min the highest / lowest value seen          (records)
##   union   my list, then items only others have      (owned things; nothing is ever removed)
##   newest  the value with the latest stamp           (choices; ties go to the higher device id)
## A higher epoch (a deliberate reset on any device) makes every lower-epoch record count for nothing.


## mine: this device's record. others: records read from other devices (any epoch, may include junk).
## Returns {progress, record (mine, updated: adopted values, possibly reset), reset: bool}.
static func merge(defaults: Dictionary, rules: Dictionary, mine: Dictionary, others: Array) -> Dictionary:
	var epoch := int(mine.get("epoch", 0))
	for o: Variant in others:
		if o is Dictionary:
			epoch = maxi(epoch, int((o as Dictionary).get("epoch", 0)))
	var reset := epoch > int(mine.get("epoch", 0))
	var me: Dictionary = mine.duplicate(true)
	if reset:
		me = blank(str(mine.get("device", "")), epoch)
	for part in ["own", "vals", "stamps"]:
		if not me.get(part) is Dictionary:
			me[part] = {}
	var my_own: Dictionary = me["own"]
	var my_vals: Dictionary = me["vals"]
	var my_stamps: Dictionary = me["stamps"]
	var live: Array[Dictionary] = []
	for o: Variant in others:
		if o is Dictionary and int((o as Dictionary).get("epoch", 0)) == epoch \
				and str((o as Dictionary).get("device", "")) != str(me.get("device", "")):
			live.append(o as Dictionary)

	var out := {}
	for key: String in defaults:
		var d: Variant = defaults[key]
		var rule := str(rules.get(key, "newest"))
		if rule == "sum":
			var total := _num(d) + _num(my_own.get(key, 0))
			for o in live:
				total += _num(_part(o, "own").get(key, 0))
			out[key] = like(d, total)
			continue
		var v: Variant = like(d, my_vals.get(key, d))
		match rule:
			"max", "min":
				for o in live:
					if _part(o, "vals").has(key):
						var ov: Variant = like(d, _part(o, "vals")[key])
						if (rule == "max" and _num(ov) > _num(v)) or (rule == "min" and _num(ov) < _num(v)):
							v = ov
			"union":
				var list: Array = (v as Array).duplicate() if v is Array else []
				for o in live:
					var ol: Variant = _part(o, "vals").get(key, [])
					if ol is Array:
						for item: Variant in ol:
							if not list.has(item):
								list.append(item)
				v = list
			_:  # newest
				var best_t := int(my_stamps.get(key, 0))
				var best_dev := str(me.get("device", ""))
				for o in live:
					var t := int(_part(o, "stamps").get(key, 0))
					var dev := str(o.get("device", ""))
					if _part(o, "vals").has(key) and (t > best_t or (t == best_t and t > 0 and dev > best_dev)):
						best_t = t
						best_dev = dev
						v = like(d, _part(o, "vals")[key])
				if best_t > 0:
					my_stamps[key] = best_t
		out[key] = v
		my_vals[key] = v
	return {"progress": out, "record": me, "reset": reset}


## An empty record for a device.
static func blank(device: String, epoch := 0) -> Dictionary:
	return {"device": device, "epoch": epoch, "own": {}, "vals": {}, "stamps": {}}


## v shaped like the default d: JSON turns every number into a float, so an int default gets an int back.
static func like(d: Variant, v: Variant) -> Variant:
	if d is int and (v is float or v is int):
		return roundi(float(v))
	if d is float and (v is int or v is float):
		return float(v)
	if d is bool and not v is bool:
		return bool(v)
	if d is String and not v is String:
		return str(v)
	if d is Array and not v is Array:
		return (d as Array).duplicate()
	if d is Dictionary and not v is Dictionary:
		return (d as Dictionary).duplicate()
	return v


static func _num(v: Variant) -> float:
	return float(v) if (v is int or v is float) else 0.0


static func _part(rec: Dictionary, part: String) -> Dictionary:
	var p: Variant = rec.get(part, {})
	return p if p is Dictionary else {}
