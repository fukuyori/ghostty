//! Dims the unfocused panes of a split tab (`unfocused-split-opacity` and
//! `unfocused-split-fill`). Each dimmed pane is covered by a translucent
//! popup owned by the terminal window, like the split dividers. The popups
//! are transparent to the pointer and work with every renderer.

const std = @import("std");
const brand = @import("../../brand.zig");
const win32 = @import("win32").everything;
const Config = @import("../../config.zig").Config;
const App = @import("App.zig");
const Window = @import("Window.zig");

const log = std.log.scoped(.win32);

const class_name = win32.L(brand.windows.window_class_prefix ++ "SplitDim");
var class_registered = false;

/// Cover the panes that are visible and not the last focused one of the
/// active tab, and hide the covers that are no longer needed. The pane stays
/// undimmed while another window is active, as on macOS.
pub fn update(app: *App, window: *Window) void {
    const alpha = overlayAlpha(app.config.@"unfocused-split-opacity", app.high_contrast);
    if (alpha == 0) return hide(window, 0);

    const color = fillColor(app.config);
    const focused = window.focusedSurface();
    var used: usize = 0;
    for (window.active_tab.surfaces.items) |surface| {
        // A zoomed split hides its siblings, and the layout hides them before
        // this runs.
        if (surface == focused or !styleVisible(surface.hwnd)) continue;

        var rect: win32.RECT = std.mem.zeroes(win32.RECT);
        if (win32.GetWindowRect(surface.hwnd, &rect) == 0) {
            log.warn("GetWindowRect(split dim) failed: err={d}", .{@backingInt(win32.GetLastError())});
            continue;
        }
        if (rect.right <= rect.left or rect.bottom <= rect.top) continue;

        const hwnd = overlayAt(app, window, used) orelse break;
        used += 1;
        apply(hwnd, color, alpha);

        // Keep the pane's scrollbar above its cover.
        const above: ?win32.HWND = if (surface.scrollbar) |bar| bar.hwnd else null;
        if (win32.SetWindowPos(
            hwnd,
            above,
            rect.left,
            rect.top,
            rect.right - rect.left,
            rect.bottom - rect.top,
            .{
                .NOZORDER = @intFromBool(above == null),
                .NOACTIVATE = 1,
                .SHOWWINDOW = 1,
            },
        ) == 0) {
            log.warn("SetWindowPos(split dim) failed: err={d}", .{@backingInt(win32.GetLastError())});
        }
    }
    hide(window, used);
}

pub fn hide(window: *const Window, first: usize) void {
    const start = @min(first, window.split_dim_hwnds.items.len);
    for (window.split_dim_hwnds.items[start..]) |hwnd| {
        _ = win32.ShowWindow(hwnd, win32.SW_HIDE);
    }
}

/// The popups are owned by the terminal window, so Windows destroys them
/// together with it.
fn overlayAt(app: *App, window: *Window, index: usize) ?win32.HWND {
    if (index < window.split_dim_hwnds.items.len) return window.split_dim_hwnds.items[index];

    const hwnd = create(window.hwnd) catch |err| {
        log.warn("failed to create split dim window: {}", .{err});
        return null;
    };
    window.split_dim_hwnds.append(app.alloc, hwnd) catch |err| {
        log.warn("failed to retain split dim window: {}", .{err});
        _ = win32.DestroyWindow(hwnd);
        return null;
    };
    return hwnd;
}

fn create(owner: win32.HWND) !win32.HWND {
    try registerClass();
    const style: win32.WINDOW_STYLE = @bitCast(@as(u32, @bitCast(win32.WS_POPUP)));
    return win32.CreateWindowExW(
        .{ .LAYERED = 1, .TRANSPARENT = 1, .NOACTIVATE = 1, .TOOLWINDOW = 1 },
        class_name,
        win32.L(""),
        style,
        0,
        0,
        0,
        0,
        owner,
        null,
        win32.GetModuleHandleW(null),
        null,
    ) orelse error.CreateSplitDimFailed;
}

