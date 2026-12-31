#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include <xinput.h>

/* Local UPL plugin, loaded only by the two copies of RE4. */
#define PROP "RE4.LocalCoop.2"
#define PAD_MASK 16u
static HWND game;
static WNDPROC previous;
static char logPath[MAX_PATH];
static BOOL padSide;
typedef unsigned (__cdecl *Take)(unsigned);
typedef void (__cdecl *Release)(unsigned);
typedef void (WINAPI *Enable)(BOOL);

static void trace(const char *text) {
    FILE *f = fopen(logPath, "a");
    if (f) {
        fprintf(f, "%lu %s\n", GetTickCount(), text);
        fclose(f);
    }
}

static BOOL CALLBACK findGame(HWND w, LPARAM unused) {
    DWORD pid;
    GetWindowThreadProcessId(w, &pid);
    if (pid != GetCurrentProcessId()) return TRUE;
    char title[128] = {0};
    GetWindowTextA(w, title, sizeof title);
    if (strncmp(title, "Resident Evil 4", 15)) return TRUE;
    game = w;
    return FALSE;
}

/* Gate both XInput runtimes in this copy only. Some menus poll outside
   the input-hooks game filter. Reapply on focus changes and late loads. */
static void setPad(BOOL enabled) {
    const char *names[] = {"xinput1_3.dll", "xinput1_4.dll"};
    for (unsigned i = 0; i < 2; i++) {
        HMODULE m = GetModuleHandleA(names[i]);
        Enable fn = m ? (Enable)GetProcAddress(m, "XInputEnable") : NULL;
        if (fn) fn(enabled);
    }
}

static LRESULT CALLBACK handle(HWND w, UINT msg, WPARAM wp, LPARAM lp) {
    if (padSide && ((msg == WM_ACTIVATEAPP && !wp) ||
        (msg == WM_ACTIVATE && LOWORD(wp) == WA_INACTIVE) || msg == WM_KILLFOCUS))
        return 0;
    if (msg == WM_NCDESTROY) RemovePropA(w, PROP);
    LRESULT result = CallWindowProcA(previous, w, msg, wp, lp);
    if (msg == WM_SETFOCUS || (msg == WM_ACTIVATEAPP && wp) ||
        (msg == WM_ACTIVATE && LOWORD(wp) != WA_INACTIVE))
        setPad(padSide);
    return result;
}

static DWORD WINAPI setup(void *unused) {
    for (int i = 0; i < 300 && !game; i++) {
        EnumWindows(findGame, 0);
        Sleep(100);
    }
    HMODULE ih = GetModuleHandleA("input-hooks.dll");
    Take take = ih ? (Take)GetProcAddress(ih, "inputhooks_capture_acquire") : NULL;
    Release release = ih ? (Release)GetProcAddress(ih, "inputhooks_capture_release") : NULL;
    if (!game || !take || !release) {
        trace("Initialization failed: missing game window or input-hooks API");
        return 0;
    }
    previous = (WNDPROC)GetWindowLongPtrA(game, GWLP_WNDPROC);
    if (!previous || !SetWindowLongPtrA(game, GWLP_WNDPROC, (LONG_PTR)handle)) {
        trace("Window setup failed");
        return 0;
    }
    SetPropA(game, PROP, (HANDLE)1);
    trace(padSide ? "v2 pad ready" : "v2 keyboard ready");
    unsigned ticket = 0;
    int last = -1, lastMovement = 0;
    unsigned tick = 0;
    while (IsWindow(game)) {
        HWND fg = GetForegroundWindow();
        BOOL allow = padSide && fg && (fg == game || GetPropA(fg, PROP));
        if (!allow && !ticket) ticket = take(PAD_MASK);
        if (allow && ticket) {
            release(ticket);
            ticket = 0;
        }
        if (last != allow || tick++ % 10 == 0) setPad(allow);
        if (last != allow) {
            trace(allow ? "Pad enabled" : "Pad disabled in this process");
            last = allow;
        }
        XINPUT_STATE s = {0};
        int movement = XInputGetState(0, &s) == ERROR_SUCCESS &&
            (s.Gamepad.wButtons || abs(s.Gamepad.sThumbLX) > 12000 ||
             abs(s.Gamepad.sThumbLY) > 12000);
        if (movement && !lastMovement) {
            if (!allow) trace("Unexpected non-neutral XInput sample");
            else if (fg != game) trace("Background pad input received");
        }
        lastMovement = movement;
        Sleep(40);
    }
    return 0;
}

BOOL WINAPI DllMain(HINSTANCE dll, DWORD reason, LPVOID reserved) {
    if (reason != DLL_PROCESS_ATTACH) return TRUE;
    char path[MAX_PATH] = {0};
    if (GetModuleFileNameA(NULL, path, MAX_PATH) >= MAX_PATH) return TRUE;
    char *exe = strrchr(path, '\\');
    if (!exe || _stricmp(exe, "\\bio4.exe")) return TRUE;
    *exe = 0;
    char *folder = strrchr(path, '\\');
    if (!folder) return TRUE;
    padSide = !_stricmp(folder, "\\CoopP1");
    if (!padSide && _stricmp(folder, "\\CoopP2")) return TRUE;
    if (GetModuleFileNameA(dll, logPath, MAX_PATH) >= MAX_PATH) return TRUE;
    char *ext = strrchr(logPath, '.');
    if (!ext || _stricmp(ext, ".dll")) return TRUE;
    strcpy(ext, ".log");
    HANDLE thread = CreateThread(NULL, 0, setup, NULL, 0, NULL);
    if (thread) CloseHandle(thread);
    return TRUE;
}
