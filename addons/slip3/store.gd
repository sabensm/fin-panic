extends Node
## Store (autoload): in-app purchases through RevenueCat (ios/plugins/revenuecat, singleton "RevenueCat",
## anonymous app user id), the way Golf Gone Far and Sorry, Mayor do it. The game's catalogue is
## GameServices.PRODUCTS; App Store ids are GameServices.PRODUCT_PREFIX + our id.
##
## Prices always come from the App Store (localized: "$1.99", "1,99 €"); the ones in PRODUCTS are only the debug
## fake store's. Show them with price(id); price_value() / format_price() do sums ("worth $7.98") in the player's
## currency.
##
## Ownership: non-consumables are kept in progress ("_iap_owned", synced, kept through resets), filled from
## RevenueCat's customer info and never emptied by it. Consumables ("pack") are granted once per Apple transaction
## id ("_iap_tx"): from the purchase result, or, if the app died first (or Ask to Buy approved it later), from
## customer info's one-time purchases made since this save started (local "iap_since"), so a fresh install can't
## re-grant old packs. RevenueCat finishes every transaction itself.
##
## start() configures RevenueCat: call it once the first screen is playable (kept off the launch path); buy and
## restore call it too. Without the plugin, debug builds fake the store (purchases succeed after a beat,
## is_test_store() is true so the UI can say nothing is charged); release builds sell nothing.

signal purchase_finished(id: StringName, ok: bool)
signal restored(owned: Array[StringName])
signal changed  ## prices loaded or ownership moved: redraw store buttons

var _busy := false
var _rc: Object
var _prices := {}
var _entitlements := PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start() -> void:
	if _rc != null or GameServices.REVENUECAT_KEY.is_empty():
		return
	_rc = Slip3.plugin("RevenueCat")
	if _rc == null:
		return
	_rc.connect("customer_info", _on_customer_info)
	_rc.connect("products", _on_products)
	_rc.connect("purchase_finished", _on_transaction)
	_rc.connect("restore_finished", _on_restore)
	if int(Save.local("iap_since", 0)) == 0:
		Save.set_local("iap_since", Slip3.now())
		Save.flush()
	_rc.call("configure", GameServices.REVENUECAT_KEY, OS.is_debug_build())
	load_prices()


func busy() -> bool:
	return _busy


func is_test_store() -> bool:
	return _rc == null and Slip3.plugin("RevenueCat") == null and OS.is_debug_build()


func load_prices() -> void:
	if _rc == null:
		return
	var ids := PackedStringArray()
	for id: StringName in GameServices.PRODUCTS:
		ids.append(store_id(id))
	_rc.call("load_products", ids)


static func store_id(id: StringName) -> String:
	return GameServices.PRODUCT_PREFIX + String(id)


static func local_id(store_product: String) -> StringName:
	return StringName(store_product.trim_prefix(GameServices.PRODUCT_PREFIX))


static func product(id: StringName) -> Dictionary:
	return GameServices.PRODUCTS.get(id, {})


func owns(id: StringName) -> bool:
	return (Save.get_value("_iap_owned") as Array).has(String(id))


## No interstitials: an owned product marked no_ads, or the no-ads entitlement.
func no_ads() -> bool:
	if _entitlements.has(GameServices.NO_ADS_ENTITLEMENT):
		return true
	for id: StringName in GameServices.PRODUCTS:
		if product(id).get("no_ads", false) and owns(id):
			return true
	return false


func has_entitlement(name: String) -> bool:
	return _entitlements.has(name)


## The localized price ("" until the App Store has answered; the fake price in the debug fake store).
func price(id: StringName) -> String:
	if _prices.has(id):
		return str(_prices[id])
	return str(product(id).get("price", "")) if is_test_store() else ""


func can_buy(id: StringName) -> bool:
	var p := product(id)
	if p.is_empty() or price(id).is_empty():
		return false
	return str(p.get("kind", "once")) == "pack" or not owns(id)


