// A stand-in for OpenRGB's SDK server, written from Documentation/OpenRGBSDK.md (protocol 0-5), apart from the one in GML
// (scr_rgb_fakes), so a misreading would have to happen twice. It outlives the game, so the crash tests can see what
// arrives after it. It never touches a device.
//
//   fake_openrgb <port> <seconds> <log file>
//
// It ends after that time, or 4 seconds after its lights were given back.
// The log: one line per packet, "recv id=.. dev=.. size=.. <hex of the data>", then the state of its keyboard.
#include "../../source/GMRGB_gml/extensions/GMRGB/source/guard/guard_core.h"
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
typedef std::vector<unsigned char> Bytes;
static void u16(Bytes& b, unsigned v) { b.push_back(v & 255); b.push_back(v >> 8 & 255); }
static void u32(Bytes& b, unsigned v) { for (int i = 0; i < 4; i++) b.push_back(v >> (8 * i) & 255); }
static void str(Bytes& b, const std::string& s) { u16(b, static_cast<unsigned>(s.size() + 1)); b.insert(b.end(), s.begin(), s.end()); b.push_back(0); }
static unsigned rd16(const unsigned char* p) { return p[0] | p[1] << 8; }
static unsigned rd32(const unsigned char* p) { return p[0] | p[1] << 8 | p[2] << 16 | static_cast<unsigned>(p[3]) << 24; }

static const char* KEYS[] = { "Key: Escape", "Key: 1", "Key: 2", "Key: 3", "Key: W", "Key: A", "Key: S", "Key: D", "Key: Space", "Logo" };
static const unsigned N = 10;
static std::vector<unsigned> g_colors;
static unsigned g_mode = 1; // "Breathing" is on when the game arrives

static Bytes mode_data(const char* name, int value, unsigned flags, unsigned speed, unsigned color_mode, std::vector<unsigned> colors, unsigned proto)
{
    Bytes b;
    str(b, name); u32(b, value); u32(b, flags); u32(b, 0); u32(b, 10);
    if (proto >= 3) { u32(b, 0); u32(b, 100); }
    u32(b, 1); u32(b, 2); u32(b, speed);
    if (proto >= 3) u32(b, 80);
    u32(b, 0); u32(b, color_mode); u16(b, static_cast<unsigned>(colors.size()));
    for (unsigned c : colors) u32(b, c);
    return b;
}
static Bytes direct_mode(unsigned p) { return mode_data("Direct", 0xFFFF, 1 << 5, 0, 1, {}, p); }
static Bytes breathing_mode(unsigned p) { return mode_data("Breathing", 3, 1 | 1 << 4 | 1 << 6, 7, 2, { 0x0000FF, 0xFF8000 }, p); }

static Bytes device(unsigned proto)
{
    Bytes b;
    u32(b, 0); // size, filled in below
    u32(b, 5); // keyboard
    str(b, "Outside Keyboard"); if (proto >= 1) str(b, "Fake"); str(b, "Made of C++"); str(b, "1.0"); str(b, "SN-1"); str(b, "HID: nowhere");
    u16(b, 2); u32(b, g_mode);
    for (auto& m : { direct_mode(proto), breathing_mode(proto) }) b.insert(b.end(), m.begin(), m.end());
    u16(b, 2);
    str(b, "Keyboard"); u32(b, 2); u32(b, 9); u32(b, 9); u32(b, 9);
    u16(b, 8 + 4 * 15); u32(b, 3); u32(b, 5);
    const unsigned none = 0xFFFFFFFF;
    for (unsigned v : { 0u, 1u, 2u, 3u, none, none, none, 4u, none, none, none, 5u, 6u, 7u, 8u }) u32(b, v);
    if (proto >= 4) u16(b, 0);
    if (proto >= 5) u32(b, 0);
    str(b, "Logo"); u32(b, 0); u32(b, 1); u32(b, 1); u32(b, 1); u16(b, 0);
    if (proto >= 4) u16(b, 0);
    if (proto >= 5) u32(b, 0);
    u16(b, N); for (unsigned i = 0; i < N; i++) { str(b, KEYS[i]); u32(b, 100 + i); }
    u16(b, N); for (unsigned c : g_colors) u32(b, c);
    if (proto >= 5) { u16(b, 0); u32(b, 1); }
    const unsigned n = static_cast<unsigned>(b.size());
    for (int i = 0; i < 4; i++) b[i] = n >> (8 * i) & 255;
    return b;
}

