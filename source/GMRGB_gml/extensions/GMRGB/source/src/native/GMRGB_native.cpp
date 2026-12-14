// GMRGB's native part: the functions of spec.gmidl (declared in code_gen/native/GMRGBInternal_native.h).
#include "GMRGB_native.h"
#include "rgb_guard.h"
#include "rgb_logitech.h"

#include <string>

namespace
{
    std::string g_error; // all calls come from the game's thread
}

std::string rgb_native_version() { return "0.1.0"; }
std::string rgb_native_last_error() { return g_error; }

bool rgb_native_guard_start() { return rgb_guard::start(g_error); }

bool rgb_native_guard_set(std::int32_t slot, std::string_view host, std::int32_t port, gm::wire::GMBuffer buffer, std::int32_t size)
{
    if (slot < 0) { g_error = "slot must be 0-3"; return false; }
    if (port < 0 || port > 65535) { g_error = "port must be 0-65535"; return false; }
    if (size < 0 || static_cast<std::uint64_t>(size) > buffer.length()) { g_error = "size is bigger than the buffer"; return false; }
    return rgb_guard::set(static_cast<std::uint32_t>(slot), std::string(host), port, buffer.data(), static_cast<std::uint32_t>(size), g_error);
}

void rgb_native_guard_stop(bool send) { rgb_guard::stop(send); }
bool rgb_native_guard_running() { return rgb_guard::running(); }

bool rgb_native_logitech_load(std::string_view path) { return rgb_logitech::load(std::string(path), g_error); }
bool rgb_native_logitech_init(std::string_view name) { return rgb_logitech::init(std::string(name), g_error); }
bool rgb_native_logitech_target(std::int32_t devices) { return rgb_logitech::target(devices); }
bool rgb_native_logitech_lighting(std::int32_t red, std::int32_t green, std::int32_t blue) { return rgb_logitech::lighting(red, green, blue); }
bool rgb_native_logitech_key(std::int32_t key, std::int32_t red, std::int32_t green, std::int32_t blue) { return rgb_logitech::key(key, red, green, blue); }
void rgb_native_logitech_shutdown() { rgb_logitech::shutdown(); }
