// Records every effect on the Mac and plays the keyframes back with Core
// Animation's own maths, against what the script did at each step.
//   test_effects <part> <parts> [picture folder]
#import <UIKit/UIKit.h>
struct CylSamplesTag;
#define CYL_CHECK_TRACK(s, size, track) check_track(s, size, track)
@class CylTrack;
static void check_track(const void *samples, CGSize size, CylTrack *track);
#include "../../Cyanide/tweaks/cylinder_recorder.m"

@interface CAAnimation (Playback)
- (void)applyForTime:(double)t presentationObject:(id)p modelObject:(id)m;
@end

static int gAt; static double gWorst, gWorstAlpha, gBack; static int gBackSteps; static int gFailures;

static bool mirrored(CATransform3D t)
{
    double det = t.m11 * (t.m22 * t.m44 - t.m42 * t.m24) - t.m21 * (t.m12 * t.m44 - t.m42 * t.m14) + t.m41 * (t.m12 * t.m24 - t.m22 * t.m14);
    return det / pow(t.m44, 3) < -1e-3;
}

static void check_track(const void *samples, CGSize size, CylTrack *track)
{
    const CylSamples *s = samples;
    CALayer *model = [CALayer layer], *shown = [CALayer layer];
    track.move.duration = track.fade.duration = 1;
    int back = 0;
    for (int i = 0; i <= CYL_STEPS; i++) {
        @autoreleasepool {
            // Just after the step, as a cut is exactly on it. Core Animation
            // leaves out an animation that is over.
            const double t = fmin((double)i / CYL_STEPS + 1e-5, 1 - 1e-6);
            shown.transform = CATransform3DIdentity; shown.opacity = 1;
            if (track.move) { [track.move applyForTime:t presentationObject:shown modelObject:model]; }
            if (track.fade) { [track.fade applyForTime:t presentationObject:shown modelObject:model]; }
            CATransform3D now = track.move ? shown.transform : CATransform3DIdentity;
            double alpha = track.fade ? shown.opacity : 1;
            // One step early or late is under a point of scrolling.
            double off = cyl_apart(&now, &s->moves[i], size), offAlpha = fabs(alpha - s->alphas[i]);
            if (i < CYL_STEPS) off = fmin(off, cyl_apart(&now, &s->moves[i + 1], size));
            if (i > 0) { off = fmin(off, cyl_apart(&now, &s->moves[i - 1], size)); offAlpha = fmin(offAlpha, fabs(alpha - s->alphas[i - 1])); }
            if (alpha > .02 && off > gWorst) { gWorst = off; gAt = i; }
            if (getenv("DBG") && (i < 4 || abs(i - atoi(getenv("DBG"))) < 3)) printf("  %d err %.2f alpha %.2f/%.2f  shown m11 %.4f m22 %.4f m12 %.4f m41 %.2f m42 %.2f m44 %.3f m14 %.5f | want m11 %.4f m22 %.4f m12 %.4f m41 %.2f m42 %.2f m44 %.3f m14 %.5f\n", i, cyl_apart(&now, &s->moves[i], size), alpha, s->alphas[i], now.m11, now.m22, now.m12, now.m41, now.m42, now.m44, now.m14, s->moves[i].m11, s->moves[i].m22, s->moves[i].m12, s->moves[i].m41, s->moves[i].m42, s->moves[i].m44, s->moves[i].m14);
            gWorstAlpha = fmax(gWorstAlpha, offAlpha);
            if (mirrored(now) && alpha > .02) { gBack = fmax(gBack, alpha); back++; }
        }
    }
    gBackSteps = MAX(gBackSteps, back);
}

static NSArray<NSValue *> *grid(int count, bool widget)
{
    NSMutableArray *a = [NSMutableArray array];
    if (widget) [a addObject:[NSValue valueWithCGRect:CGRectMake(24, 60, 178, 178)]];
    for (int c = 0; (int)a.count < count && c < 24; c++) {
        if (widget && c / 4 < 2 && c % 4 < 2) continue;
        [a addObject:[NSValue valueWithCGRect:CGRectMake(27 + 107.33 * (c % 4), 60 + 105.0 * (c / 4), 64, 64)]];
    }
    return a;
}