fn registerClass() !void {
    if (class_registered) return;
    const wc: win32.WNDCLASSEXW = .{
        .cbSize = @sizeOf(win32.WNDCLASSEXW),
        .style = .{ .HREDRAW = 1, .VREDRAW = 1 },
        .lpfnWndProc = wndProc,
        .cbClsExtra = 0,
        .cbWndExtra = 0,
        .hInstance = win32.GetModuleHandleW(null),
        .hIcon = null,
        .hCursor = win32.LoadCursorW(null, win32.IDC_ARROW),
        .hbrBackground = null,
        .lpszMenuName = null,
        .lpszClassName = class_name,
        .hIconSm = null,
    };
    if (win32.RegisterClassExW(&wc) == 0) return error.CreateSplitDimFailed;
    class_registered = true;
}

/// The window keeps its color in its user data, so painting needs no pointer
/// into state that can go away.
fn apply(hwnd: win32.HWND, color: u32, alpha: u8) void {
    if (win32.GetWindowLongPtrW(hwnd, win32.GWLP_USERDATA) != color) {
        _ = win32.SetWindowLongPtrW(hwnd, win32.GWLP_USERDATA, color);
        _ = win32.InvalidateRect(hwnd, null, win32.TRUE);
    }
    if (win32.SetLayeredWindowAttributes(hwnd, 0, alpha, .{ .ALPHA = 1 }) == 0) {
        log.warn("SetLayeredWindowAttributes(split dim) failed: err={d}", .{
            @backingInt(win32.GetLastError()),
        });
    }
}

/// WS_VISIBLE of the pane itself. IsWindowVisible also asks the parent, which
/// is not visible yet when the layout runs from WM_SHOWWINDOW.
fn styleVisible(hwnd: win32.HWND) bool {
    const visible: u32 = 0x10000000;
    const style: u32 = @bitCast(win32.GetWindowLongW(hwnd, win32.GWL_STYLE));
    return style & visible != 0;
}

/// Opacity of the cover: the opposite of the pane's opacity. High contrast
/// asks for readable text, so nothing is dimmed there.
fn overlayAlpha(pane_opacity: f64, high_contrast: bool) u8 {
    if (high_contrast) return 0;
    return @intFromFloat(@round((1.0 - std.math.clamp(pane_opacity, 0.15, 1.0)) * 255.0));
}

fn fillColor(config: *const Config) u32 {
    const color = config.@"unfocused-split-fill" orelse config.background;
    return @as(u32, color.r) | (@as(u32, color.g) << 8) | (@as(u32, color.b) << 16);
}

fn wndProc(
    hwnd: win32.HWND,
    msg: u32,
    wparam: win32.WPARAM,
    lparam: win32.LPARAM,
) callconv(.winapi) win32.LRESULT {
    switch (msg) {
        win32.WM_ERASEBKGND => return 1,
        win32.WM_NCHITTEST => return win32.HTTRANSPARENT,
        win32.WM_PAINT => {
            var ps: win32.PAINTSTRUCT = std.mem.zeroes(win32.PAINTSTRUCT);
            const hdc = win32.BeginPaint(hwnd, &ps) orelse return 0;
            defer _ = win32.EndPaint(hwnd, &ps);
            var client: win32.RECT = std.mem.zeroes(win32.RECT);
            if (win32.GetClientRect(hwnd, &client) == 0) return 0;
            const color: u32 = @intCast(win32.GetWindowLongPtrW(hwnd, win32.GWLP_USERDATA));
            const brush = win32.CreateSolidBrush(color) orelse return 0;
            defer _ = win32.DeleteObject(brush);
            _ = win32.FillRect(hdc, &client, brush);
            return 0;
        },
        else => return win32.DefWindowProcW(hwnd, msg, wparam, lparam),
    }
}

test "Win32 split dim opacity" {
    try std.testing.expectEqual(@as(u8, 77), overlayAlpha(0.7, false));
    try std.testing.expectEqual(@as(u8, 0), overlayAlpha(1.0, false));
    try std.testing.expectEqual(@as(u8, 217), overlayAlpha(0.0, false));
    try std.testing.expectEqual(@as(u8, 0), overlayAlpha(0.7, true));
}

test "Win32 split dim fill defaults to the background" {
    var config = try Config.default(std.testing.allocator);
    defer config.deinit();
    config.background = .{ .r = 0x11, .g = 0x22, .b = 0x33 };
    try std.testing.expectEqual(@as(u32, 0x332211), fillColor(&config));
    config.@"unfocused-split-fill" = .{ .r = 0xAA, .g = 0xBB, .b = 0xCC };
    try std.testing.expectEqual(@as(u32, 0xCCBBAA), fillColor(&config));
}
