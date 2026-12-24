//! Shows the grid size of a pane for a moment after the pane changed its size
//! (`resize-overlay`, `resize-overlay-position`, `resize-overlay-duration`).
//! The label is a popup owned by the terminal window, transparent to the
//! pointer, and works with every renderer.

const ResizeOverlay = @This();

const std = @import("std");
const brand = @import("../../brand.zig");
const win32 = @import("win32").everything;
const Config = @import("../../config.zig").Config;
const App = @import("App.zig");
const Surface = @import("Surface.zig");
const TabBar = @import("TabBar.zig");

const log = std.log.scoped(.win32);

const class_name = win32.L(brand.windows.window_class_prefix ++ "ResizeOverlay");
const timer_id = 1;
/// `after-first` ignores the size changes of a pane that has just appeared,
/// with the same delay as GTK.
const first_delay_ms = 250;
var class_registered = false;

const Colors = struct {
    background: u32 = 0,
    foreground: u32 = 0,
    border: u32 = 0,
};

hwnd: ?win32.HWND = null,
/// The last size of the pane, including its search bar. Opening the search
/// bar is not a resize.
width: i32 = 0,
height: i32 = 0,
/// When the pane was first laid out in a visible window.
first_shown: ?u64 = null,
pending: bool = false,
shown: bool = false,
label: [32:0]u16 = @splat(0),
label_len: i32 = 0,
colors: Colors = .{},

/// Called at the end of every window layout for each visible pane, after its
/// terminal has the new size.
pub fn layout(
    self: *ResizeOverlay,
    app: *const App,
    surface: *Surface,
    width: i32,
    height: i32,
) void {
    if (width != self.width or height != self.height) {
        self.width = width;
        self.height = height;
        self.pending = true;
    }
    // The popup would appear without its window. Showing the window runs the
    // layout again.
    if (win32.IsWindowVisible(surface.windowHwnd()) == 0) return;

    const now = win32.GetTickCount64();
    if (self.first_shown == null) self.first_shown = now;
    const pending = self.pending;
    self.pending = false;
    const show = pending and applies(
        app.config.@"resize-overlay",
        now - self.first_shown.?,
    );
    // The label on screen no longer matches the pane.
    if (pending and !show) self.hide();
    if (!show and !self.shown) return;

    self.place(app, surface, show) catch |err| {
        log.warn("failed to show the resize overlay: {}", .{err});
        self.hide();
    };
}

pub fn hide(self: *ResizeOverlay) void {
    if (!self.shown) return;
    self.shown = false;
    const hwnd = self.hwnd orelse return;
    _ = win32.KillTimer(hwnd, timer_id);
    _ = win32.ShowWindow(hwnd, win32.SW_HIDE);
}

pub fn deinit(self: *ResizeOverlay) void {
    const hwnd = self.hwnd orelse return;
    self.hide();
    self.hwnd = null;
    _ = win32.SetWindowLongPtrW(hwnd, win32.GWLP_USERDATA, 0);
    if (win32.DestroyWindow(hwnd) == 0) {
        log.warn("DestroyWindow(resize overlay) failed: err={d}", .{@backingInt(win32.GetLastError())});
    }
}

fn applies(mode: @FieldType(Config, "resize-overlay"), since_first_ms: u64) bool {
    return switch (mode) {
        .always => true,
        .never => false,
        .@"after-first" => since_first_ms >= first_delay_ms,
    };
}

/// Put the label over the pane and above its scrollbar and dimming. `restart`
/// also reads the grid size again and starts the time it stays visible.
fn place(self: *ResizeOverlay, app: *const App, surface: *Surface, restart: bool) !void {
    var pane: win32.RECT = std.mem.zeroes(win32.RECT);
    if (win32.GetWindowRect(surface.hwnd, &pane) == 0) return error.Win32Error;
    const dpi = @max(96, win32.GetDpiForWindow(surface.windowHwnd()));

    const hwnd = self.hwnd orelse hwnd: {
        const created = try create(surface.windowHwnd());
        self.hwnd = created;
        _ = win32.SetWindowLongPtrW(created, win32.GWLP_USERDATA, @bitCast(@intFromPtr(self)));
        break :hwnd created;
    };
    if (restart) {
        const core = surface.core_surface orelse return;
        const grid = core.size.grid();
        self.setLabel(grid.columns, grid.rows);
        // The name of the popup, for assistive technology and the checks.
        _ = win32.SetWindowTextW(hwnd, &self.label);
        self.colors = colorsFor(app.config, app.high_contrast);
        _ = win32.InvalidateRect(hwnd, null, win32.TRUE);
    }

    const size = self.measure(hwnd, dpi);
    const origin = position(
        app.config.@"resize-overlay-position",
        pane,
        size,
        scaled(8, dpi),
    );
    // Windows owns the region after a successful call.
    const radius = scaled(12, dpi);
    if (win32.CreateRoundRectRgn(0, 0, size.cx + 1, size.cy + 1, radius, radius)) |region| {
        if (win32.SetWindowRgn(hwnd, region, win32.TRUE) == 0) _ = win32.DeleteObject(region);
    }
    if (win32.SetWindowPos(hwnd, null, origin.x, origin.y, size.cx, size.cy, .{
        .NOACTIVATE = 1,
        .SHOWWINDOW = 1,
    }) == 0) return error.Win32Error;
    self.shown = true;

    if (restart) {
        // The largest timeout SetTimer accepts.
        const duration = @min(app.config.@"resize-overlay-duration".asMilliseconds(), 0x7FFFFFFF);
        if (win32.SetTimer(hwnd, timer_id, duration, null) == 0) return error.Win32Error;
    }
}

