// GameKit first: its headers use a generic parameter named Key, which clashes with Godot's enum class Key.
#import <GameKit/GameKit.h>

#include "slip3_native.h"

#include "core/config/engine.h"

#import <AVFoundation/AVFoundation.h>
#import <LinkPresentation/LinkPresentation.h>
#import <StoreKit/StoreKit.h>
#import <UIKit/UIKit.h>

// The share card plus rich metadata, so the share sheet header shows the card and a title.
@interface S3ShareImageItem : NSObject <UIActivityItemSource>
@property(nonatomic, strong) UIImage *image;
@property(nonatomic, copy) NSString *title;
@property(nonatomic, strong) NSURL *url;
@end

@implementation S3ShareImageItem
- (id)activityViewControllerPlaceholderItem:(UIActivityViewController *)controller {
	return self.image;
}
- (id)activityViewController:(UIActivityViewController *)controller itemForActivityType:(UIActivityType)activityType {
	return self.image;
}
- (LPLinkMetadata *)activityViewControllerLinkMetadata:(UIActivityViewController *)controller {
	LPLinkMetadata *meta = [[LPLinkMetadata alloc] init];
	meta.title = self.title;
	if (self.url != nil) {
		meta.originalURL = self.url;
		meta.URL = self.url;
	}
	NSItemProvider *provider = [[NSItemProvider alloc] initWithObject:self.image];
	meta.imageProvider = provider;
	meta.iconProvider = provider;
	return meta;
}
@end

// Dismisses the Game Center screen when the player closes it.
@interface S3GCDelegate : NSObject <GKGameCenterControllerDelegate>
@end

@implementation S3GCDelegate
- (void)gameCenterViewControllerDidFinish:(GKGameCenterViewController *)gameCenterViewController {
	[gameCenterViewController dismissViewControllerAnimated:YES completion:nil];
}
@end

static Slip3Native *slip3_native_singleton = nullptr;
static S3GCDelegate *s3_gc_delegate = nil;
static UIImpactFeedbackGenerator *s3_impact[5];
static UINotificationFeedbackGenerator *s3_notify = nil;
static UISelectionFeedbackGenerator *s3_select = nil;
static id s3_cloud_observer = nil;
static UIView *s3_cover = nil;
static bool s3_cover_done = false;
static int s3_post_next = 1;

static NSString *s3_ns(const String &p_str) {
	return [NSString stringWithUTF8String:p_str.utf8().get_data()];
}

static String s3_str(NSString *p_str) {
	return p_str == nil ? String() : String::utf8([p_str UTF8String]);
}

static void s3_on_main(dispatch_block_t block) {
	if (NSThread.isMainThread) {
		block();
	} else {
		dispatch_async(dispatch_get_main_queue(), block);
	}
}

static UIWindow *s3_window() {
	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
		if (![scene isKindOfClass:UIWindowScene.class]) {
			continue;
		}
		for (UIWindow *w in ((UIWindowScene *)scene).windows) {
			if (w.isKeyWindow) {
				return w;
			}
		}
		if (((UIWindowScene *)scene).windows.count > 0) {
			return ((UIWindowScene *)scene).windows.firstObject;
		}
	}
	return nil;
}

static UIViewController *s3_top_view_controller() {
	UIViewController *vc = s3_window().rootViewController;
	while (vc.presentedViewController != nil) {
		vc = vc.presentedViewController;
	}
	return vc;
}

// ---------------------------------------------------------------- haptics

static void s3_make_generators() {
	if (s3_notify != nil) {
		return;
	}
	UIImpactFeedbackStyle styles[5] = { UIImpactFeedbackStyleLight, UIImpactFeedbackStyleMedium, UIImpactFeedbackStyleHeavy, UIImpactFeedbackStyleSoft, UIImpactFeedbackStyleRigid };
	for (int i = 0; i < 5; i++) {
		s3_impact[i] = [[UIImpactFeedbackGenerator alloc] initWithStyle:styles[i]];
	}
	s3_notify = [[UINotificationFeedbackGenerator alloc] init];
	s3_select = [[UISelectionFeedbackGenerator alloc] init];
}

