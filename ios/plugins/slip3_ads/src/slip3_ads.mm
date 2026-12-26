// Frameworks first: their headers must not see Godot's macros.
#import <AppTrackingTransparency/AppTrackingTransparency.h>
#import <GoogleMobileAds/GoogleMobileAds.h>
#import <UIKit/UIKit.h>
#import <UserMessagingPlatform/UserMessagingPlatform.h>

#include "slip3_ads.h"

#include "core/config/engine.h"

static Slip3Ads *s3a_singleton = nullptr;

static NSString *s3a_ns(const String &p_str) {
	return [NSString stringWithUTF8String:p_str.utf8().get_data()];
}

static String s3a_str(NSString *p_str) {
	return p_str == nil ? String() : String::utf8([p_str UTF8String]);
}

static UIViewController *s3a_top_vc() {
	UIWindow *window = nil;
	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
		if (![scene isKindOfClass:UIWindowScene.class]) {
			continue;
		}
		for (UIWindow *w in ((UIWindowScene *)scene).windows) {
			if (w.isKeyWindow) {
				window = w;
				break;
			}
		}
		if (window == nil) {
			window = ((UIWindowScene *)scene).windows.firstObject;
		}
	}
	UIViewController *vc = window.rootViewController;
	while (vc.presentedViewController != nil) {
		vc = vc.presentedViewController;
	}
	return vc;
}

static BOOL s3a_sdk_started = NO;

// One placement: its ad unit, the loaded ad (rewarded or interstitial) and its full-screen callbacks.
@interface S3AdSlot : NSObject <GADFullScreenContentDelegate>
@property(nonatomic, copy) NSString *placement;
@property(nonatomic, copy) NSString *unitID;
@property(nonatomic) BOOL rewarded;
@property(nonatomic, strong) id<GADFullScreenPresentingAd> ad;
@property(nonatomic) BOOL earned;
@property(nonatomic) BOOL loading;
@property(nonatomic) double retry;
@property(nonatomic, strong) NSDate *loadedAt;
- (void)dropIfStale;
- (void)load;
- (void)showFrom:(UIViewController *)vc;
@end

@implementation S3AdSlot

// A loaded ad is good for an hour (developers.google.com/admob/ios/rewarded and /interstitial, read 2026-12-26):
// let it go a little before that and fetch a fresh one.
- (void)dropIfStale {
	if (self.ad != nil && -self.loadedAt.timeIntervalSinceNow > 55.0 * 60.0) {
		self.ad = nil;
		[self load];
	}
}

- (void)loaded:(id<GADFullScreenPresentingAd>)ad error:(NSError *)error {
	self.loading = NO;
	if (error != nil || ad == nil) {
		NSLog(@"Slip3Ads: %@ load failed: %@", self.placement, error.localizedDescription);
		// back off: 15 s, 30 s, 60 s ... capped at 5 min
		self.retry = MIN(MAX(self.retry * 2.0, 15.0), 300.0);
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(self.retry * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			[self load];
		});
		return;
	}
	self.retry = 0.0;
	self.ad = ad;
	self.loadedAt = [NSDate date];
	self.ad.fullScreenContentDelegate = self;
}

- (void)load {
	if (!s3a_sdk_started || self.loading || self.ad != nil || self.unitID.length == 0 || !UMPConsentInformation.sharedInstance.canRequestAds) {
		return;
	}
	self.loading = YES;
	if (self.rewarded) {
		[GADRewardedAd loadWithAdUnitID:self.unitID request:[GADRequest request] completionHandler:^(GADRewardedAd *ad, NSError *error) {
			[self loaded:ad error:error];
		}];
	} else {
		[GADInterstitialAd loadWithAdUnitID:self.unitID request:[GADRequest request] completionHandler:^(GADInterstitialAd *ad, NSError *error) {
			[self loaded:ad error:error];
		}];
	}
}

