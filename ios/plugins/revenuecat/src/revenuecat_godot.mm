// Frameworks first: their headers must not see Godot's macros.
#import <Foundation/Foundation.h>
#import <StoreKit/StoreKit.h>
#import <UIKit/UIKit.h>
#import <RevenueCat/RevenueCat.h>
#import <RevenueCat/RevenueCat-Swift.h>

#include "revenuecat_godot.h"

#include "core/config/engine.h"

static RevenueCatGodot *rcg_singleton = nullptr;
static NSMutableDictionary<NSString *, RCStoreProduct *> *rcg_products = nil;

static NSString *rcg_ns(const String &p_str) {
	return [NSString stringWithUTF8String:p_str.utf8().get_data()];
}

static String rcg_str(NSString *p_str) {
	return p_str == nil ? String() : String::utf8([p_str UTF8String]);
}

static void rcg_send_info(RCCustomerInfo *info) {
	if (info == nil || rcg_singleton == nullptr) {
		return;
	}
	PackedStringArray ents;
	for (NSString *key in info.entitlements.active) {
		ents.push_back(rcg_str(key));
	}
	PackedStringArray prods;
	for (NSString *pid in info.allPurchasedProductIdentifiers) {
		prods.push_back(rcg_str(pid));
	}
	Array one_time;
	for (RCNonSubscriptionTransaction *t in info.nonSubscriptions) {
		Dictionary d;
		d["id"] = rcg_str(t.productIdentifier);
		d["tx"] = rcg_str(t.storeTransactionIdentifier);
		d["date"] = (int64_t)t.purchaseDate.timeIntervalSince1970;
		one_time.push_back(d);
	}
	rcg_singleton->call_deferred("emit_customer_info", ents, prods, one_time);
}

@interface RevenueCatGodotDelegate : NSObject <RCPurchasesDelegate>
@end

@implementation RevenueCatGodotDelegate
- (void)purchases:(RCPurchases *)purchases receivedUpdatedCustomerInfo:(RCCustomerInfo *)customerInfo {
	rcg_send_info(customerInfo);
}
@end

static RevenueCatGodotDelegate *rcg_delegate = nil;

static void rcg_buy(RCStoreProduct *product, NSString *pid) {
	[RCPurchases.sharedPurchases purchaseProduct:product
								  withCompletion:^(RCStoreTransaction *tx, RCCustomerInfo *info, NSError *error, BOOL cancelled) {
									  String state = "purchased";
									  String message;
									  String txid = tx != nil ? rcg_str(tx.transactionIdentifier) : String();
									  if (cancelled) {
										  state = "cancelled";
									  } else if (error != nil) {
										  state = error.code == RCPaymentPendingError ? "deferred" : "failed";
										  message = rcg_str(error.localizedDescription);
									  }
									  rcg_send_info(info);
									  rcg_singleton->call_deferred("emit_purchase_finished", rcg_str(pid), state, message, txid);
								  }];
}

void RevenueCatGodot::configure(const String &p_api_key, bool p_debug_logs) {
	if (RCPurchases.isConfigured || p_api_key.is_empty()) {
		return;
	}
	RCPurchases.logLevel = p_debug_logs ? RCLogLevelDebug : RCLogLevelWarn;
	[RCPurchases configureWithAPIKey:rcg_ns(p_api_key)];
	rcg_delegate = [[RevenueCatGodotDelegate alloc] init];
	RCPurchases.sharedPurchases.delegate = rcg_delegate;
	refresh();
}

bool RevenueCatGodot::is_configured() {
	return RCPurchases.isConfigured;
}

void RevenueCatGodot::set_attributes(const Dictionary &p_attributes) {
	if (!RCPurchases.isConfigured) {
		return;
	}
	NSMutableDictionary<NSString *, NSString *> *attrs = [NSMutableDictionary dictionary];
	for (const KeyValue<Variant, Variant> &kv : p_attributes) {
		attrs[rcg_ns(String(kv.key))] = rcg_ns(String(kv.value));
	}
	[RCPurchases.sharedPurchases.attribution setAttributes:attrs];
}

void RevenueCatGodot::load_products(const PackedStringArray &p_ids) {
	if (!RCPurchases.isConfigured) {
		call_deferred("emit_products", Array(), p_ids);
		return;
	}
	NSMutableArray<NSString *> *ids = [NSMutableArray array];
	for (int i = 0; i < p_ids.size(); i++) {
		[ids addObject:rcg_ns(p_ids[i])];
	}
	[RCPurchases.sharedPurchases getProductsWithIdentifiers:ids
												 completion:^(NSArray<RCStoreProduct *> *products) {
													 Array list;
													 NSMutableSet<NSString *> *missing = [NSMutableSet setWithArray:ids];
													 for (RCStoreProduct *p in products) {
														 rcg_products[p.productIdentifier] = p;
														 [missing removeObject:p.productIdentifier];
														 Dictionary d;
														 d["id"] = rcg_str(p.productIdentifier);
														 d["title"] = rcg_str(p.localizedTitle);
														 d["price"] = rcg_str(p.localizedPriceString);
														 d["amount"] = p.price.doubleValue;
														 d["currency"] = rcg_str(p.currencyCode);
														 list.push_back(d);
													 }
													 PackedStringArray invalid;
													 for (NSString *m in missing) {
														 invalid.push_back(rcg_str(m));
													 }
													 rcg_singleton->call_deferred("emit_products", list, invalid);
												 }];
}

