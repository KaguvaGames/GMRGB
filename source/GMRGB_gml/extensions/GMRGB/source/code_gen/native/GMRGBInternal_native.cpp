// ##### extgen :: Auto-generated file do not edit!! #####

#include "GMRGBInternal_native.h"
#include "GMRGBInternal_exports.h"

using namespace gm_structs;
using namespace gm::wire::codec;

static std::queue<gm::wire::GMBuffer> __buffer_queue;

// Internal function used for queueing buffers to native code
GMEXPORT double __EXT_NATIVE__GMRGB_queue_buffer(char* __arg_buffer, double __arg_buffer_length)
{
    gm::wire::GMBuffer __buff{__arg_buffer, static_cast<uint64_t>(__arg_buffer_length)};
    __buffer_queue.push(__buff);

    return 1.0;
}

GMEXPORT char* __EXT_NATIVE__rgb_native_version()
{
    static std::string __result;
    __result = rgb_native_version();
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE__rgb_native_last_error()
{
    static std::string __result;
    __result = rgb_native_last_error();
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE__rgb_native_guard_start()
{
    auto&& __result = rgb_native_guard_start();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_guard_set(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: slot, type: Int32
    std::int32_t slot = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: host, type: String
    std::string_view host = gm::wire::codec::readValue<std::string_view>(__br);

    // field: port, type: Int32
    std::int32_t port = gm::wire::codec::readValue<std::int32_t>(__br);

    // field: buffer, type: Buffer
    gm::wire::GMBuffer buffer = __buffer_queue.front();
    __buffer_queue.pop();

    // field: size, type: Int32
    std::int32_t size = gm::wire::codec::readValue<std::int32_t>(__br);

    auto&& __result = rgb_native_guard_set(slot, host, port, buffer, size);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_guard_stop(double send)
{
    rgb_native_guard_stop(static_cast<bool>(send));
    return 0;
}

GMEXPORT double __EXT_NATIVE__rgb_native_guard_running()
{
    auto&& __result = rgb_native_guard_running();
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_logitech_load(char* path)
{
    auto&& __result = rgb_native_logitech_load(path);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_logitech_init(char* name)
{
    auto&& __result = rgb_native_logitech_init(name);
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_logitech_target(double devices)
{
    auto&& __result = rgb_native_logitech_target(static_cast<std::int32_t>(devices));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_logitech_lighting(double red, double green, double blue)
{
    auto&& __result = rgb_native_logitech_lighting(static_cast<std::int32_t>(red), static_cast<std::int32_t>(green), static_cast<std::int32_t>(blue));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_logitech_key(double key, double red, double green, double blue)
{
    auto&& __result = rgb_native_logitech_key(static_cast<std::int32_t>(key), static_cast<std::int32_t>(red), static_cast<std::int32_t>(green), static_cast<std::int32_t>(blue));
    return static_cast<double>(__result);
}

GMEXPORT double __EXT_NATIVE__rgb_native_logitech_shutdown()
{
    rgb_native_logitech_shutdown();
    return 0;
}