- (void)showFrom:(UIViewController *)vc {
	self.earned = NO;
	if (self.rewarded) {
		GADRewardedAd *ad = (GADRewardedAd *)self.ad;
		if ([ad canPresentFromRootViewController:vc error:nil]) {
			[ad presentFromRootViewController:vc userDidEarnRewardHandler:^{
				self.earned = YES;
			}];
			return;
		}
	} else {
		GADInterstitialAd *ad = (GADInterstitialAd *)self.ad;
		if ([ad canPresentFromRootViewController:vc error:nil]) {
			self.earned = YES;   // an interstitial counts once it is on screen
			[ad presentFromRootViewController:vc];
			return;
		}
	}
	[self finish:NO];
}

- (void)finish:(BOOL)ok {
	self.ad = nil;
	s3a_singleton->call_deferred("emit_finished", s3a_str(self.placement), (bool)ok);
	[self load];
}

- (void)adDidDismissFullScreenContent:(id<GADFullScreenPresentingAd>)ad {
	[self finish:self.earned];
}

- (void)ad:(id<GADFullScreenPresentingAd>)ad didFailToPresentFullScreenContentWithError:(NSError *)error {
	NSLog(@"Slip3Ads: %@ present failed: %@", self.placement, error.localizedDescription);
	[self finish:NO];
}

@end

static NSMutableDictionary<NSString *, S3AdSlot *> *s3a_slots = nil;
static BOOL s3a_started = NO;

static void s3a_start_sdk() {
	if (!UMPConsentInformation.sharedInstance.canRequestAds) {
		return;
	}
	[GADMobileAds.sharedInstance startWithCompletionHandler:^(GADInitializationStatus *status) {
		s3a_sdk_started = YES;
		for (S3AdSlot *slot in s3a_slots.allValues) {
			[slot load];
		}
	}];
}

// After the consent form: start the SDK. The tracking prompt waits for the first ad (request_tracking),
// so ads loaded before it go out without the advertising identifier.
static void s3a_after_consent() {
	s3a_start_sdk();
}

void Slip3Ads::add_placement(const String &p_placement, const String &p_unit_id, const String &p_kind) {
	NSString *placement = s3a_ns(p_placement);
	NSString *unit = s3a_ns(p_unit_id);
	BOOL rewarded = p_kind != "interstitial";
	dispatch_async(dispatch_get_main_queue(), ^{
		S3AdSlot *slot = [[S3AdSlot alloc] init];
		slot.placement = placement;
		slot.unitID = unit;
		slot.rewarded = rewarded;
		s3a_slots[placement] = slot;
		[slot load];   // no-op until the SDK has started
	});
}

void Slip3Ads::start() {
	dispatch_async(dispatch_get_main_queue(), ^{
		if (s3a_started) {
			return;
		}
		s3a_started = YES;
		UMPRequestParameters *params = [[UMPRequestParameters alloc] init];
		[UMPConsentInformation.sharedInstance
				requestConsentInfoUpdateWithParameters:params
									 completionHandler:^(NSError *error) {
										 if (error != nil) {
											 NSLog(@"Slip3Ads: consent info failed: %@", error.localizedDescription);
											 s3a_after_consent();   // consent from an earlier launch may still allow ads
											 return;
										 }
										 [UMPConsentForm loadAndPresentIfRequiredFromViewController:s3a_top_vc()
																				  completionHandler:^(NSError *form_error) {
																					  s3a_after_consent();
																				  }];
									 }];
	});
}

bool Slip3Ads::tracking_undecided() {
	return ATTrackingManager.trackingAuthorizationStatus == ATTrackingManagerAuthorizationStatusNotDetermined;
}