static void reply(guard_socket s, unsigned dev, unsigned id, const Bytes& data)
{
    Bytes b{ 'O', 'R', 'G', 'B' }; u32(b, dev); u32(b, id); u32(b, static_cast<unsigned>(data.size()));
    b.insert(b.end(), data.begin(), data.end());
    send(s, reinterpret_cast<const char*>(b.data()), static_cast<int>(b.size()), 0);
}

int main(int argc, char** argv)
{
    if (argc < 4) return 1;
#ifdef _WIN32
    WSADATA wsa; WSAStartup(MAKEWORD(2, 2), &wsa);
#endif
    FILE* log = fopen(argv[3], "w");
    for (unsigned i = 0; i < N; i++) g_colors.push_back(0x101010 * i);
    guard_socket server = socket(AF_INET, SOCK_STREAM, 0);
    int on = 1; setsockopt(server, SOL_SOCKET, SO_REUSEADDR, reinterpret_cast<const char*>(&on), sizeof on);
    sockaddr_in a{}; a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(0x7F000001); a.sin_port = htons(static_cast<unsigned short>(atoi(argv[1])));
    if (!log || bind(server, reinterpret_cast<sockaddr*>(&a), sizeof a) != 0 || listen(server, 8) != 0) { printf("cannot listen\n"); return 1; }
    auto end = std::chrono::steady_clock::now() + std::chrono::seconds(atoi(argv[2]));
    unsigned leds = 0;
    while (std::chrono::steady_clock::now() < end)
    {
        if (!gmrgb_guard::wait_socket(server, false, 200)) continue;
        guard_socket s = accept(server, nullptr, nullptr);
        unsigned proto = 0;
        fprintf(log, "connect\n"); fflush(log);
        auto read = [&](unsigned char* p, unsigned n)
        {
            while (n > 0)
            {
                while (!gmrgb_guard::wait_socket(s, false, 200)) if (std::chrono::steady_clock::now() > end) return false;
                const auto r = recv(s, reinterpret_cast<char*>(p), static_cast<int>(n), 0);
                if (r <= 0) return false;
                p += r; n -= static_cast<unsigned>(r);
            }
            return true;
        };
        unsigned char h[16];
        while (read(h, 16))
        {
            if (memcmp(h, "ORGB", 4) != 0) { fprintf(log, "BAD magic\n"); break; }
            const unsigned dev = rd32(h + 4), id = rd32(h + 8), size = rd32(h + 12);
            Bytes d(size + 1);
            if (size > 0 && !read(d.data(), size)) { fprintf(log, "BAD cut packet\n"); break; }
            if (id != 1050 || ++leds <= 3) { fprintf(log, "recv id=%u dev=%u size=%u ", id, dev, size); for (unsigned i = 0; i < size; i++) fprintf(log, "%02X", d[i]); fprintf(log, "\n"); }
            if (id == 40) { const unsigned v = rd32(d.data()); proto = v < 5 ? v : 5; Bytes r; u32(r, 5); reply(s, 0, 40, r); }
            else if (id == 0) { Bytes r; u32(r, 1); reply(s, 0, 0, r); }
            else if (id == 1) reply(s, dev, 1, device(size == 4 ? rd32(d.data()) : 0));
            else if (id == 1100) g_mode = 0;
            else if (id == 1050 && size == 6 + 4 * N && rd32(d.data()) == size && rd16(d.data() + 4) == N) for (unsigned i = 0; i < N; i++) g_colors[i] = rd32(d.data() + 6 + 4 * i);
            else if (id == 1101 && rd32(d.data()) == size)
            {
                const unsigned m = rd32(d.data() + 4);
                const Bytes want = m == 0 ? direct_mode(proto) : breathing_mode(proto);
                if (m < 2 && Bytes(d.begin() + 8, d.begin() + size) == want) g_mode = m; else fprintf(log, "BAD mode\n");
            }
            else if (id != 50) fprintf(log, "BAD packet id=%u size=%u\n", id, size);
            fflush(log);
        }
        bool back = g_mode == 1;
        for (unsigned i = 0; i < N; i++) back = back && g_colors[i] == 0x101010 * i;
        fprintf(log, "disconnect: %u colour packets, mode=%u, lights %s\n", leds, g_mode, back ? "GIVEN BACK" : "STILL THE GAME'S");
        fflush(log);
        if (back && leds > 0) end = (std::min)(end, std::chrono::steady_clock::now() + std::chrono::seconds(4));
        gmrgb_guard::close_socket(s);
    }
    fclose(log);
    return 0;
}
