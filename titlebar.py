"""Keep-title-bar mode: hold a window's client size but leave it movable.

Borderless mode strips the frame and pins the window to a fixed spot. In this
mode the window keeps its title bar (close and minimize buttons), its width and
height mean the client area (what the app renders), and the position is
whatever the user last dragged it to.
"""
import win32con
import win32gui

# Styles the window must have: a title bar with the system menu and minimize button.
TITLED_STYLES = win32con.WS_CAPTION | win32con.WS_SYSMENU | win32con.WS_MINIMIZEBOX
# Styles the window must not have: resizing or maximizing would fight the held size.
BLOCKED_STYLES = win32con.WS_THICKFRAME | win32con.WS_MAXIMIZEBOX


def client_size(hwnd):
    left, top, right, bottom = win32gui.GetClientRect(hwnd)
    return right - left, bottom - top


def window_pos(hwnd):
    left, top, _, _ = win32gui.GetWindowRect(hwnd)
    return left, top


def has_titled_style(hwnd):
    style = win32gui.GetWindowLong(hwnd, win32con.GWL_STYLE)
    return (style & TITLED_STYLES) == TITLED_STYLES and not (style & BLOCKED_STYLES)


def set_titled_style(hwnd):
    style = win32gui.GetWindowLong(hwnd, win32con.GWL_STYLE)
    style = (style | TITLED_STYLES) & ~BLOCKED_STYLES
    win32gui.SetWindowLong(hwnd, win32con.GWL_STYLE, style)
    win32gui.SetWindowPos(hwnd, None, 0, 0, 0, 0,
                          win32con.SWP_NOMOVE | win32con.SWP_NOSIZE | win32con.SWP_NOZORDER |
                          win32con.SWP_NOACTIVATE | win32con.SWP_FRAMECHANGED)


def apply_titled(hwnd, x, y, width, height):
    """Give the window a title bar, a width x height client area, and put its top-left corner at (x, y)."""
    if win32gui.IsIconic(hwnd) or win32gui.GetWindowPlacement(hwnd)[1] == win32con.SW_SHOWMAXIMIZED:
        win32gui.ShowWindow(hwnd, win32con.SW_RESTORE)
    set_titled_style(hwnd)

    # The frame (title bar + borders) is whatever the window has now beyond its client area.
    left, top, right, bottom = win32gui.GetWindowRect(hwnd)
    cur_w, cur_h = client_size(hwnd)
    frame_w = (right - left) - cur_w
    frame_h = (bottom - top) - cur_h

    win32gui.SetWindowPos(hwnd, None, x, y, width + frame_w, height + frame_h,
                          win32con.SWP_NOZORDER | win32con.SWP_NOACTIVATE | win32con.SWP_FRAMECHANGED)


def hold_titled(hwnd, width, height, last_pos):
    """Keep a titled window at width x height; return the position to remember.

    If the window still has its title bar and size, the user may have moved it, so
    its current position is returned. If the app reset its size or style, size,
    style and last_pos are put back. A minimized window is left alone.
    """
    if win32gui.IsIconic(hwnd):
        return last_pos
    if has_titled_style(hwnd) and client_size(hwnd) == (width, height):
        return window_pos(hwnd)
    apply_titled(hwnd, last_pos[0], last_pos[1], width, height)
    return last_pos