void Slip3Ads::request_tracking() {
	dispatch_async(dispatch_get_main_queue(), ^{
		if (ATTrackingManager.trackingAuthorizationStatus != ATTrackingManagerAuthorizationStatusNotDetermined) {
			s3a_singleton->call_deferred("emit_tracking_done", ATTrackingManager.trackingAuthorizationStatus == ATTrackingManagerAuthorizationStatusAuthorized);
			return;
		}
		[ATTrackingManager requestTrackingAuthorizationWithCompletionHandler:^(ATTrackingManagerAuthorizationStatus s) {
			s3a_singleton->call_deferred("emit_tracking_done", s == ATTrackingManagerAuthorizationStatusAuthorized);
		}];
	});
}

void Slip3Ads::emit_tracking_done(bool p_allowed) {
	emit_signal("tracking_done", p_allowed);
}

bool Slip3Ads::is_ready(const String &p_placement) {
	S3AdSlot *slot = s3a_slots[s3a_ns(p_placement)];
	[slot dropIfStale];
	return slot != nil && slot.ad != nil;
}

void Slip3Ads::show(const String &p_placement) {
	NSString *placement = s3a_ns(p_placement);
	dispatch_async(dispatch_get_main_queue(), ^{
		S3AdSlot *slot = s3a_slots[placement];
		if (slot == nil || slot.ad == nil) {
			s3a_singleton->call_deferred("emit_finished", s3a_str(placement), false);
			[slot load];
			return;
		}
		[slot showFrom:s3a_top_vc()];
	});
}

bool Slip3Ads::privacy_options_required() {
	return UMPConsentInformation.sharedInstance.privacyOptionsRequirementStatus == UMPPrivacyOptionsRequirementStatusRequired;
}

void Slip3Ads::show_privacy_options() {
	dispatch_async(dispatch_get_main_queue(), ^{
		[UMPConsentForm presentPrivacyOptionsFormFromViewController:s3a_top_vc()
												  completionHandler:^(NSError *error) {
													  if (!s3a_sdk_started) {
														  s3a_start_sdk();
													  }
												  }];
	});
}

void Slip3Ads::emit_finished(const String &p_placement, bool p_ok) {
	emit_signal("finished", p_placement, p_ok);
}

void Slip3Ads::_bind_methods() {
	ClassDB::bind_method(D_METHOD("add_placement", "placement", "unit_id", "kind"), &Slip3Ads::add_placement);
	ClassDB::bind_method(D_METHOD("start"), &Slip3Ads::start);
	ClassDB::bind_method(D_METHOD("is_ready", "placement"), &Slip3Ads::is_ready);
	ClassDB::bind_method(D_METHOD("show", "placement"), &Slip3Ads::show);
	ClassDB::bind_method(D_METHOD("privacy_options_required"), &Slip3Ads::privacy_options_required);
	ClassDB::bind_method(D_METHOD("show_privacy_options"), &Slip3Ads::show_privacy_options);
	ClassDB::bind_method(D_METHOD("emit_finished", "placement", "ok"), &Slip3Ads::emit_finished);
	ClassDB::bind_method(D_METHOD("tracking_undecided"), &Slip3Ads::tracking_undecided);
	ClassDB::bind_method(D_METHOD("request_tracking"), &Slip3Ads::request_tracking);
	ClassDB::bind_method(D_METHOD("emit_tracking_done", "allowed"), &Slip3Ads::emit_tracking_done);
	ADD_SIGNAL(MethodInfo("tracking_done", PropertyInfo(Variant::BOOL, "allowed")));
	ADD_SIGNAL(MethodInfo("finished", PropertyInfo(Variant::STRING, "placement"), PropertyInfo(Variant::BOOL, "ok")));
}

void slip3_ads_init() {
	s3a_slots = [NSMutableDictionary dictionary];
	ClassDB::register_class<Slip3Ads>();
	s3a_singleton = memnew(Slip3Ads);
	Engine::get_singleton()->add_singleton(Engine::Singleton("Slip3Ads", s3a_singleton));
}

void slip3_ads_deinit() {
	if (s3a_singleton) {
		memdelete(s3a_singleton);
		s3a_singleton = nullptr;
	}
	s3a_slots = nil;
}
