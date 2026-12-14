// Logitech's LED SDK, loaded at run time from a DLL the game brings (Windows only).
#pragma once
#include <string>

namespace rgb_logitech
{
    bool load(const std::string& path, std::string& error);
    bool init(const std::string& name, std::string& error);
    bool target(int devices);
    bool lighting(int red, int green, int blue);
    bool key(int key, int red, int green, int blue);
    void shutdown();
}
