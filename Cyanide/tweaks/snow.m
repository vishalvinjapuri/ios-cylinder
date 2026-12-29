//
//  snow.m
//  Cyanide
//
//  See snow.h.
//
//  A CAEmitterLayer on the home screen's window with three sizes of flake, the
//  small ones slower and fainter so they look further away. The settings travel
//  as archived dictionaries that Core Animation reads with
//  -setValuesForKeysWithDictionary:, instead of one call per property. It is
//  told apart from SpringBoard's own layers by its name.
//

#import "snow.h"
#import "remote_objc.h"
#import "../LogTextView.h"
#import "../TaskRop/RemoteCall.h"

#import <UIKit/UIKit.h>
#import <stdio.h>

#define SNOW_NAME "cyanideSnow"
#define SNOW_CHUNK 16384

static uint64_t snow_main(uint64_t obj, const char *sel, uint64_t a0, uint64_t a1)
{
    return r_is_objc_ptr(obj) ? r_msg2_main(obj, sel, a0, a1, 0, 0) : 0;
}

// A soft round flake, white, 48 px.
static NSData *snow_flake_png(void)
{
    const CGFloat size = 48;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.scale = 1;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size, size) format:format];
    return [renderer PNGDataWithActions:^(UIGraphicsImageRendererContext *context) {
        NSArray *colors = @[(id)UIColor.whiteColor.CGColor,
                            (id)[UIColor colorWithWhite:1 alpha:0.85].CGColor,
                            (id)[UIColor colorWithWhite:1 alpha:0].CGColor];
        const CGFloat stops[] = { 0, 0.45, 1 };
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGGradientRef gradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, stops);
        CGPoint c = CGPointMake(size / 2, size / 2);
        CGContextDrawRadialGradient(context.CGContext, gradient, c, 0, c, size / 2, 0);
        CGGradientRelease(gradient);
        CGColorSpaceRelease(space);
    }];
}

static NSDictionary *snow_payload(CGSize screen, int amount)
{
    // Births per second at 100 %; lifetimes are long enough to fall off screen.
    const struct { double births, speed, scale, alpha; } sizes[] = {
        { 9, 45, 0.09, 0.55 }, { 5, 75, 0.17, 0.80 }, { 1.6, 115, 0.28, 0.95 },
    };
    NSMutableArray *cells = [NSMutableArray array];
    for (size_t i = 0; i < sizeof(sizes) / sizeof(sizes[0]); i++) {
        [cells addObject:@{
            @"name": [NSString stringWithFormat:@"flake%zu", i],
            @"birthRate": @(sizes[i].births * amount / 100.0 * screen.width / 400.0),
            @"lifetime": @((screen.height + 60) / (sizes[i].speed * 0.75)),
            @"velocity": @(sizes[i].speed), @"velocityRange": @(sizes[i].speed * 0.25),
            @"emissionLongitude": @(M_PI), @"emissionRange": @0.35,   // a line emits upwards at 0
            @"xAcceleration": @1.5,
            @"scale": @(sizes[i].scale), @"scaleRange": @(sizes[i].scale * 0.35),
            @"alphaRange": @(1 - sizes[i].alpha),
        }];
    }
    return @{
        @"image": snow_flake_png(),
        @"cells": cells,
        @"layer": @{
            @"name": @SNOW_NAME,
            @"frame": [NSValue valueWithCGRect:CGRectMake(0, 0, screen.width, screen.height)],
            @"zPosition": @100000,
            @"emitterShape": @"line",
            @"emitterPosition": [NSValue valueWithCGPoint:CGPointMake(screen.width / 2, -20)],
            @"emitterSize": [NSValue valueWithCGSize:CGSizeMake(screen.width * 1.2, 0)],
        },
    };
}

// The window the home screen's icons are in; not the key window, which can be
// an overlay while Cyanide is in front.
static uint64_t snow_window_layer(void)
{
    uint64_t controller = snow_main(r_class("SBIconController"), "sharedInstance", 0, 0);
    uint64_t manager = r_responds(controller, "iconManager") ? snow_main(controller, "iconManager", 0, 0) : 0;
    uint64_t root = r_responds(manager, "rootFolderController") ? snow_main(manager, "rootFolderController", 0, 0) : 0;
    uint64_t window = snow_main(snow_main(root, "view", 0, 0), "window", 0, 0);
    uint64_t layer = snow_main(window, "layer", 0, 0);
    return r_is_objc_ptr(layer) ? layer : 0;
}

// Number of our layers taken out, or -1.
static int snow_remove(uint64_t windowLayer)
{
    uint64_t sublayers = r_msg2_main_retained(windowLayer, "sublayers");
    if (!sublayers) return r_last_main_ok() ? 0 : -1;
    uint64_t emitters[16];
    int count = r_array_items_of_class(sublayers, r_class("CAEmitterLayer"), emitters, 16), removed = 0;
    for (int i = 0; i < count; i++) {
        char name[32];
        uint64_t s = snow_main(emitters[i], "name", 0, 0);
        if (!r_read_nsstring(s, name, sizeof(name)) || strcmp(name, SNOW_NAME) != 0) continue;
        snow_main(emitters[i], "removeFromSuperlayer", 0, 0);
        if (!r_last_main_ok()) { removed = -1; break; }
        removed++;
    }
    r_release(sublayers);
    return removed;
}

