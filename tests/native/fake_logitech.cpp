// A stand-in for LogitechLedEnginesWrapper.dll with the functions GMRGB uses, as Logitech's documentation describes them.
// Nothing of Logitech's is in here. It writes every call to the file named by GMRGB_FAKE_LOGITECH_LOG.
#include <cstdio>
#include <cstdlib>
#include <cstdarg>
#define API extern "C" __declspec(dllexport)
static void log(const char* f, ...)
{
    const char* path = getenv("GMRGB_FAKE_LOGITECH_LOG");
    FILE* o = path ? fopen(path, "a") : nullptr;
    if (!o) return;
    va_list a; va_start(a, f); vfprintf(o, f, a); va_end(a); fputc('\n', o); fclose(o);
}
static bool percent(int a, int b, int c) { return a >= 0 && a <= 100 && b >= 0 && b <= 100 && c >= 0 && c <= 100; }
API bool LogiLedInitWithName(const char name[]) { log("init %s", name); return true; }
API bool LogiLedInit() { log("init"); return true; }
API bool LogiLedSetTargetDevice(int d) { log("target %d", d); return d > 0 && d < 8; }
API bool LogiLedSetLighting(int r, int g, int b) { log("lighting %d %d %d", r, g, b); return percent(r, g, b); }
API bool LogiLedSetLightingForKeyWithKeyName(int k, int r, int g, int b) { log("key %d %d %d %d", k, r, g, b); return percent(r, g, b); }
API void LogiLedShutdown() { log("shutdown"); }
