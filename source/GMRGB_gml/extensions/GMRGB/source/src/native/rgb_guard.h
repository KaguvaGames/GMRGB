// The game's side of the crash guard: starts the guard process and tells it what to send (guard/guard_core.h).
#pragma once
#include <cstdint>
#include <string>

namespace rgb_guard
{
    bool start(std::string& error);
    bool set(std::uint32_t slot, const std::string& host, int port, const void* data, std::uint32_t size, std::string& error);
    void stop(bool send);
    bool running();
}