fn setLabel(self: *ResizeOverlay, columns: usize, rows: usize) void {
    var buf: [32]u8 = undefined;
    const text = std.fmt.bufPrint(&buf, "{d} x {d}", .{ columns, rows }) catch "";
    for (text, 0..) |char, i| self.label[i] = char;
    if (text.len < self.label.len) self.label[text.len] = 0;
    self.label_len = @intCast(text.len);
}

fn measure(self: *const ResizeOverlay, hwnd: win32.HWND, dpi: u32) win32.SIZE {
    var size: win32.SIZE = .{ .cx = 0, .cy = 0 };
    if (win32.GetDC(hwnd)) |hdc| {
        defer _ = win32.ReleaseDC(hwnd, hdc);
        const font = TabBar.createFontForDpi(dpi);
        defer if (font) |value| {
            _ = win32.DeleteObject(value);
        };
        const previous = if (font) |value| win32.SelectObject(hdc, value) else null;
        defer if (previous) |value| {
            _ = win32.SelectObject(hdc, value);
        };
        _ = win32.GetTextExtentPoint32W(hdc, &self.label, self.label_len, &size);
    }
    return .{
        .cx = size.cx + 2 * scaled(10, dpi),
        .cy = size.cy + 2 * scaled(5, dpi),
    };
}

/// The top-left corner of a label in a pane, both in screen coordinates.
fn position(
    where: @FieldType(Config, "resize-overlay-position"),
    pane: win32.RECT,
    size: win32.SIZE,
    margin: i32,
) win32.POINT {
    const center_x = pane.left + @divTrunc(pane.right - pane.left - size.cx, 2);
    const center_y = pane.top + @divTrunc(pane.bottom - pane.top - size.cy, 2);
    const right = pane.right - margin - size.cx;
    const top = pane.top + margin;
    const bottom = pane.bottom - margin - size.cy;
    return switch (where) {
        .center => .{ .x = center_x, .y = center_y },
        .@"top-left" => .{ .x = pane.left + margin, .y = top },
        .@"top-center" => .{ .x = center_x, .y = top },
        .@"top-right" => .{ .x = right, .y = top },
        .@"bottom-left" => .{ .x = pane.left + margin, .y = bottom },
        .@"bottom-center" => .{ .x = center_x, .y = bottom },
        .@"bottom-right" => .{ .x = right, .y = bottom },
    };
}

fn colorsFor(config: *const Config, high_contrast: bool) Colors {
    if (high_contrast) return .{
        .background = win32.GetSysColor(win32.COLOR_WINDOW),
        .foreground = win32.GetSysColor(win32.COLOR_WINDOWTEXT),
        .border = win32.GetSysColor(win32.COLOR_WINDOWTEXT),
    };
    return .{
        .background = colorRef(config.background),
        .foreground = colorRef(config.foreground),
        .border = 0x555555,
    };
}

fn colorRef(color: anytype) u32 {
    return @as(u32, color.r) | (@as(u32, color.g) << 8) | (@as(u32, color.b) << 16);
}

fn scaled(value: i32, dpi: u32) i32 {
    return @divTrunc(value * @as(i32, @intCast(dpi)) + 48, 96);
}

fn create(owner: win32.HWND) !win32.HWND {
    try registerClass();
    const style: win32.WINDOW_STYLE = @bitCast(@as(u32, @bitCast(win32.WS_POPUP)));
    const hwnd = win32.CreateWindowExW(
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
    ) orelse return error.CreateResizeOverlayFailed;
    // A layered window stays invisible until it has attributes.
    if (win32.SetLayeredWindowAttributes(hwnd, 0, 255, .{ .ALPHA = 1 }) == 0) {
        _ = win32.DestroyWindow(hwnd);
        return error.CreateResizeOverlayFailed;
    }
    return hwnd;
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
    if (win32.RegisterClassExW(&wc) == 0) return error.CreateResizeOverlayFailed;
    class_registered = true;
}

