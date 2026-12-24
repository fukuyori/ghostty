//! One line of text in a rounded box over a pane, used by the resize overlay
//! and the link preview. The box is a popup owned by the terminal window,
//! transparent to the pointer, never activated, and works with every renderer.

const OverlayLabel = @This();

const std = @import("std");
const win32 = @import("win32").everything;
const Config = @import("../../config.zig").Config;
const TabBar = @import("TabBar.zig");

const log = std.log.scoped(.win32);

const timer_id = 1;
const max_text = 1024;

/// A window class of its own lets checks and tools tell the labels apart.
pub const Class = struct {
    name: [:0]const u16,
    registered: bool = false,
};

const Colors = struct {
    background: u32 = 0,
    foreground: u32 = 0,
    border: u32 = 0,
};

class: *Class,
hwnd: ?win32.HWND = null,
shown: bool = false,
text: [max_text:0]u16 = @splat(0),
text_len: usize = 0,
colors: Colors = .{},

pub fn deinit(self: *OverlayLabel) void {
    const hwnd = self.hwnd orelse return;
    self.hide();
    self.hwnd = null;
    _ = win32.SetWindowLongPtrW(hwnd, win32.GWLP_USERDATA, 0);
    if (win32.DestroyWindow(hwnd) == 0) {
        log.warn("DestroyWindow(overlay label) failed: err={d}", .{@backingInt(win32.GetLastError())});
    }
}

pub fn hide(self: *OverlayLabel) void {
    if (!self.shown) return;
    self.shown = false;
    const hwnd = self.hwnd orelse return;
    _ = win32.KillTimer(hwnd, timer_id);
    _ = win32.ShowWindow(hwnd, win32.SW_HIDE);
}

/// Set the text and take the current colors. Creates the hidden window.
pub fn prepare(
    self: *OverlayLabel,
    owner: win32.HWND,
    config: *const Config,
    high_contrast: bool,
    text: []const u8,
) !void {
    const hwnd = self.hwnd orelse hwnd: {
        const created = try create(self.class, owner);
        self.hwnd = created;
        _ = win32.SetWindowLongPtrW(created, win32.GWLP_USERDATA, @bitCast(@intFromPtr(self)));
        break :hwnd created;
    };
    self.setText(text);
    // The name of the popup, for assistive technology and the checks.
    _ = win32.SetWindowTextW(hwnd, &self.text);
    self.colors = colorsFor(config, high_contrast);
    _ = win32.InvalidateRect(hwnd, null, win32.TRUE);
}

/// The size of the box, no wider than `max_width`. A longer text ends in an
/// ellipsis.
pub fn measure(self: *const OverlayLabel, dpi: u32, max_width: i32) win32.SIZE {
    var size: win32.SIZE = .{ .cx = 0, .cy = 0 };
    if (win32.GetDC(self.hwnd)) |hdc| {
        defer _ = win32.ReleaseDC(self.hwnd, hdc);
        const font = TabBar.createFontForDpi(dpi);
        defer if (font) |value| {
            _ = win32.DeleteObject(value);
        };
        const previous = if (font) |value| win32.SelectObject(hdc, value) else null;
        defer if (previous) |value| {
            _ = win32.SelectObject(hdc, value);
        };
        _ = win32.GetTextExtentPoint32W(hdc, &self.text, @intCast(self.text_len), &size);
    }
    return .{
        .cx = @max(1, @min(max_width, size.cx + 2 * scaled(10, dpi))),
        .cy = size.cy + 2 * scaled(5, dpi),
    };
}

/// Show the box at a point in screen coordinates.
pub fn show(self: *OverlayLabel, origin: win32.POINT, size: win32.SIZE, dpi: u32) !void {
    const hwnd = self.hwnd orelse return error.Win32Error;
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
}

/// Hide the box after a time, counted from now.
pub fn hideAfter(self: *OverlayLabel, milliseconds: u32) !void {
    // The largest timeout SetTimer accepts.
    if (win32.SetTimer(self.hwnd, timer_id, @min(milliseconds, 0x7FFFFFFF), null) == 0) return error.Win32Error;
}

pub fn scaled(value: i32, dpi: u32) i32 {
    return @divTrunc(value * @as(i32, @intCast(dpi)) + 48, 96);
}