void Slip3Native::prepare_haptics() {
	s3_on_main(^{
		s3_make_generators();
		for (int i = 0; i < 5; i++) {
			[s3_impact[i] prepare];
		}
		[s3_notify prepare];
		[s3_select prepare];
	});
}

void Slip3Native::haptic(const String &p_kind, float p_intensity) {
	String kind = p_kind;
	CGFloat intensity = MAX(0.0, MIN(1.0, p_intensity));
	s3_on_main(^{
		s3_make_generators();
		if (kind == "selection") {
			[s3_select selectionChanged];
			[s3_select prepare];
		} else if (kind == "success" || kind == "warning" || kind == "error") {
			UINotificationFeedbackType type = kind == "success" ? UINotificationFeedbackTypeSuccess : (kind == "warning" ? UINotificationFeedbackTypeWarning : UINotificationFeedbackTypeError);
			[s3_notify notificationOccurred:type];
			[s3_notify prepare];
		} else {
			int i = kind == "medium" ? 1 : kind == "heavy" ? 2 : kind == "soft" ? 3 : kind == "rigid" ? 4 : 0;
			[s3_impact[i] impactOccurredWithIntensity:intensity];
			[s3_impact[i] prepare];
		}
	});
}

// ---------------------------------------------------------------- audio

bool Slip3Native::is_other_audio_playing() {
	// The hint is the one Apple means for games: true when another app's audio should silence ours.
	AVAudioSession *session = AVAudioSession.sharedInstance;
	return session.secondaryAudioShouldBeSilencedHint || session.isOtherAudioPlaying;
}

// ---------------------------------------------------------------- share sheet

void Slip3Native::emit_share_finished(bool p_completed, const String &p_activity) {
	emit_signal("share_finished", p_completed, p_activity);
}

void Slip3Native::share(const String &p_text, const String &p_image_path, const String &p_url, const String &p_title) {
	// The link rides in the text (most apps keep a text item but drop a bare URL item when an image
	// is shared too) and on the sheet's header; no separate URL item, so Messages shows it once.
	NSURL *link = p_url.is_empty() ? nil : [NSURL URLWithString:s3_ns(p_url)];
	NSString *title = s3_ns(p_title);
	if (title.length == 0) {
		NSDictionary *info = NSBundle.mainBundle.infoDictionary;
		title = info[@"CFBundleDisplayName"] ?: (info[@"CFBundleName"] ?: @"");
	}
	NSMutableArray *items = [NSMutableArray array];
	if (!p_image_path.is_empty()) {
		UIImage *image = [UIImage imageWithContentsOfFile:s3_ns(p_image_path)];
		if (image != nil) {
			S3ShareImageItem *item = [[S3ShareImageItem alloc] init];
			item.image = image;
			item.title = title;
			item.url = link;
			[items addObject:item];
		}
	}
	NSString *text = s3_ns(p_text);
	if (link != nil) {
		text = text.length > 0 ? [NSString stringWithFormat:@"%@\n%@", text, link.absoluteString] : link.absoluteString;
	}
	if (text.length > 0) {
		[items addObject:text];
	}
	Slip3Native *self_ptr = this;
	if (items.count == 0) {
		call_deferred("emit_share_finished", false, "");
		return;
	}
	s3_on_main(^{
		UIViewController *host = s3_top_view_controller();
		if (host == nil) {
			self_ptr->call_deferred("emit_share_finished", false, "");
			return;
		}
		UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
		sheet.completionWithItemsHandler = ^(UIActivityType activity, BOOL completed, NSArray *returned, NSError *error) {
			String type = activity != nil ? s3_str(activity) : String();
			self_ptr->call_deferred("emit_share_finished", (bool)completed, type);
		};
		// iPad shows the sheet as a popover, anchored in the middle with no arrow.
		UIPopoverPresentationController *pop = sheet.popoverPresentationController;
		if (pop != nil) {
			pop.sourceView = host.view;
			CGRect b = host.view.bounds;
			pop.sourceRect = CGRectMake(CGRectGetMidX(b), CGRectGetMidY(b), 1, 1);
			pop.permittedArrowDirections = 0;
		}
		[host presentViewController:sheet animated:YES completion:nil];
	});
}

