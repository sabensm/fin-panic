// Slip3Ads — Godot 4.7 iOS plugin: AdMob full-screen ads (rewarded + interstitial) through the
// Google Mobile Ads SDK (static), Google's consent form (User Messaging Platform) and the App
// Tracking Transparency prompt. GDScript side: addons/slip3/ads.gd (autoload Ads), which asks for
// tracking at one fixed, early point (App Review must see the prompt; Plonk was rejected under 2.1).
// From Sorry Mayor's SorryMayorAds (Plonk's PlonkAds, Golf Gone Far's LongballAds); rebuild with build.sh after a Godot upgrade.
#pragma once

#include "core/object/class_db.h"
#include "core/object/object.h"

class Slip3Ads : public Object {
	GDCLASS(Slip3Ads, Object);

protected:
	static void _bind_methods();

public:
	// Registers a placement (call before start). kind: "rewarded" | "interstitial".
	void add_placement(const String &p_placement, const String &p_unit_id, const String &p_kind);
	// Consent form if required (EEA/UK/Switzerland) -> SDK start -> load every placement. Only the
	// first call does anything. Doesn't ask for tracking: ads load without the advertising id until
	// request_tracking() has been answered.
	void start();
	// Apple's tracking (ATT) prompt hasn't been answered yet.
	bool tracking_undecided();
	// Shows Apple's tracking prompt if undecided (addons/slip3/ads.gd calls it at one fixed point); emits
	// tracking_done(allowed) once answered, or at once if it already was.
	void request_tracking();
	// That placement has an ad loaded and can show it now.
	bool is_ready(const String &p_placement);
	// Shows it; emits finished(placement, ok) once closed. ok: rewarded = watched to the end,
	// interstitial = shown. A placement reloads itself after every show.
	void show(const String &p_placement);
	// Google's consent form says the player must be able to reopen their privacy choices.
	bool privacy_options_required();
	void show_privacy_options();

	void emit_finished(const String &p_placement, bool p_ok);
	void emit_tracking_done(bool p_allowed);
};

void slip3_ads_init();
void slip3_ads_deinit();
