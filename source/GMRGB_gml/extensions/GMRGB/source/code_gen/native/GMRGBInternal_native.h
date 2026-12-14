// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
}


namespace gm_structs
{

}

namespace gm::wire::codec
{
}

namespace gm::wire::details
{
}

std::string rgb_native_version();
std::string rgb_native_last_error();
bool rgb_native_guard_start();
bool rgb_native_guard_set(std::int32_t slot, std::string_view host, std::int32_t port, gm::wire::GMBuffer buffer, std::int32_t size);
void rgb_native_guard_stop(bool send);
bool rgb_native_guard_running();
bool rgb_native_logitech_load(std::string_view path);
bool rgb_native_logitech_init(std::string_view name);
bool rgb_native_logitech_target(std::int32_t devices);
bool rgb_native_logitech_lighting(std::int32_t red, std::int32_t green, std::int32_t blue);
bool rgb_native_logitech_key(std::int32_t key, std::int32_t red, std::int32_t green, std::int32_t blue);
void rgb_native_logitech_shutdown();
