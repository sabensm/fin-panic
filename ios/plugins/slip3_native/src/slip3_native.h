// Slip3Native: the one native plugin every Slip3 game ships (Godot 4.7 iOS).
// The union of Golf Gone Far's LongballNative and Sorry Mayor's SorryMayorNative, plus the
// other-audio check, Game Center score loading and a background-safe JSON POST.
//
// Every call is safe from any thread: UIKit work hops to the main queue, results come back
// as signals through call_deferred (so they arrive on Godot's main thread).
// GDScript reaches it as Engine.get_singleton("Slip3Native"); addons/slip3 wraps every call
// so games never touch it directly and desktop/tools run without it.
#pragma once

#include "core/object/class_db.h"
#include "core/object/object.h"

class Slip3Native : public Object {
	GDCLASS(Slip3Native, Object);

protected:
	static void _bind_methods();

public:
	// --- Haptics (one-shot only; never Input.vibrate_handheld, which got stuck buzzing).
	// kind: light | medium | heavy | soft | rigid (impact, intensity 0-1),
	// selection, success | warning | error (notification).
	void haptic(const String &p_kind, float p_intensity);
	// Wakes the taptic engine so the next haptics fire without latency.
	void prepare_haptics();

	// --- Audio: true while another app (Music, a podcast) is playing. Games keep music off then.
	bool is_other_audio_playing();

	// --- Share sheet (UIActivityViewController) with a PNG card (+ link preview header), text
	// and a link. The link rides in the text so Messages shows it once. p_title heads the
	// preview (empty = the app's display name). Emits share_finished(completed, activity).
	void share(const String &p_text, const String &p_image_path, const String &p_url, const String &p_title);

	// --- Game Center.
	// Emits gc_authenticated(ok). Presents Apple's sign-in sheet only when iOS asks for it.
	void gc_authenticate();
	bool gc_is_authenticated();
	// One score to one or more leaderboards. Emits gc_submitted(ok).
	void gc_submit(int64_t p_score, const PackedStringArray &p_ids);
	// Apple's leaderboard screen (empty id = all leaderboards).
	void gc_show(const String &p_id);
	// Top p_count entries of a leaderboard. scope: "global" | "friends"; time: "all" | "week" | "today".
	// Emits gc_scores(id, entries, local): entries is an Array of {rank, score, name, me},
	// local is the player's own entry ({} if none).
	void gc_load_scores(const String &p_id, const String &p_scope, const String &p_time, int p_count);

	// --- iCloud key-value store. Strings only; emits cloud_changed(keys) when another device's
	// changes arrive (or the first download after an install lands).
	String cloud_get(const String &p_key);
	void cloud_set(const String &p_key, const String &p_value);
	bool cloud_sync();
	PackedStringArray cloud_keys();   // every key in the store (Save reads one key per device)

	// --- App Store rating prompt. iOS decides whether it shows (at most 3 times a year).
	void request_review();

	// --- Alternate app icons (names from the asset catalog; empty = the main icon).
	// Emits app_icon_set(ok).
	bool supports_app_icons();
	String get_app_icon();
	void set_app_icon(const String &p_name);

	// --- Launch cover: the Launch Screen storyboard over the window from plugin init until the
	// game's boot scene has drawn, so Godot's soft boot splash is never seen. Fades over p_fade
	// seconds; also goes by itself after 20 s.
	void hide_launch_cover(float p_fade);

	// --- JSON POST that finishes even if the app goes to the background (analytics flush on
	// app_background). p_headers: "Name: value" lines. Returns a request id; emits
	// post_finished(id, status) (status 0 = no answer).
	int post_json(const String &p_url, const String &p_body, const PackedStringArray &p_headers);

	// Internal: signals forwarded from blocks.
	void emit_bool(const String &p_signal, bool p_ok);
	void emit_share_finished(bool p_completed, const String &p_activity);
	void emit_cloud_changed(const PackedStringArray &p_keys);
	void emit_gc_scores(const String &p_id, const Array &p_entries, const Dictionary &p_local);
	void emit_post_finished(int p_id, int p_status);
};

void slip3_native_init();
void slip3_native_deinit();
