// gmrgb_guard.exe: waits for the game that started it to disappear, then gives the lights back. No window, no files, no
// registry. Its standard input is the pipe from the game (see guard_core.h).
#include "guard_core.h"

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR, int)
{
    const HANDLE in = GetStdHandle(STD_INPUT_HANDLE);
    if (in == nullptr || in == INVALID_HANDLE_VALUE || GetFileType(in) != FILE_TYPE_PIPE) return 1; // started by hand
    WSADATA wsa;
    if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) return 2;
    gmrgb_guard::run([in](void* bytes, std::uint32_t size)
    {
        auto p = static_cast<unsigned char*>(bytes);
        while (size > 0)
        {
            DWORD got = 0;
            if (!ReadFile(in, p, size, &got, nullptr) || got == 0) return false;
            p += got;
            size -= got;
        }
        return true;
    });
    WSACleanup();
    return 0;
}