// ---------------------------------------------------------------- Game Center

void Slip3Native::emit_bool(const String &p_signal, bool p_ok) {
	emit_signal(StringName(p_signal), p_ok);
}

void Slip3Native::gc_authenticate() {
	Slip3Native *self_ptr = this;
	s3_on_main(^{
		GKLocalPlayer.localPlayer.authenticateHandler = ^(UIViewController *vc, NSError *error) {
			if (vc != nil) {
				UIViewController *host = s3_top_view_controller();
				if (host != nil) {
					[host presentViewController:vc animated:YES completion:nil];
				}
				return;
			}
			self_ptr->call_deferred("emit_bool", "gc_authenticated", (bool)GKLocalPlayer.localPlayer.isAuthenticated);
		};
	});
}

bool Slip3Native::gc_is_authenticated() {
	return GKLocalPlayer.localPlayer.isAuthenticated;
}

void Slip3Native::gc_submit(int64_t p_score, const PackedStringArray &p_ids) {
	NSMutableArray<NSString *> *ids = [NSMutableArray array];
	for (int i = 0; i < p_ids.size(); i++) {
		[ids addObject:s3_ns(p_ids[i])];
	}
	Slip3Native *self_ptr = this;
	if (!GKLocalPlayer.localPlayer.isAuthenticated || ids.count == 0) {
		call_deferred("emit_bool", "gc_submitted", false);
		return;
	}
	[GKLeaderboard submitScore:(NSInteger)p_score
						   context:0
							player:GKLocalPlayer.localPlayer
					leaderboardIDs:ids
				 completionHandler:^(NSError *error) {
					 self_ptr->call_deferred("emit_bool", "gc_submitted", error == nil);
				 }];
}

void Slip3Native::gc_show(const String &p_id) {
	NSString *board = s3_ns(p_id);
	s3_on_main(^{
		UIViewController *host = s3_top_view_controller();
		if (host == nil) {
			return;
		}
		GKGameCenterViewController *gc = board.length > 0
				? [[GKGameCenterViewController alloc] initWithLeaderboardID:board playerScope:GKLeaderboardPlayerScopeGlobal timeScope:GKLeaderboardTimeScopeAllTime]
				: [[GKGameCenterViewController alloc] initWithState:GKGameCenterViewControllerStateLeaderboards];
		if (s3_gc_delegate == nil) {
			s3_gc_delegate = [[S3GCDelegate alloc] init];
		}
		gc.gameCenterDelegate = s3_gc_delegate;
		[host presentViewController:gc animated:YES completion:nil];
	});
}

static Dictionary s3_entry(GKLeaderboardEntry *e) {
	Dictionary d;
	if (e == nil) {
		return d;
	}
	d["rank"] = (int64_t)e.rank;
	d["score"] = (int64_t)e.score;
	d["name"] = s3_str(e.player.displayName);
	d["me"] = [e.player.gamePlayerID isEqualToString:GKLocalPlayer.localPlayer.gamePlayerID];
	return d;
}

void Slip3Native::emit_gc_scores(const String &p_id, const Array &p_entries, const Dictionary &p_local) {
	emit_signal("gc_scores", p_id, p_entries, p_local);
}

void Slip3Native::gc_load_scores(const String &p_id, const String &p_scope, const String &p_time, int p_count) {
	String id = p_id;
	Slip3Native *self_ptr = this;
	if (!GKLocalPlayer.localPlayer.isAuthenticated || p_id.is_empty()) {
		call_deferred("emit_gc_scores", id, Array(), Dictionary());
		return;
	}
	GKLeaderboardPlayerScope scope = p_scope == "friends" ? GKLeaderboardPlayerScopeFriendsOnly : GKLeaderboardPlayerScopeGlobal;
	GKLeaderboardTimeScope time = p_time == "today" ? GKLeaderboardTimeScopeToday : (p_time == "week" ? GKLeaderboardTimeScopeWeek : GKLeaderboardTimeScopeAllTime);
	NSRange range = NSMakeRange(1, (NSUInteger)MAX(1, MIN(100, p_count)));
	[GKLeaderboard loadLeaderboardsWithIDs:@[ s3_ns(p_id) ]
						 completionHandler:^(NSArray<GKLeaderboard *> *boards, NSError *error) {
							 if (error != nil || boards.count == 0) {
								 self_ptr->call_deferred("emit_gc_scores", id, Array(), Dictionary());
								 return;
							 }
							 [boards.firstObject loadEntriesForPlayerScope:scope
																 timeScope:time
																	 range:range
														 completionHandler:^(GKLeaderboardEntry *local, NSArray<GKLeaderboardEntry *> *entries, NSInteger total, NSError *err) {
															 Array list;
															 for (GKLeaderboardEntry *e in entries) {
																 list.push_back(s3_entry(e));
															 }
															 self_ptr->call_deferred("emit_gc_scores", id, list, s3_entry(local));
														 }];
						 }];
}

