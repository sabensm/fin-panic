// RevenueCat — Godot 4.7 iOS plugin: in-app purchases through RevenueCat's Purchases SDK
// (RevenueCat.xcframework, dynamic, embedded at app build). Not tied to one game: copy the
// ios/plugins/revenuecat folder into any Godot iOS project. Singleton "RevenueCat".
// GDScript side: addons/slip3/store.gd (autoload Store).
// Sorry, Mayor's copy (the newest) adds transaction ids for consumables: customer_info
// carries the one-time purchases, purchase_finished the transaction id (2026-12-11).
#pragma once

#include "core/object/class_db.h"
#include "core/object/object.h"

class RevenueCatGodot : public Object {
	GDCLASS(RevenueCatGodot, Object);

protected:
	static void _bind_methods();

public:
	// Once per launch, before anything else. p_api_key: the app's public SDK key (appl_…).
	// Anonymous app user id. Emits customer_info(entitlements, products, one_time) as soon as the SDK
	// knows it, and again whenever it changes (a purchase, a restore, a renewal or a grant from the
	// dashboard). one_time: every non-subscription purchase of this app user (consumables included),
	// as {id, tx (Apple's transaction id), date (unix seconds)}: a game grants consumables by tx, once.
	void configure(const String &p_api_key, bool p_debug_logs);
	bool is_configured();
	// Customer attributes (e.g. "$posthogUserId"), sent with the next sync.
	void set_attributes(const Dictionary &p_attributes);
	// Emits products(list: Array of {id, title, price (localized text), amount (float), currency},
	// invalid: ids the store doesn't know).
	void load_products(const PackedStringArray &p_ids);
	// Emits purchase_finished(id, state, error, tx), state: purchased | cancelled | failed | deferred
	// (Ask to Buy / pending: it arrives later as a customer_info change); tx: Apple's transaction id
	// when purchased (RevenueCat has already finished the transaction by then).
	void purchase(const String &p_id);
	// Emits restore_finished(ok, error) (and customer_info).
	void restore();
	// Asks again for the customer info (emits customer_info).
	void refresh();

	void emit_customer_info(const PackedStringArray &p_entitlements, const PackedStringArray &p_products, const Array &p_one_time);
	void emit_products(const Array &p_products, const PackedStringArray &p_invalid);
	void emit_purchase_finished(const String &p_id, const String &p_state, const String &p_error, const String &p_tx);
	void emit_restore_finished(bool p_ok, const String &p_error);
};

void revenuecat_init();
void revenuecat_deinit();
