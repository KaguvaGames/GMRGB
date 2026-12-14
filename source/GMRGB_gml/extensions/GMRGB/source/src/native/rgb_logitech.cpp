#include "rgb_logitech.h"

#ifdef _WIN32
#include <windows.h>

namespace
{
    // The functions GMRGB uses, as Logitech's documentation describes them: C functions, int arguments, bool results
    typedef bool (*InitFn)();
    typedef bool (*InitNameFn)(const char*);
    typedef bool (*TargetFn)(int);
    typedef bool (*LightingFn)(int, int, int);
    typedef bool (*KeyFn)(int, int, int, int);
    typedef void (*ShutdownFn)();

    HMODULE g_dll = nullptr;
    InitFn g_init = nullptr;
    InitNameFn g_init_name = nullptr; // newer versions only
    TargetFn g_target = nullptr;
    LightingFn g_lighting = nullptr;
    KeyFn g_key = nullptr;
    ShutdownFn g_shutdown = nullptr;
    bool g_ready = false;

    template <class T> bool find(T& fn, const char* name, std::string& error)
    {
        fn = reinterpret_cast<T>(reinterpret_cast<void*>(GetProcAddress(g_dll, name)));
        if (!fn) error = std::string("the Logitech DLL has no ") + name;
        return fn != nullptr;
    }
}

namespace rgb_logitech
{
    bool load(const std::string& path, std::string& error)
    {
        if (g_dll) return true;
        std::wstring wide(path.size() + 1, L'\0');
        wide.resize(static_cast<size_t>(MultiByteToWideChar(CP_UTF8, 0, path.c_str(), static_cast<int>(path.size()), wide.data(), static_cast<int>(wide.size()))));
        // A full path only: searching PATH for a DLL by name would let any folder slip its own in
        if (wide.size() < 3 || (wide[1] != L':' && wide[0] != L'\\')) { error = "give the full path of Logitech's DLL"; return false; }
        g_dll = LoadLibraryExW(wide.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
        if (!g_dll) { error = "Logitech's DLL could not be loaded (error " + std::to_string(GetLastError()) + "): " + path; return false; }
        if (find(g_init, "LogiLedInit", error) && find(g_target, "LogiLedSetTargetDevice", error)
            && find(g_lighting, "LogiLedSetLighting", error) && find(g_key, "LogiLedSetLightingForKeyWithKeyName", error)
            && find(g_shutdown, "LogiLedShutdown", error))
        {
            std::string optional;
            find(g_init_name, "LogiLedInitWithName", optional);
            return true;
        }
        FreeLibrary(g_dll);
        g_dll = nullptr;
        return false;
    }

    bool init(const std::string& name, std::string& error)
    {
        if (!g_dll) { error = "Logitech's DLL is not loaded"; return false; }
        if (g_ready) return true;
        g_ready = g_init_name ? g_init_name(name.c_str()) : g_init();
        if (!g_ready) error = "Logitech G HUB is not running, or it does not let games change the lights";
        return g_ready;
    }

    bool target(int devices) { return g_ready && g_target(devices); }
    bool lighting(int red, int green, int blue) { return g_ready && g_lighting(red, green, blue); }
    bool key(int key, int red, int green, int blue) { return g_ready && g_key(key, red, green, blue); }

    void shutdown()
    {
        if (g_ready) g_shutdown();
        g_ready = false;
        if (g_dll) FreeLibrary(g_dll);
        g_dll = nullptr;
    }
}

#else

namespace rgb_logitech
{
    bool load(const std::string&, std::string& error) { error = "Logitech's SDK exists for Windows only"; return false; }
    bool init(const std::string&, std::string& error) { error = "Logitech's SDK exists for Windows only"; return false; }
    bool target(int) { return false; }
    bool lighting(int, int, int) { return false; }
    bool key(int, int, int, int) { return false; }
    void shutdown() {}
}

#endif