void RevenueCatGodot::purchase(const String &p_id) {
	NSString *pid = rcg_ns(p_id);
	if (!RCPurchases.isConfigured) {
		call_deferred("emit_purchase_finished", p_id, "failed", "Store not set up", String());
		return;
	}
	RCStoreProduct *product = rcg_products[pid];
	if (product != nil) {
		rcg_buy(product, pid);
		return;
	}
	[RCPurchases.sharedPurchases getProductsWithIdentifiers:@[ pid ]
												 completion:^(NSArray<RCStoreProduct *> *products) {
													 RCStoreProduct *p = products.firstObject;
													 if (p == nil) {
														 rcg_singleton->call_deferred("emit_purchase_finished", rcg_str(pid), "failed", "Product not available", String());
														 return;
													 }
													 rcg_products[pid] = p;
													 rcg_buy(p, pid);
												 }];
}

void RevenueCatGodot::restore() {
	if (!RCPurchases.isConfigured) {
		call_deferred("emit_restore_finished", false, "Store not set up");
		return;
	}
	[RCPurchases.sharedPurchases restorePurchasesWithCompletion:^(RCCustomerInfo *info, NSError *error) {
		rcg_send_info(info);
		rcg_singleton->call_deferred("emit_restore_finished", error == nil, rcg_str(error.localizedDescription));
	}];
}

void RevenueCatGodot::refresh() {
	if (!RCPurchases.isConfigured) {
		return;
	}
	[RCPurchases.sharedPurchases getCustomerInfoWithCompletion:^(RCCustomerInfo *info, NSError *error) {
		rcg_send_info(info);
	}];
}

void RevenueCatGodot::emit_customer_info(const PackedStringArray &p_entitlements, const PackedStringArray &p_products, const Array &p_one_time) {
	emit_signal("customer_info", p_entitlements, p_products, p_one_time);
}

void RevenueCatGodot::emit_products(const Array &p_products, const PackedStringArray &p_invalid) {
	emit_signal("products", p_products, p_invalid);
}

void RevenueCatGodot::emit_purchase_finished(const String &p_id, const String &p_state, const String &p_error, const String &p_tx) {
	emit_signal("purchase_finished", p_id, p_state, p_error, p_tx);
}

void RevenueCatGodot::emit_restore_finished(bool p_ok, const String &p_error) {
	emit_signal("restore_finished", p_ok, p_error);
}

void RevenueCatGodot::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configure", "api_key", "debug_logs"), &RevenueCatGodot::configure);
	ClassDB::bind_method(D_METHOD("is_configured"), &RevenueCatGodot::is_configured);
	ClassDB::bind_method(D_METHOD("set_attributes", "attributes"), &RevenueCatGodot::set_attributes);
	ClassDB::bind_method(D_METHOD("load_products", "ids"), &RevenueCatGodot::load_products);
	ClassDB::bind_method(D_METHOD("purchase", "id"), &RevenueCatGodot::purchase);
	ClassDB::bind_method(D_METHOD("restore"), &RevenueCatGodot::restore);
	ClassDB::bind_method(D_METHOD("refresh"), &RevenueCatGodot::refresh);
	ClassDB::bind_method(D_METHOD("emit_customer_info", "entitlements", "products", "one_time"), &RevenueCatGodot::emit_customer_info);
	ClassDB::bind_method(D_METHOD("emit_products", "products", "invalid"), &RevenueCatGodot::emit_products);
	ClassDB::bind_method(D_METHOD("emit_purchase_finished", "id", "state", "error", "tx"), &RevenueCatGodot::emit_purchase_finished);
	ClassDB::bind_method(D_METHOD("emit_restore_finished", "ok", "error"), &RevenueCatGodot::emit_restore_finished);
	ADD_SIGNAL(MethodInfo("customer_info", PropertyInfo(Variant::PACKED_STRING_ARRAY, "entitlements"), PropertyInfo(Variant::PACKED_STRING_ARRAY, "products"), PropertyInfo(Variant::ARRAY, "one_time")));
	ADD_SIGNAL(MethodInfo("products", PropertyInfo(Variant::ARRAY, "products"), PropertyInfo(Variant::PACKED_STRING_ARRAY, "invalid")));
	ADD_SIGNAL(MethodInfo("purchase_finished", PropertyInfo(Variant::STRING, "id"), PropertyInfo(Variant::STRING, "state"), PropertyInfo(Variant::STRING, "error"), PropertyInfo(Variant::STRING, "tx")));
	ADD_SIGNAL(MethodInfo("restore_finished", PropertyInfo(Variant::BOOL, "ok"), PropertyInfo(Variant::STRING, "error")));
}

void revenuecat_init() {
	rcg_products = [NSMutableDictionary dictionary];
	rcg_singleton = memnew(RevenueCatGodot);
	Engine::get_singleton()->add_singleton(Engine::Singleton("RevenueCat", rcg_singleton));
}

void revenuecat_deinit() {
	if (rcg_singleton) {
		memdelete(rcg_singleton);
		rcg_singleton = nullptr;
	}
}
