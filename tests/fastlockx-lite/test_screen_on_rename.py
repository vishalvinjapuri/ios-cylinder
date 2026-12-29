#!/usr/bin/env python3
"""FastLockX Lite installs and pulses with both names of the screen-on method.

iOS 27.2.1 renamed -[SBUIBiometricResource noteScreenWillTurnOn] to
noteScreenWillTurnOnFromSource:. The tweak's own code runs here against stand-in
SpringBoard classes in this process, with the remote calls made locally.
"""
import pathlib, shutil, subprocess, sys, tempfile
if sys.platform != "darwin":
    print("skip: needs macOS"); sys.exit(0)
ROOT = pathlib.Path(__file__).resolve().parents[2]
HEADER = r'''
#import <Foundation/Foundation.h>
#include <stdbool.h>
#define R_TIMEOUT 5
uint64_t r_sel(const char *); uint64_t r_class(const char *); void r_free(uint64_t);
uint64_t r_msg2(uint64_t, const char *, uint64_t, uint64_t, uint64_t, uint64_t);
uint64_t r_msg2_main(uint64_t, const char *, uint64_t, uint64_t, uint64_t, uint64_t);
uint64_t r_msg2_main_raw(uint64_t, const char *, const void *, size_t, const void *, size_t, const void *, size_t, const void *, size_t);
uint64_t r_cfstr(const char *); uint64_t r_nsstr_retained(const char *);
bool r_responds(uint64_t, const char *); bool r_is_objc_ptr(uint64_t); uint64_t r_ivar_value(uint64_t, const char *);
uint64_t r_dlsym_call(int, const char *, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t);
bool remote_write(uint64_t, const void *, size_t); bool remote_write64(uint64_t, uint64_t);
'''
MAIN = r'''
#import "tweaks/remote_objc.h"
#import "tweaks/experimental/fastlockx_lite.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
uint64_t r_sel(const char *n) { return (uint64_t)sel_registerName(n); }
uint64_t r_class(const char *n) { return (uint64_t)objc_getClass(n); }
void r_free(uint64_t p) { free((void *)p); }
uint64_t r_msg2(uint64_t o, const char *n, uint64_t a, uint64_t b, uint64_t c, uint64_t d) {
    return ((uint64_t (*)(uint64_t, SEL, uint64_t, uint64_t, uint64_t, uint64_t))objc_msgSend)(o, sel_registerName(n), a, b, c, d); }
uint64_t r_msg2_main(uint64_t o, const char *n, uint64_t a, uint64_t b, uint64_t c, uint64_t d) { return r_msg2(o, n, a, b, c, d); }
uint64_t r_msg2_main_raw(uint64_t o, const char *n, const void *a, size_t as, const void *b, size_t bs, const void *c, size_t cs, const void *d, size_t ds) {
    SEL s = sel_registerName(n); NSMethodSignature *m = [(id)o methodSignatureForSelector:s];
    NSInvocation *i = [NSInvocation invocationWithMethodSignature:m]; i.target = (id)o; i.selector = s;
    const void *v[] = {a, b, c, d};
    for (NSUInteger k = 2; k < m.numberOfArguments; k++) [i setArgument:(void *)v[k - 2] atIndex:k];
    [i invoke]; uint64_t r = 0; if (m.methodReturnLength == 8) [i getReturnValue:&r]; return r; }
uint64_t r_cfstr(const char *s) { return (uint64_t)[[NSString alloc] initWithUTF8String:s]; }
uint64_t r_nsstr_retained(const char *s) { return r_cfstr(s); }
bool r_responds(uint64_t o, const char *n) { return [(id)o respondsToSelector:sel_registerName(n)]; }
bool r_is_objc_ptr(uint64_t p) { return p != 0; }
uint64_t r_ivar_value(uint64_t o, const char *n) { return 0; }
uint64_t r_dlsym_call(int t, const char *n, uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t e, uint64_t f, uint64_t g, uint64_t h) {
    return ((uint64_t (*)(uint64_t, uint64_t, uint64_t, uint64_t))dlsym(RTLD_DEFAULT, n))(a, b, c, d); }
bool remote_write(uint64_t p, const void *b, size_t n) { memcpy((void *)p, b, n); return true; }
bool remote_write64(uint64_t p, uint64_t v) { *(uint64_t *)p = v; return true; }
void log_user(const char *f, ...) {}

static int off, on, unlocks; static bool badSource, badUnlock;
#define SHARED + (instancetype)sharedInstance { static id s; if (!s) s = [self new]; return s; }
@interface SBLockScreenManager : NSObject @end
@implementation SBLockScreenManager SHARED
- (BOOL)isUILocked { return YES; }
- (BOOL)_attemptUnlockWithPasscode:(id)p mesa:(BOOL)m finishUIUnlock:(BOOL)f { unlocks++; badUnlock |= p || !m || !f; return YES; }
@end
@interface SBUIBiometricResource : NSObject @end
@implementation SBUIBiometricResource SHARED
- (void)noteScreenDidTurnOff { off++; }
#if defined(OLD_NAME)
- (void)noteScreenWillTurnOn { on++; }
#elif defined(NEW_NAME)
- (void)noteScreenWillTurnOnFromSource:(long long)s { on++; badSource |= s != 0; }
#endif
@end
static void run(double s) { [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
int main(void) { @autoreleasepool {
    FastLockXLiteConfig c = {.pulseBiometricRetry = true, .attemptUnlock = true, .retryIntervalSeconds = 0.3};
    bool ok = fastlockx_lite_enable_always_on_in_session(c);
#if !defined(OLD_NAME) && !defined(NEW_NAME)
    return ok ? 1 : 0;
#endif
    if (!ok) return 2;
    run(2.8);
    if (off < 2 || on < 2 || unlocks < 1 || badSource || badUnlock) { fprintf(stderr, "off=%d on=%d unlocks=%d\n", off, on, unlocks); return 3; }
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SBLockScreenManagerUnlockAnimationDidFinish" object:nil];
    int o = off, n = on, u = unlocks; run(1.6);
    if (o != off || n != on || u != unlocks) return 4;
    if (!fastlockx_lite_disable_always_on_in_session()) return 5;
    return 0;
} }
'''
with tempfile.TemporaryDirectory() as tmp:
    t = pathlib.Path(tmp); (t / "tweaks/experimental").mkdir(parents=True)
    for ext in "hm":
        shutil.copy(ROOT / f"Cyanide/tweaks/experimental/fastlockx_lite.{ext}", t / "tweaks/experimental")
    (t / "tweaks/remote_objc.h").write_text("#pragma once\n" + HEADER)
    (t / "LogTextView.h").write_text("void log_user(const char *f, ...);\n")
    (t / "main.m").write_text(MAIN)
    for name in ("OLD_NAME", "NEW_NAME", "NO_NAME"):
        subprocess.run(["clang", "-fno-objc-arc", "-w", f"-D{name}", "-I", tmp, str(t / "main.m"),
                        str(t / "tweaks/experimental/fastlockx_lite.m"), "-framework", "Foundation", "-o", str(t / name)], check=True)
        r = subprocess.run([str(t / name)], capture_output=True, text=True)
        assert r.returncode == 0, (name, r.returncode, r.stdout, r.stderr)
print("ok FastLockX Lite works with both screen-on names")