fn selfFor(hwnd: win32.HWND) ?*ResizeOverlay {
    const value = win32.GetWindowLongPtrW(hwnd, win32.GWLP_USERDATA);
    if (value == 0) return null;
    return @ptrFromInt(@as(usize, @bitCast(value)));
}

fn wndProc(
    hwnd: win32.HWND,
    msg: u32,
    wparam: win32.WPARAM,
    lparam: win32.LPARAM,
) callconv(.winapi) win32.LRESULT {
    const self = selfFor(hwnd) orelse return win32.DefWindowProcW(hwnd, msg, wparam, lparam);
    switch (msg) {
        win32.WM_ERASEBKGND => return 1,
        win32.WM_NCHITTEST => return win32.HTTRANSPARENT,
        win32.WM_TIMER => {
            if (wparam == timer_id) self.hide();
            return 0;
        },
        win32.WM_PAINT => {
            self.paint(hwnd);
            return 0;
        },
        else => return win32.DefWindowProcW(hwnd, msg, wparam, lparam),
    }
}

fn paint(self: *ResizeOverlay, hwnd: win32.HWND) void {
    var ps: win32.PAINTSTRUCT = std.mem.zeroes(win32.PAINTSTRUCT);
    const hdc = win32.BeginPaint(hwnd, &ps) orelse return;
    defer _ = win32.EndPaint(hwnd, &ps);
    var client: win32.RECT = std.mem.zeroes(win32.RECT);
    if (win32.GetClientRect(hwnd, &client) == 0) return;
    const dpi = @max(96, win32.GetDpiForWindow(hwnd));

    const brush = win32.CreateSolidBrush(self.colors.background) orelse return;
    defer _ = win32.DeleteObject(brush);
    const pen = win32.CreatePen(win32.PS_SOLID, scaled(1, dpi), self.colors.border) orelse return;
    defer _ = win32.DeleteObject(pen);
    const font = TabBar.createFontForDpi(dpi);
    defer if (font) |value| {
        _ = win32.DeleteObject(value);
    };

    // Selected objects must leave the context before they are deleted.
    const state = win32.SaveDC(hdc);
    defer _ = win32.RestoreDC(hdc, state);
    _ = win32.SelectObject(hdc, brush);
    _ = win32.SelectObject(hdc, pen);
    if (font) |value| _ = win32.SelectObject(hdc, value);

    const radius = scaled(12, dpi);
    _ = win32.RoundRect(hdc, 0, 0, client.right, client.bottom, radius, radius);
    _ = win32.SetBkMode(hdc, win32.TRANSPARENT);
    _ = win32.SetTextColor(hdc, self.colors.foreground);
    _ = win32.DrawTextW(hdc, &self.label, self.label_len, &client, .{
        .CENTER = 1,
        .VCENTER = 1,
        .SINGLELINE = 1,
    });
}

test "Win32 resize overlay modes" {
    const testing = std.testing;
    try testing.expect(applies(.always, 0));
    try testing.expect(!applies(.never, 10_000));
    try testing.expect(!applies(.@"after-first", first_delay_ms - 1));
    try testing.expect(applies(.@"after-first", first_delay_ms));
}

test "Win32 resize overlay positions" {
    const testing = std.testing;
    const pane: win32.RECT = .{ .left = -500, .top = 100, .right = -100, .bottom = 400 };
    const size: win32.SIZE = .{ .cx = 80, .cy = 30 };
    const expected = .{
        .{ .center, -340, 235 },
        .{ .@"top-left", -492, 108 },
        .{ .@"top-center", -340, 108 },
        .{ .@"top-right", -188, 108 },
        .{ .@"bottom-left", -492, 362 },
        .{ .@"bottom-center", -340, 362 },
        .{ .@"bottom-right", -188, 362 },
    };
    inline for (expected) |entry| {
        const point = position(entry[0], pane, size, 8);
        try testing.expectEqual(@as(i32, entry[1]), point.x);
        try testing.expectEqual(@as(i32, entry[2]), point.y);
    }
}

test "Win32 resize overlay label" {
    var overlay: ResizeOverlay = .{};
    overlay.setLabel(120, 40);
    try std.testing.expectEqualSlices(
        u16,
        win32.L("120 x 40"),
        overlay.label[0..@intCast(overlay.label_len)],
    );
}