## Buys; purchase_finished(id, ok) follows (ok false: cancelled, failed, or waiting for a parent's Ask to Buy).
func buy(id: StringName) -> void:
	start()
	if _busy or not can_buy(id):
		purchase_finished.emit.call_deferred(id, false)
		return
	_busy = true
	Analytics.track(&"purchase_started", {"product": String(id), "price": price(id)})
	if _rc != null:
		_rc.call("purchase", store_id(id))
	elif is_test_store():
		await get_tree().create_timer(0.6, true, false, true).timeout
		_on_transaction(store_id(id), "purchased", "", "test_%d_%d" % [Time.get_ticks_usec(), randi()])
	else:
		_on_transaction(store_id(id), "failed", "Store unavailable", "")


## Restore Purchases (Settings): restored(owned) follows.
func restore() -> void:
	start()
	if _rc != null:
		_rc.call("restore")
	else:
		_on_restore.call_deferred(true, "")


## The price as a number: "$4.99" -> 4.99, "4,99 €" -> 4.99.
func price_value(id: StringName) -> float:
	var m := _num_re().search(price(id))
	return m.get_string().replace(",", ".").to_float() if m != null else 0.0


## An amount written like `like_id`'s price (same currency sign, place and decimal mark).
func format_price(amount: float, like_id: StringName) -> String:
	var like := price(like_id)
	var m := _num_re().search(like)
	if m == null:
		return "%.2f" % amount
	var num := "%.2f" % amount
	if m.get_string().contains(","):
		num = num.replace(".", ",")
	return like.substr(0, m.get_start()) + num + like.substr(m.get_end())


static var _re: RegEx


static func _num_re() -> RegEx:
	if _re == null:
		_re = RegEx.create_from_string("[0-9]+(?:[.,][0-9]+)?")
	return _re


func _on_transaction(store_product: String, state: String, error: String, tx: String) -> void:
	var id := local_id(store_product)
	_busy = false
	if product(id).is_empty():
		return
	if state == "purchased":
		Analytics.track(&"purchase", {"product": String(id), "price": price(id), "test": is_test_store()})
		if str(product(id).get("kind", "once")) == "pack":
			if tx.is_empty() and _rc != null:
				_rc.call("refresh")  # no id to grant it by: customer info brings it, once
			else:
				_grant_pack(id, tx)
		else:
			_own(id)
		purchase_finished.emit(id, true)
	else:
		Analytics.track(&"purchase_failed", {"product": String(id), "state": state, "error": error})
		purchase_finished.emit(id, false)


func _grant_pack(id: StringName, tx: String) -> void:
	if not Save.add_item("_iap_tx", tx):
		return
	GameServices.grant_pack(id, int(product(id).get("amount", 0)))
	Save.flush()
	changed.emit()


func _own(id: StringName) -> void:
	if Save.add_item("_iap_owned", String(id)):
		Save.flush()
		changed.emit()


## RevenueCat's view of the player: adds what it knows, never removes what this save already has.
func _on_customer_info(ents: PackedStringArray, products: PackedStringArray, one_time: Array) -> void:
	var before := no_ads()
	_entitlements = ents
	for sp: String in products:
		var id := local_id(sp)
		if str(product(id).get("kind", "")) == "once":
			_own(id)
	var since := int(Save.local("iap_since", 0)) - 600
	for t: Variant in one_time:
		if not t is Dictionary:
			continue
		var id := local_id(str(t.get("id", "")))
		var tx := str(t.get("tx", ""))
		if str(product(id).get("kind", "")) == "pack" and not tx.is_empty() and int(t.get("date", 0)) >= since:
			_grant_pack(id, tx)
	if before != no_ads():
		changed.emit()


func _on_products(list: Array, invalid: PackedStringArray) -> void:
	for p: Variant in list:
		if p is Dictionary:
			_prices[local_id(str(p.get("id", "")))] = str(p.get("price", ""))
	if not invalid.is_empty():
		push_warning("Store: the App Store doesn't know %s" % ", ".join(invalid))
	if list.is_empty():
		get_tree().create_timer(60.0, true, false, true).timeout.connect(load_prices)  # offline: try again
	changed.emit()


func _on_restore(ok: bool, error: String) -> void:
	var owned: Array[StringName] = []
	for id: Variant in Save.get_value("_iap_owned"):
		owned.append(StringName(str(id)))
	Analytics.track(&"purchases_restored", {"ok": ok, "error": error, "owned": owned.size()})
	changed.emit()
	restored.emit(owned)