// ---------------------------------------------------------------- iCloud key-value store

void Slip3Native::emit_cloud_changed(const PackedStringArray &p_keys) {
	emit_signal("cloud_changed", p_keys);
}

String Slip3Native::cloud_get(const String &p_key) {
	return s3_str([NSUbiquitousKeyValueStore.defaultStore stringForKey:s3_ns(p_key)]);
}

void Slip3Native::cloud_set(const String &p_key, const String &p_value) {
	NSUbiquitousKeyValueStore *store = NSUbiquitousKeyValueStore.defaultStore;
	[store setString:s3_ns(p_value) forKey:s3_ns(p_key)];
	[store synchronize];
}

bool Slip3Native::cloud_sync() {
	return [NSUbiquitousKeyValueStore.defaultStore synchronize];
}

PackedStringArray Slip3Native::cloud_keys() {
	PackedStringArray keys;
	for (NSString *k in NSUbiquitousKeyValueStore.defaultStore.dictionaryRepresentation.allKeys) {
		keys.push_back(s3_str(k));
	}
	return keys;
}

// ---------------------------------------------------------------- review, icons

void Slip3Native::request_review() {
	s3_on_main(^{
		UIWindowScene *scene = s3_window().windowScene;
		if (scene != nil) {
			[SKStoreReviewController requestReviewInScene:scene];
		}
	});
}

bool Slip3Native::supports_app_icons() {
	return UIApplication.sharedApplication.supportsAlternateIcons;
}

String Slip3Native::get_app_icon() {
	return s3_str(UIApplication.sharedApplication.alternateIconName);
}

void Slip3Native::set_app_icon(const String &p_name) {
	Slip3Native *self_ptr = this;
	NSString *name = p_name.is_empty() ? nil : s3_ns(p_name);
	s3_on_main(^{
		if (!UIApplication.sharedApplication.supportsAlternateIcons) {
			self_ptr->call_deferred("emit_bool", "app_icon_set", false);
			return;
		}
		[UIApplication.sharedApplication setAlternateIconName:name
											completionHandler:^(NSError *error) {
												self_ptr->call_deferred("emit_bool", "app_icon_set", error == nil);
											}];
	});
}

// ---------------------------------------------------------------- launch cover

static void s3_hide_cover(CGFloat fade) {
	s3_cover_done = true;
	UIView *cover = s3_cover;
	s3_cover = nil;
	if (cover == nil) {
		return;
	}
	[UIView animateWithDuration:fade
			animations:^{
				cover.alpha = 0.0;
			}
			completion:^(BOOL finished) {
				[cover removeFromSuperview];
			}];
}

// Runs on the main queue; waits for the window (plugin init can come before it exists).
static void s3_show_cover(int tries) {
	if (s3_cover_done || s3_cover != nil) {
		return;
	}
	UIWindow *window = s3_window();
	NSBundle *bundle = NSBundle.mainBundle;
	if (window == nil) {
		if (tries > 0) {
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.01 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
				s3_show_cover(tries - 1);
			});
		}
		return;
	}
	if ([bundle pathForResource:@"Launch Screen" ofType:@"storyboardc"] == nil) {
		return;
	}
	UIViewController *vc = [[UIStoryboard storyboardWithName:@"Launch Screen" bundle:bundle] instantiateInitialViewController];
	if (vc == nil) {
		return;
	}
	s3_cover = vc.view;
	s3_cover.frame = window.bounds;
	s3_cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	s3_cover.userInteractionEnabled = NO;
	[window addSubview:s3_cover];
	// Safety: never keep the game hidden if the script never asks.
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		s3_hide_cover(0.2);
	});
}

