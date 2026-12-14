// Tests the crash guard for real: starts a copy of itself that arms the guard and then dies in different ways, and checks
// the exact bytes that arrive at a server of ours. Windows needs gmrgb_guard.exe next to this program.
#include "../../source/GMRGB_gml/extensions/GMRGB/source/src/native/rgb_guard.h"
#include "../../source/GMRGB_gml/extensions/GMRGB/source/guard/guard_core.h"
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>
#include <vector>
#ifndef _WIN32
  #include <csignal>
  #include <sys/wait.h>
  #include <unistd.h>
#endif

using gmrgb_guard::close_socket;
using gmrgb_guard::wait_socket;
static int g_pass = 0, g_fail = 0;
static void check(const std::string& name, bool ok) { (ok ? g_pass : g_fail)++; printf("%s %s\n", ok ? "PASS" : "FAIL", name.c_str()); fflush(stdout); }
static void nap(int ms) { std::this_thread::sleep_for(std::chrono::milliseconds(ms)); }

static std::vector<unsigned char> payload(size_t n, unsigned seed)
{
    std::vector<unsigned char> v(n);
    for (size_t i = 0; i < n; i++) v[i] = static_cast<unsigned char>(i * 31 + seed + (i >> 8));
    return v;
}

// The game that will die
static int victim(const std::string& how, int port)
{
    std::string error;
    if (!rgb_guard::start(error)) { printf("victim: %s\n", error.c_str()); return 9; }
    auto old_bytes = payload(100, 1), a = payload(200000, 2), b = payload(37, 3);
    bool ok = rgb_guard::set(0, "127.0.0.1", port, old_bytes.data(), 100, error); // replaced below: must not arrive
    ok = ok && rgb_guard::set(0, "127.0.0.1", port, a.data(), static_cast<std::uint32_t>(a.size()), error);
    ok = ok && rgb_guard::set(1, "localhost", port, b.data(), static_cast<std::uint32_t>(b.size()), error);
    ok = ok && rgb_guard::set(2, "localhost", port, b.data(), static_cast<std::uint32_t>(b.size()), error);
    ok = ok && rgb_guard::set(2, "", 0, nullptr, 0, error);          // emptied again: nothing
    ok = ok && !rgb_guard::set(4, "localhost", port, b.data(), 1, error);      // no such slot
    ok = ok && !rgb_guard::set(3, "localhost", port, b.data(), 300000, error); // too big (data is not touched)
    if (!ok) { printf("victim: %s\n", error.c_str()); return 8; }
    if (how == "quit") { rgb_guard::stop(false); return rgb_guard::running() ? 7 : 0; }
    if (how == "send") { rgb_guard::stop(true); return 0; }
    if (how == "exit") _exit(0);
    if (how == "abort") {
#ifdef _WIN32
        SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX);
        _set_abort_behavior(0, _WRITE_ABORT_MSG | _CALL_REPORTFAULT);
#endif
        abort();
    }
    if (how == "segv") {
#ifdef _WIN32
        SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX);
#endif
        volatile int* p = nullptr; *p = 1;
    }
    printf("ready\n"); fflush(stdout);
    nap(20000); // "kill": the parent kills us
    return 6;
}

int main(int argc, char** argv)
{
#ifdef _WIN32
    WSADATA wsa; WSAStartup(MAKEWORD(2, 2), &wsa);
#endif
    if (argc == 3) return victim(argv[1], atoi(argv[2]));
    guard_socket server = socket(AF_INET, SOCK_STREAM, 0);
    sockaddr_in a{}; a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(0x7F000001);
    if (bind(server, reinterpret_cast<sockaddr*>(&a), sizeof a) != 0 || listen(server, 8) != 0) return 1;
#ifdef _WIN32
    int alen = sizeof a;
#else
    socklen_t alen = sizeof a;
#endif
    getsockname(server, reinterpret_cast<sockaddr*>(&a), &alen);
    const int port = ntohs(a.sin_port);

    for (std::string how : { "quit", "send", "exit", "abort", "segv", "kill" })
    {
#ifdef _WIN32
        std::string cmd = std::string("\"") + argv[0] + "\" " + how + " " + std::to_string(port);
        STARTUPINFOA si{}; si.cb = sizeof si; PROCESS_INFORMATION pi{};
        CreateProcessA(nullptr, cmd.data(), nullptr, nullptr, FALSE, 0, nullptr, nullptr, &si, &pi);
        if (how == "kill") { nap(1500); TerminateProcess(pi.hProcess, 1); }
        WaitForSingleObject(pi.hProcess, 15000);
        DWORD code = 0; GetExitCodeProcess(pi.hProcess, &code); CloseHandle(pi.hProcess); CloseHandle(pi.hThread);
#else
        const pid_t pid = fork();
        if (pid == 0) { close(server); execl(argv[0], argv[0], how.c_str(), std::to_string(port).c_str(), nullptr); _exit(99); }
        if (how == "kill") { nap(1500); kill(pid, SIGKILL); }
        int st = 0; waitpid(pid, &st, 0);
        int code = WIFEXITED(st) ? WEXITSTATUS(st) : -1;
#endif
        if (how == "quit" || how == "send" || how == "exit") check(how + ": the game ran to its end", code == 0);
        std::vector<std::vector<unsigned char>> got;
        const size_t want = how == "quit" ? 0 : 2;
        for (size_t i = 0; i < want + 1; i++)
        {
            if (!wait_socket(server, false, i < want ? 8000 : 800)) break;
            guard_socket c = accept(server, nullptr, nullptr);
            std::vector<unsigned char> bytes; char buf[4096];
            while (wait_socket(c, false, 5000)) { const auto n = recv(c, buf, sizeof buf, 0); if (n <= 0) break; bytes.insert(bytes.end(), buf, buf + n); }
            got.push_back(bytes);
            send(c, "answer", 6, 0);
            close_socket(c);
        }
        check(how + ": " + std::to_string(want) + " connections", got.size() == want);
        if (want == 2 && got.size() == 2)
        {
            check(how + ": slot 0, 200000 bytes, the last ones set", got[0] == payload(200000, 2));
            check(how + ": slot 1", got[1] == payload(37, 3));
        }
    }
    printf("done pass=%d fail=%d\n", g_pass, g_fail);
    return g_fail ? 1 : 0;
}
