// The crash guard's loop, shared by gmrgb_guard.exe (Windows) and the forked child (macOS, Linux).
//
// It reads messages from a pipe whose other end only the game holds. When the pipe ends without a Quit, the game has
// crashed or was killed: the guard sends each slot's bytes to its address and leaves.
//
// On macOS and Linux this runs between fork() and _exit() in a process that had threads, so only async-signal-safe
// calls are allowed: no malloc, no stdio, no locks. Everything lives in static memory.
#pragma once
#include <cstdint>
#include <cstring>

#ifdef _WIN32
  #include <winsock2.h>
  #include <ws2tcpip.h>
  #include <windows.h>
  typedef SOCKET guard_socket;
  #define GUARD_BAD_SOCKET INVALID_SOCKET
#else
  #include <arpa/inet.h>
  #include <cerrno>
  #include <fcntl.h>
  #include <netinet/in.h>
  #include <poll.h>
  #include <sys/socket.h>
  #include <unistd.h>
  typedef int guard_socket;
  #define GUARD_BAD_SOCKET (-1)
#endif

namespace gmrgb_guard
{
    constexpr std::uint32_t kSlots = 4;
    constexpr std::uint32_t kSlotBytes = 256 * 1024;
    constexpr std::uint32_t kMagic = 0x42475247; // "GRGB"

    enum Command : std::uint32_t { Set = 1, Quit = 2, SendAndQuit = 3 };

    // Every message starts with this; Set is followed by size bytes
    struct Header
    {
        std::uint32_t magic, command, slot;
        std::uint32_t ip;      // IPv4, network byte order
        std::uint32_t port;
        std::uint32_t size;
    };

    struct Slot
    {
        std::uint32_t ip, port, size;
        unsigned char data[kSlotBytes];
    };

    static Slot g_slots[kSlots];

    inline void close_socket(guard_socket s)
    {
#ifdef _WIN32
        closesocket(s);
#else
        close(s);
#endif
    }

    inline bool wait_socket(guard_socket s, bool write, int ms)
    {
#ifdef _WIN32
        WSAPOLLFD p{}; p.fd = s; p.events = write ? POLLWRNORM : POLLRDNORM;
        return WSAPoll(&p, 1, ms) > 0;
#else
        pollfd p{}; p.fd = s; p.events = static_cast<short>(write ? POLLOUT : POLLIN);
        return poll(&p, 1, ms) > 0;
#endif
    }

    inline void send_slot(const Slot& slot)
    {
        if (slot.size == 0) return;
        guard_socket s = socket(AF_INET, SOCK_STREAM, 0);
        if (s == GUARD_BAD_SOCKET) return;
#ifdef _WIN32
        u_long on = 1; ioctlsocket(s, FIONBIO, &on);
#else
        fcntl(s, F_SETFL, O_NONBLOCK);
  #ifdef SO_NOSIGPIPE
        int no = 1; setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &no, sizeof no);
  #endif
#endif
        sockaddr_in a;
        memset(&a, 0, sizeof a);
        a.sin_family = AF_INET;
        a.sin_addr.s_addr = slot.ip;
        a.sin_port = htons(static_cast<unsigned short>(slot.port));
        if (connect(s, reinterpret_cast<sockaddr*>(&a), sizeof a) != 0 && !wait_socket(s, true, 3000)) { close_socket(s); return; }
        std::uint32_t done = 0;
        while (done < slot.size)
        {
            if (!wait_socket(s, true, 3000)) break;
            const auto n = send(s, reinterpret_cast<const char*>(slot.data) + done, static_cast<int>(slot.size - done), 0);
            if (n <= 0) break;
            done += static_cast<std::uint32_t>(n);
        }
        // Closing while the answer is still unread would reset the connection, and the server could lose what it had not
        // read yet. So: say "no more from me", then read until the server closes too (3 seconds at most)
#ifdef _WIN32
        shutdown(s, SD_SEND);
#else
        shutdown(s, SHUT_WR);
#endif
        char trash[512];
        for (int i = 0; i < 2000 && wait_socket(s, false, 1500); i++)
            if (recv(s, trash, sizeof trash, 0) <= 0) break;
        close_socket(s);
    }

    inline void send_all()
    {
        for (std::uint32_t i = 0; i < kSlots; i++) send_slot(g_slots[i]);
    }

    // read(bytes, size): fills the bytes, false when the pipe has ended
    template <class Read> void run(Read read)
    {
        static unsigned char scrap[4096];
        Header h;
        while (read(&h, sizeof h))
        {
            if (h.magic != kMagic) break;
            if (h.command == Quit) return;
            if (h.command == SendAndQuit) break;
            if (h.command != Set) break;
            if (h.slot >= kSlots || h.size > kSlotBytes) // never sent by GMRGB: skip it
            {
                std::uint32_t left = h.size;
                while (left > 0)
                {
                    const std::uint32_t n = left < sizeof scrap ? left : static_cast<std::uint32_t>(sizeof scrap);
                    if (!read(scrap, n)) break;
                    left -= n;
                }
                continue;
            }
            // If the game dies in the middle of this message the slot stays empty: half a message must not be sent
            Slot& slot = g_slots[h.slot];
            slot.size = 0;
            if (h.size > 0 && !read(slot.data, h.size)) break;
            slot.ip = h.ip;
            slot.port = h.port;
            slot.size = h.size;
        }
        send_all();
    }
}
