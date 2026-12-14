#include "rgb_guard.h"
#include "../../guard/guard_core.h"
#include <mutex>

#ifdef _WIN32
  #include <vector>
#else
  #include <netdb.h>
  #include <csignal>
  #include <sys/wait.h>
#endif

using gmrgb_guard::Header;

namespace
{
    std::mutex g_mutex;

#ifdef _WIN32
    HANDLE g_pipe = INVALID_HANDLE_VALUE;
    HANDLE g_process = nullptr;

    bool alive() { return g_process && WaitForSingleObject(g_process, 0) == WAIT_TIMEOUT; }

    bool write_all(const void* bytes, std::uint32_t size)
    {
        auto p = static_cast<const unsigned char*>(bytes);
        while (size > 0)
        {
            DWORD n = 0;
            if (!WriteFile(g_pipe, p, size, &n, nullptr)) return false;
            p += n;
            size -= n;
        }
        return true;
    }

    void close_pipe()
    {
        if (g_pipe != INVALID_HANDLE_VALUE) CloseHandle(g_pipe);
        g_pipe = INVALID_HANDLE_VALUE;
    }
#else
    int g_pipe = -1;
    pid_t g_child = 0;

    bool alive()
    {
        if (g_child <= 0) return false;
        int status = 0;
        if (waitpid(g_child, &status, WNOHANG) == 0) return true;
        g_child = 0;
        return false;
    }

    bool write_all(const void* bytes, std::uint32_t size)
    {
        // The guard is gone (someone killed it): writing would raise SIGPIPE in the game. Hold it back for this thread
        sigset_t pipe_only, before;
        sigemptyset(&pipe_only);
        sigaddset(&pipe_only, SIGPIPE);
        sigset_t pending;
        sigpending(&pending);
        const bool was_pending = sigismember(&pending, SIGPIPE) == 1;
        pthread_sigmask(SIG_BLOCK, &pipe_only, &before);
        bool ok = true;
        auto p = static_cast<const unsigned char*>(bytes);
        while (size > 0)
        {
            const ssize_t n = write(g_pipe, p, size);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0)
            {
                ok = false;
                if (errno == EPIPE && !was_pending)
                {
                    sigpending(&pending);
                    int sig = 0;
                    if (sigismember(&pending, SIGPIPE) == 1) sigwait(&pipe_only, &sig);
                }
                break;
            }
            p += n;
            size -= static_cast<std::uint32_t>(n);
        }
        pthread_sigmask(SIG_SETMASK, &before, nullptr);
        return ok;
    }

    void close_pipe()
    {
        if (g_pipe >= 0) close(g_pipe);
        g_pipe = -1;
    }
#endif

    bool resolve(const std::string& host, std::uint32_t& ip, std::string& error)
    {
        if (host.empty() || host == "localhost") { ip = htonl(0x7F000001); return true; }
        in_addr a{};
        if (inet_pton(AF_INET, host.c_str(), &a) == 1) { ip = a.s_addr; return true; }
        addrinfo hints{}, *list = nullptr;
        hints.ai_family = AF_INET;
        hints.ai_socktype = SOCK_STREAM;
        if (getaddrinfo(host.c_str(), nullptr, &hints, &list) != 0 || !list) { error = "unknown host: " + host; return false; }
        ip = reinterpret_cast<sockaddr_in*>(list->ai_addr)->sin_addr.s_addr;
        freeaddrinfo(list);
        return true;
    }
}

namespace rgb_guard
{
#ifdef _WIN32
    bool start(std::string& error)
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        if (alive()) return true;
        close_pipe();
        if (g_process) { CloseHandle(g_process); g_process = nullptr; }
        static bool winsock = false;
        if (!winsock) { WSADATA wsa; winsock = WSAStartup(MAKEWORD(2, 2), &wsa) == 0; }

