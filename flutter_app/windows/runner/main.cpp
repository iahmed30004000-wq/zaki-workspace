#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

// «ذكي تيم — تجريبي» written as escapes so no file encoding can change it
constexpr wchar_t kWindowTitle[] = L"\u0630\u0643\u064a \u062a\u064a\u0645 \u2014 \u062a\u062c\u0631\u064a\u0628\u064a";

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // ONE COPY PER PERSON: the program stays by the clock after its window is closed (and starts with Windows), so a second start must not open a second
  // program that rings twice: it brings the first one's window up and ends.
  HANDLE single = ::CreateMutexW(nullptr, TRUE, L"Local\\ZakiWorkspaceNextSingleInstance");
  if (single != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    // a copy started by Windows (`--tray`) shows nothing; one the person started brings the first window up (found by class AND title: every Flutter program has this class)
    const bool quiet = ::wcsstr(::GetCommandLineW(), L"--tray") != nullptr;
    HWND other = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", kWindowTitle);
    if (other != nullptr && !quiet) {
      ::ShowWindow(other, ::IsIconic(other) ? SW_RESTORE : SW_SHOW);
      ::SetForegroundWindow(other);
    }
    ::CloseHandle(single);
    return EXIT_SUCCESS;
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // The same app as the phone's, so the window opens the shape of a phone (logical pixels: Windows scales them to the screen) and keeps it when the
  // person widens it, the screens being the phone's own. The title is «ذكي تيم — تجريبي» written as escapes so no file encoding can change it.
  Win32Window::Point origin(40, 40);
  Win32Window::Size size(430, 900);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