void Slip3Native::hide_launch_cover(float p_fade) {
	CGFloat fade = MAX(0.0, p_fade);
	s3_on_main(^{
		s3_hide_cover(fade);
	});
}

// ---------------------------------------------------------------- JSON POST

void Slip3Native::emit_post_finished(int p_id, int p_status) {
	emit_signal("post_finished", p_id, p_status);
}

int Slip3Native::post_json(const String &p_url, const String &p_body, const PackedStringArray &p_headers) {
	int id = s3_post_next++;
	NSURL *url = [NSURL URLWithString:s3_ns(p_url)];
	Slip3Native *self_ptr = this;
	if (url == nil) {
		call_deferred("emit_post_finished", id, 0);
		return id;
	}
	NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
	req.HTTPMethod = @"POST";
	[req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
	for (int i = 0; i < p_headers.size(); i++) {
		String line = p_headers[i];
		int colon = line.find(":");
		if (colon > 0) {
			[req setValue:s3_ns(line.substr(colon + 1).strip_edges()) forHTTPHeaderField:s3_ns(line.substr(0, colon).strip_edges())];
		}
	}
	req.HTTPBody = [s3_ns(p_body) dataUsingEncoding:NSUTF8StringEncoding];
	// Asks iOS for a little time so a flush started as the app goes to the background still lands.
	__block UIBackgroundTaskIdentifier task = UIBackgroundTaskInvalid;
	dispatch_block_t end_task = ^{
		if (task != UIBackgroundTaskInvalid) {
			[UIApplication.sharedApplication endBackgroundTask:task];
			task = UIBackgroundTaskInvalid;
		}
	};
	s3_on_main(^{
		task = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"slip3_post" expirationHandler:^{
			s3_on_main(end_task);
		}];
		[[NSURLSession.sharedSession dataTaskWithRequest:req
									   completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
										   int status = 0;
										   if (error == nil && [response isKindOfClass:NSHTTPURLResponse.class]) {
											   status = (int)((NSHTTPURLResponse *)response).statusCode;
										   }
										   self_ptr->call_deferred("emit_post_finished", id, status);
										   s3_on_main(end_task);
									   }] resume];
	});
	return id;
}

// ---------------------------------------------------------------- binding