/// Text of programs can hold characters that move or reorder the rest of the
/// line. They are replaced, so that a link cannot look like another one.
fn setText(self: *OverlayLabel, text: []const u8) void {
    self.text_len = 0;
    var index: usize = 0;
    while (index < text.len) {
        // Zero for a byte that cannot start a character.
        const length: usize = std.unicode.utf8ByteSequenceLength(text[index]) catch 0;
        const valid = length > 0 and index + length <= text.len and
            std.unicode.utf8ValidateSlice(text[index..][0..length]);
        const decoded: u21 = if (valid)
            std.unicode.utf8Decode(text[index..][0..length]) catch 0xFFFD
        else
            0xFFFD;
        index += if (valid) length else 1;
        const char: u21 = if (safe(decoded)) decoded else 0xFFFD;
        const units: usize = if (char > 0xFFFF) 2 else 1;
        if (self.text_len + units > max_text - 1) {
            self.append(0x2026);
            break;
        }
        if (units == 2) {
            const value = char - 0x10000;
            self.append(@intCast(0xD800 + (value >> 10)));
            self.append(@intCast(0xDC00 + (value & 0x3FF)));
        } else self.append(@intCast(char));
    }
    self.text[self.text_len] = 0;
}

fn append(self: *OverlayLabel, unit: u16) void {
    self.text[self.text_len] = unit;
    self.text_len += 1;
}

fn safe(char: u21) bool {
    return switch (char) {
        0...0x1F, 0x7F...0x9F => false,
        // Zero-width characters, bidirectional controls and separators.
        0x061C, 0x200B...0x200F, 0x2028...0x202E, 0x2060...0x206F, 0xFEFF => false,
        else => true,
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

fn create(class: *Class, owner: win32.HWND) !win32.HWND {
    try registerClass(class);
    const style: win32.WINDOW_STYLE = @bitCast(@as(u32, @bitCast(win32.WS_POPUP)));
    const hwnd = win32.CreateWindowExW(
        .{ .LAYERED = 1, .TRANSPARENT = 1, .NOACTIVATE = 1, .TOOLWINDOW = 1 },
        class.name,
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
    ) orelse return error.CreateOverlayLabelFailed;
    // A layered window stays invisible until it has attributes.
    if (win32.SetLayeredWindowAttributes(hwnd, 0, 255, .{ .ALPHA = 1 }) == 0) {
        _ = win32.DestroyWindow(hwnd);
        return error.CreateOverlayLabelFailed;
    }
    return hwnd;
}

fn registerClass(class: *Class) !void {
    if (class.registered) return;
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
        .lpszClassName = class.name,
        .hIconSm = null,
    };
    if (win32.RegisterClassExW(&wc) == 0) return error.CreateOverlayLabelFailed;
    class.registered = true;
}

fn selfFor(hwnd: win32.HWND) ?*OverlayLabel {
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

fn paint(self: *OverlayLabel, hwnd: win32.HWND) void {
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
    client.left += scaled(10, dpi);
    client.right -= scaled(10, dpi);
    _ = win32.DrawTextW(hdc, &self.text, @intCast(self.text_len), &client, .{
        .VCENTER = 1,
        .SINGLELINE = 1,
        .NOPREFIX = 1,
        .END_ELLIPSIS = 1,
    });
}

test "Win32 overlay label text" {
    const testing = std.testing;
    var class: Class = .{ .name = win32.L("test") };
    var label: OverlayLabel = .{ .class = &class };
    label.setText("https://例え.jp/?a=1&b=😀");
    try testing.expectEqualSlices(u16, win32.L("https://例え.jp/?a=1&b=😀"), label.text[0..label.text_len]);
    label.setText("a\u{202E}b\nc\xFFd");
    try testing.expectEqualSlices(u16, win32.L("a\u{FFFD}b\u{FFFD}c\u{FFFD}d"), label.text[0..label.text_len]);
    const long: [max_text + 10]u8 = @splat('x');
    label.setText(&long);
    try testing.expectEqual(@as(usize, max_text), label.text_len);
    try testing.expectEqual(@as(u16, 0x2026), label.text[max_text - 1]);
    label.setText("");
    try testing.expectEqual(@as(usize, 0), label.text_len);
}
