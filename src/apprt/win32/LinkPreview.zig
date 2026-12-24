//! Shows the target of the link under the pointer (`link-previews`) in the
//! bottom left corner of the pane, as GTK and macOS do. The core decides which
//! links have a preview.

const LinkPreview = @This();

const std = @import("std");
const brand = @import("../../brand.zig");
const win32 = @import("win32").everything;
const App = @import("App.zig");
const OverlayLabel = @import("OverlayLabel.zig");
const Surface = @import("Surface.zig");

const log = std.log.scoped(.win32);

var class: OverlayLabel.Class = .{
    .name = win32.L(brand.windows.window_class_prefix ++ "LinkPreview"),
};

label: OverlayLabel = .{ .class = &class },

/// `url` is empty when the pointer leaves the link.
pub fn update(self: *LinkPreview, app: *const App, surface: *Surface, url: []const u8) void {
    if (url.len == 0) return self.hide();
    self.label.prepare(surface.windowHwnd(), app.config, app.high_contrast, url) catch |err| {
        log.warn("failed to create the link preview: {}", .{err});
        return;
    };
    self.place(surface);
}

/// The pane moved or changed its size.
pub fn layout(self: *LinkPreview, surface: *Surface) void {
    if (self.label.shown) self.place(surface);
}

pub fn hide(self: *LinkPreview) void {
    self.label.hide();
}

pub fn deinit(self: *LinkPreview) void {
    self.label.deinit();
}

fn place(self: *LinkPreview, surface: *Surface) void {
    var pane: win32.RECT = std.mem.zeroes(win32.RECT);
    var pointer: win32.POINT = .{ .x = 0, .y = 0 };
    if (win32.GetWindowRect(surface.hwnd, &pane) == 0) return self.hide();
    _ = win32.GetCursorPos(&pointer);
    const dpi = @max(96, win32.GetDpiForWindow(surface.windowHwnd()));
    const margin = OverlayLabel.scaled(4, dpi);
    const size = self.label.measure(dpi, pane.right - pane.left - 2 * margin);
    self.label.show(position(pane, size, margin, pointer), size, dpi) catch |err| {
        log.warn("failed to show the link preview: {}", .{err});
        self.hide();
    };
}

/// The bottom left corner, or the first corner that leaves the link under the
/// pointer readable.
fn position(pane: win32.RECT, size: win32.SIZE, margin: i32, pointer: win32.POINT) win32.POINT {
    const left = pane.left + margin;
    const bottom = pane.bottom - margin - size.cy;
    const corners = [_]win32.POINT{
        .{ .x = left, .y = bottom },
        .{ .x = pane.right - margin - size.cx, .y = bottom },
    };
    for (corners) |corner| {
        if (pointer.x < corner.x or pointer.x >= corner.x + size.cx or
            pointer.y < corner.y or pointer.y >= corner.y + size.cy) return corner;
    }
    return .{ .x = left, .y = pane.top + margin };
}

test "Win32 link preview position" {
    const testing = std.testing;
    const pane: win32.RECT = .{ .left = -500, .top = 100, .right = -100, .bottom = 400 };
    const small: win32.SIZE = .{ .cx = 80, .cy = 30 };
    const cases = .{
        .{ small, -300, 200, -496, 366 },
        .{ small, -490, 380, -184, 366 },
        .{ small, -110, 380, -496, 366 },
        // A long target covers both corners.
        .{ win32.SIZE{ .cx = 392, .cy = 30 }, -300, 380, -496, 104 },
    };
    inline for (cases) |case| {
        const point = position(pane, case[0], 4, .{ .x = case[1], .y = case[2] });
        try testing.expectEqual(@as(i32, case[3]), point.x);
        try testing.expectEqual(@as(i32, case[4]), point.y);
    }
}