// The payload as a retained dictionary in SpringBoard.
static uint64_t snow_send(NSDictionary *payload)
{
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:payload requiringSecureCoding:NO error:nil];
    uint64_t remote = data.length ? r_msg2(r_class("NSMutableData"), "new", 0, 0, 0, 0) : 0;
    if (!r_is_objc_ptr(remote)) return 0;
    uint64_t buffer = r_dlsym_call(R_TIMEOUT, "calloc", 1, SNOW_CHUNK, 0, 0, 0, 0, 0, 0);
    bool ok = buffer != 0;
    for (NSUInteger at = 0; ok && at < data.length; at += SNOW_CHUNK) {
        NSUInteger n = MIN((NSUInteger)SNOW_CHUNK, data.length - at);
        ok = remote_write(buffer, (const uint8_t *)data.bytes + at, n);
        if (ok) { r_msg2(remote, "appendBytes:length:", buffer, n, 0, 0); ok = r_last_call_ok(); }
    }
    if (buffer) r_free(buffer);
    uint64_t root = 0;
    if (ok && r_msg2(remote, "length", 0, 0, 0, 0) == data.length) {
        root = r_msg2(r_class("NSKeyedUnarchiver"), "unarchiveObjectWithData:", remote, 0, 0, 0);
        if (r_is_objc_ptr(root)) r_msg2(root, "retain", 0, 0, 0, 0); else root = 0;
    }
    r_release(remote);
    return root;
}

static uint64_t snow_item(uint64_t dict, const char *key)
{
    uint64_t k = r_nsstr_retained(key);
    uint64_t v = r_is_objc_ptr(k) ? r_msg2(dict, "objectForKey:", k, 0, 0, 0) : 0;
    if (r_is_objc_ptr(k)) r_release(k);
    return r_is_objc_ptr(v) ? v : 0;
}

static bool snow_set(uint64_t obj, uint64_t values)
{
    snow_main(obj, "setValuesForKeysWithDictionary:", values, 0);
    return values && r_last_main_ok();
}

bool snow_apply_in_session(int amount)
{
    if (amount < 10) amount = 10;
    if (amount > 300) amount = 300;
    uint64_t window = snow_window_layer();
    CGRect bounds = CGRectZero;
    if (!window || !r_msg2_main_struct_ret(window, "bounds", &bounds, sizeof(bounds),
                                           NULL, 0, NULL, 0, NULL, 0, NULL, 0) || bounds.size.width < 100) {
        log_user("[SNOW] The home screen could not be found on this iOS build. Nothing changed.\n");
        return false;
    }
    if (snow_remove(window) < 0) return false;

    uint64_t payload = snow_send(snow_payload(bounds.size, amount));
    uint64_t image = payload ? snow_main(r_class("UIImage"), "imageWithData:", snow_item(payload, "image"), 0) : 0;
    uint64_t flake = snow_main(image, "CGImage", 0, 0);
    uint64_t emitter = r_msg2(r_class("CAEmitterLayer"), "new", 0, 0, 0, 0);
    uint64_t cells = r_msg2(r_class("NSMutableArray"), "new", 0, 0, 0, 0);
    uint64_t specs = snow_item(payload, "cells");
    uint64_t count = specs ? r_msg2(specs, "count", 0, 0, 0, 0) : 0;
    bool ok = flake && r_is_objc_ptr(emitter) && r_is_objc_ptr(cells) && count > 0 && count < 8;
    for (uint64_t i = 0; ok && i < count; i++) {
        uint64_t cell = r_msg2(r_class("CAEmitterCell"), "new", 0, 0, 0, 0);
        ok = snow_set(cell, r_msg2(specs, "objectAtIndex:", i, 0, 0, 0));
        if (ok) { snow_main(cell, "setContents:", flake, 0); ok = r_last_main_ok(); }
        if (ok) { r_msg2(cells, "addObject:", cell, 0, 0, 0); ok = r_last_call_ok(); }
        if (r_is_objc_ptr(cell)) r_release(cell);
    }
    ok = ok && snow_set(emitter, snow_item(payload, "layer"));
    if (ok) { snow_main(emitter, "setEmitterCells:", cells, 0); ok = r_last_main_ok(); }
    if (ok) { snow_main(window, "addSublayer:", emitter, 0); ok = r_last_main_ok(); }
    if (r_is_objc_ptr(cells)) r_release(cells);
    if (r_is_objc_ptr(emitter)) r_release(emitter);
    if (payload) r_release(payload);
    log_user(ok ? "[SNOW] It's snowing on the home screen.\n" : "[SNOW] SpringBoard didn't accept the snow. Nothing changed.\n");
    return ok;
}

bool snow_stop_in_session(void)
{
    uint64_t window = snow_window_layer();
    int removed = window ? snow_remove(window) : -1;
    if (removed > 0) log_user("[SNOW] The snow is gone.\n");
    return removed >= 0;
}

void snow_forget_remote_state(void)
{
    // Nothing is cached in Cyanide; the layer is found again by its name.
}