void Slip3Native::_bind_methods() {
	ClassDB::bind_method(D_METHOD("haptic", "kind", "intensity"), &Slip3Native::haptic, DEFVAL(1.0));
	ClassDB::bind_method(D_METHOD("prepare_haptics"), &Slip3Native::prepare_haptics);
	ClassDB::bind_method(D_METHOD("is_other_audio_playing"), &Slip3Native::is_other_audio_playing);
	ClassDB::bind_method(D_METHOD("share", "text", "image_path", "url", "title"), &Slip3Native::share, DEFVAL(""));
	ClassDB::bind_method(D_METHOD("gc_authenticate"), &Slip3Native::gc_authenticate);
	ClassDB::bind_method(D_METHOD("gc_is_authenticated"), &Slip3Native::gc_is_authenticated);
	ClassDB::bind_method(D_METHOD("gc_submit", "score", "ids"), &Slip3Native::gc_submit);
	ClassDB::bind_method(D_METHOD("gc_show", "id"), &Slip3Native::gc_show, DEFVAL(""));
	ClassDB::bind_method(D_METHOD("gc_load_scores", "id", "scope", "time", "count"), &Slip3Native::gc_load_scores, DEFVAL("global"), DEFVAL("all"), DEFVAL(10));
	ClassDB::bind_method(D_METHOD("cloud_get", "key"), &Slip3Native::cloud_get);
	ClassDB::bind_method(D_METHOD("cloud_set", "key", "value"), &Slip3Native::cloud_set);
	ClassDB::bind_method(D_METHOD("cloud_sync"), &Slip3Native::cloud_sync);
	ClassDB::bind_method(D_METHOD("cloud_keys"), &Slip3Native::cloud_keys);
	ClassDB::bind_method(D_METHOD("request_review"), &Slip3Native::request_review);
	ClassDB::bind_method(D_METHOD("supports_app_icons"), &Slip3Native::supports_app_icons);
	ClassDB::bind_method(D_METHOD("get_app_icon"), &Slip3Native::get_app_icon);
	ClassDB::bind_method(D_METHOD("set_app_icon", "name"), &Slip3Native::set_app_icon);
	ClassDB::bind_method(D_METHOD("hide_launch_cover", "fade"), &Slip3Native::hide_launch_cover, DEFVAL(0.15));
	ClassDB::bind_method(D_METHOD("post_json", "url", "body", "headers"), &Slip3Native::post_json, DEFVAL(PackedStringArray()));

	ClassDB::bind_method(D_METHOD("emit_bool", "signal", "ok"), &Slip3Native::emit_bool);
	ClassDB::bind_method(D_METHOD("emit_share_finished", "completed", "activity"), &Slip3Native::emit_share_finished);
	ClassDB::bind_method(D_METHOD("emit_cloud_changed", "keys"), &Slip3Native::emit_cloud_changed);
	ClassDB::bind_method(D_METHOD("emit_gc_scores", "id", "entries", "local"), &Slip3Native::emit_gc_scores);
	ClassDB::bind_method(D_METHOD("emit_post_finished", "id", "status"), &Slip3Native::emit_post_finished);

	ADD_SIGNAL(MethodInfo("share_finished", PropertyInfo(Variant::BOOL, "completed"), PropertyInfo(Variant::STRING, "activity")));
	ADD_SIGNAL(MethodInfo("gc_authenticated", PropertyInfo(Variant::BOOL, "ok")));
	ADD_SIGNAL(MethodInfo("gc_submitted", PropertyInfo(Variant::BOOL, "ok")));
	ADD_SIGNAL(MethodInfo("gc_scores", PropertyInfo(Variant::STRING, "id"), PropertyInfo(Variant::ARRAY, "entries"), PropertyInfo(Variant::DICTIONARY, "local")));
	ADD_SIGNAL(MethodInfo("cloud_changed", PropertyInfo(Variant::PACKED_STRING_ARRAY, "keys")));
	ADD_SIGNAL(MethodInfo("app_icon_set", PropertyInfo(Variant::BOOL, "ok")));
	ADD_SIGNAL(MethodInfo("post_finished", PropertyInfo(Variant::INT, "id"), PropertyInfo(Variant::INT, "status")));
}

void slip3_native_init() {
	ClassDB::register_class<Slip3Native>();
	slip3_native_singleton = memnew(Slip3Native);
	Engine::get_singleton()->add_singleton(Engine::Singleton("Slip3Native", slip3_native_singleton));
	// Another device changed the iCloud key-value store: forward the changed keys.
	Slip3Native *self_ptr = slip3_native_singleton;
	s3_cloud_observer = [NSNotificationCenter.defaultCenter addObserverForName:NSUbiquitousKeyValueStoreDidChangeExternallyNotification
																		object:NSUbiquitousKeyValueStore.defaultStore
																		 queue:NSOperationQueue.mainQueue
																	usingBlock:^(NSNotification *note) {
																		PackedStringArray keys;
																		for (NSString *k in note.userInfo[NSUbiquitousKeyValueStoreChangedKeysKey]) {
																			keys.push_back(s3_str(k));
																		}
																		self_ptr->call_deferred("emit_cloud_changed", keys);
																	}];
	[NSUbiquitousKeyValueStore.defaultStore synchronize];
	dispatch_async(dispatch_get_main_queue(), ^{
		s3_show_cover(500);
	});
}

void slip3_native_deinit() {
	if (s3_cloud_observer != nil) {
		[NSNotificationCenter.defaultCenter removeObserver:s3_cloud_observer];
		s3_cloud_observer = nil;
	}
	if (slip3_native_singleton) {
		memdelete(slip3_native_singleton);
		slip3_native_singleton = nullptr;
	}
}