        // gmrgb_guard.exe sits next to this DLL
        HMODULE self = nullptr;
        GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
            reinterpret_cast<LPCWSTR>(&g_mutex), &self);
        std::wstring path(32768, L'\0');
        path.resize(GetModuleFileNameW(self, path.data(), static_cast<DWORD>(path.size())));
        path = path.substr(0, path.find_last_of(L"\\/") + 1) + L"gmrgb_guard.exe";
        if (GetFileAttributesW(path.c_str()) == INVALID_FILE_ATTRIBUTES) { error = "gmrgb_guard.exe is not next to GMRGB.dll"; return false; }

        SECURITY_ATTRIBUTES inherit{ sizeof inherit, nullptr, TRUE };
        HANDLE read_end = nullptr, write_end = nullptr;
        if (!CreatePipe(&read_end, &write_end, &inherit, 1 << 20)) { error = "CreatePipe failed"; return false; }
        SetHandleInformation(write_end, HANDLE_FLAG_INHERIT, 0);

        // Inherit the pipe and nothing else: a copy of one of the game's sockets or files would stay open after the game
        SIZE_T bytes = 0;
        InitializeProcThreadAttributeList(nullptr, 1, 0, &bytes);
        std::vector<unsigned char> storage(bytes);
        auto list = reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(storage.data());
        STARTUPINFOEXW si{};
        si.StartupInfo.cb = sizeof si;
        si.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
        si.StartupInfo.hStdInput = read_end;
        si.lpAttributeList = list;
        PROCESS_INFORMATION pi{};
        bool ok = InitializeProcThreadAttributeList(list, 1, 0, &bytes) != 0;
        if (ok)
        {
            std::wstring command = L"\"" + path + L"\"";
            const DWORD flags = EXTENDED_STARTUPINFO_PRESENT | CREATE_NO_WINDOW;
            ok = UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST, &read_end, sizeof read_end, nullptr, nullptr)
                // Out of the game's job, when the job allows it: some launchers kill the whole job with the game
                && (CreateProcessW(path.c_str(), command.data(), nullptr, nullptr, TRUE, flags | CREATE_BREAKAWAY_FROM_JOB, nullptr, nullptr, &si.StartupInfo, &pi)
                 || CreateProcessW(path.c_str(), command.data(), nullptr, nullptr, TRUE, flags, nullptr, nullptr, &si.StartupInfo, &pi));
            if (!ok) error = "gmrgb_guard.exe could not be started (error " + std::to_string(GetLastError()) + ")";
            DeleteProcThreadAttributeList(list);
        }
        else error = "InitializeProcThreadAttributeList failed";
        CloseHandle(read_end);
        if (!ok) { CloseHandle(write_end); return false; }
        CloseHandle(pi.hThread);
        g_process = pi.hProcess;
        g_pipe = write_end;
        return true;
    }
#else
    bool start(std::string& error)
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        if (alive()) return true;
        close_pipe();
        int ends[2];
        if (pipe(ends) != 0) { error = "pipe failed"; return false; }
        fcntl(ends[0], F_SETFD, FD_CLOEXEC);
        fcntl(ends[1], F_SETFD, FD_CLOEXEC);
        long most = sysconf(_SC_OPEN_MAX);
        if (most < 0 || most > 65536) most = 65536;

        const pid_t child = fork();
        if (child < 0) { close(ends[0]); close(ends[1]); error = "fork failed"; return false; }
        if (child == 0)
        {
            // The guard. Only async-signal-safe calls from here on
            setsid(); // a Ctrl+C or a signal for the game's group is not for us
            signal(SIGINT, SIG_IGN);
            signal(SIGTERM, SIG_IGN);
            signal(SIGHUP, SIG_IGN);
            signal(SIGPIPE, SIG_IGN);
            // A crash handler of the game must not run here
            signal(SIGSEGV, SIG_DFL);
            signal(SIGABRT, SIG_DFL);
            signal(SIGBUS, SIG_DFL);
            const int in = ends[0];
            for (int fd = 0; fd < static_cast<int>(most); fd++) if (fd != in) close(fd);
            gmrgb_guard::run([in](void* bytes, std::uint32_t size)
            {
                auto p = static_cast<unsigned char*>(bytes);
                while (size > 0)
                {
                    const ssize_t n = read(in, p, size);
                    if (n < 0 && errno == EINTR) continue;
                    if (n <= 0) return false;
                    p += n;
                    size -= static_cast<std::uint32_t>(n);
                }
                return true;
            });
            _exit(0);
        }
        close(ends[0]);
        g_pipe = ends[1];
        g_child = child;
        return true;
    }
#endif

    bool set(std::uint32_t slot, const std::string& host, int port, const void* data, std::uint32_t size, std::string& error)
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        if (slot >= gmrgb_guard::kSlots) { error = "slot must be 0-3"; return false; }
        if (size > gmrgb_guard::kSlotBytes) { error = "too many bytes for a slot (256 KB)"; return false; }
        if (!alive()) { error = "the guard is not running"; return false; }
        Header h{ gmrgb_guard::kMagic, gmrgb_guard::Set, slot, 0, static_cast<std::uint32_t>(port), size };
        if (size > 0 && !resolve(host, h.ip, error)) return false;
        if (!write_all(&h, sizeof h) || (size > 0 && !write_all(data, size))) { error = "the guard is gone"; return false; }
        return true;
    }

    void stop(bool send)
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        if (alive())
        {
            const Header h{ gmrgb_guard::kMagic, static_cast<std::uint32_t>(send ? gmrgb_guard::SendAndQuit : gmrgb_guard::Quit), 0, 0, 0, 0 };
            write_all(&h, sizeof h);
        }
        close_pipe();
#ifdef _WIN32
        if (g_process) { CloseHandle(g_process); g_process = nullptr; }
#else
        // It leaves at once after Quit; when it still has bytes to send, don't make the game wait
        for (int i = 0; i < 50 && !send && alive(); i++) usleep(2000);
#endif
    }

    bool running()
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        return alive();
    }
}