// Four moments of a swipe between two full pages, as Core Animation would draw it.
static void picture(CylRecording *r, NSArray<NSValue *> *icons, NSString *file)
{
    const double w = 440, h = 700, k = .3; static const double at[] = { .2, .4, .6, .85 };
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat]; f.scale = 1;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(4 * w * k + 9, h * k) format:f];
    [[renderer PNGDataWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextRef c = context.CGContext; [[UIColor colorWithRed:.08 green:.1 blue:.2 alpha:1] setFill]; CGContextFillRect(c, CGRectInfinite);
        for (int m = 0; m < 4; m++) for (int side = 0; side < 2; side++) for (NSUInteger i = 0; i < icons.count; i++) {
            CGContextSaveGState(c); CGContextClipToRect(c, CGRectMake(m * (w * k + 3), 0, w * k, h * k));
            CGContextTranslateCTM(c, m * (w * k + 3), 0); CGContextScaleCTM(c, k, k);
            CylTrack *track = r.icons ? r.icons[i] : r.page; const double t = (side ? 0 : .5) + at[m] / 2, page = (side ? w : 0) - at[m] * w;
            CALayer *model = [CALayer layer], *s = [CALayer layer]; track.move.duration = track.fade.duration = 1;
            [track.move applyForTime:t presentationObject:s modelObject:model]; [track.fade applyForTime:t presentationObject:s modelObject:model];
            CATransform3D q = track.move ? s.transform : CATransform3DIdentity; CGRect b = icons[i].CGRectValue;
            const double ox = r.icons ? CGRectGetMidX(b) : w / 2, oy = r.icons ? CGRectGetMidY(b) : h / 2;
            CGPoint p[4] = {{0}}; bool behind = false;
            for (int n = 0; n < 4; n++) {
                double x = (n == 1 || n == 2 ? CGRectGetMaxX(b) : CGRectGetMinX(b)) - ox, y = (n > 1 ? CGRectGetMaxY(b) : CGRectGetMinY(b)) - oy;
                double z = x * q.m14 + y * q.m24 + q.m44; if (z < .02) behind = true;
                p[n] = CGPointMake((x * q.m11 + y * q.m21 + q.m41) / z + ox + page, (x * q.m12 + y * q.m22 + q.m42) / z + oy);
            }
            if (!behind) {
                CGContextSetAlpha(c, track.fade ? s.opacity : 1);
                [[UIColor colorWithHue:fmod(i * .04 + side * .5, 1) saturation:mirrored(q) ? .15 : .75 brightness:.95 alpha:1] setFill];
                CGContextAddLines(c, p, 4); CGContextFillPath(c);
            }
            CGContextRestoreGState(c);
        }
    }] writeToFile:file atomically:YES];
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        const int part = atoi(argv[1]), parts = atoi(argv[2]);
        CylGeometry g = { { 440, 700 }, { 440, 956 }, 4, 6, 24 };
        NSArray *layouts = @[grid(24, false), grid(17, true), grid(3, false), @[]];
        NSArray<NSString *> *all = cyl_all_effects();
        if (part == 0) {
            if (all.count != 71) { printf("FAIL: %lu effects, not 71\n", (unsigned long)all.count); gFailures++; }
            NSString *problem = nil;
            if (cyl_record(@[@"nobody/Nothing"], g, layouts[0], NO, &problem) || !problem) { puts("FAIL: a missing script is not reported"); gFailures++; }
        }
        for (NSUInteger e = part; e < all.count; e += parts) {
            if (getenv("ONLY") && ![all[e] containsString:@(getenv("ONLY"))]) continue;
            @autoreleasepool {
                gWorst = gWorstAlpha = gBack = 0; gBackSteps = 0;
                NSString *problem = nil; NSUInteger keys[4] = {0}; CylRecording *first = nil; double ms = 0;
                for (NSUInteger l = 0; l < layouts.count && !problem; l++) {
                    CFTimeInterval t0 = CACurrentMediaTime();
                    CylRecording *r = cyl_record(@[all[e]], g, layouts[l], first.icons != nil, &problem);
                    if (l == 0) { first = r; ms = (CACurrentMediaTime() - t0) * 1e3; }
                    keys[l] = r.keyframes;
                    if (l < 3 && r && (r.icons != nil) != (first.icons != nil)) problem = @"moves icons on some pages only";
                }
                NSUInteger bytes = first ? [[[NSKeyedArchiver archivedDataWithRootObject:first.icons ? [first.icons valueForKeyPath:@"@unionOfObjects.move"] : @[first.page.move ?: @0] requiringSecureCoding:NO error:nil] compressedDataUsingAlgorithm:NSDataCompressionAlgorithmZlib error:nil] length] : 0;
                bool ok = !problem && gWorst < 2 && gWorstAlpha < .03 && keys[0] > 0 && !([all[e] containsString:@"Cube"] && gBack > .02);
                if (!ok) gFailures++;
                printf("%s %-46s %s %4lu/%4lu/%3lu keys %3lu KB  off %.2f pt @%d %.3f  back %.2f x%d  %.0f ms %s\n", ok ? "ok:  " : "FAIL:", all[e].UTF8String,
                       first.icons ? "icons" : "page ", keys[0], keys[1], keys[2], bytes / 1024, gWorst, gAt, gWorstAlpha, gBack, gBackSteps, ms, problem.UTF8String ?: "");
                if (argc > 3 && first) picture(first, layouts[0], [NSString stringWithFormat:@"%s/%02lu.png", argv[3], (unsigned long)e]);
            }
        }
        if (part == 0) {
            NSString *problem = nil;
            CylRecording *both = cyl_record(@[@"rweichler/Cube (inside)", @"rweichler/Spin"], g, layouts[0], NO, &problem);
            if (!both.icons || problem) { puts("FAIL: two effects together"); gFailures++; } else puts("ok:   two effects together");
        }
    }
    return gFailures != 0;
}
