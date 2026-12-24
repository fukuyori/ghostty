//! Shows the grid size of a pane for a moment after the pane changed its size
//! (`resize-overlay`, `resize-overlay-position`, `resize-overlay-duration`).

const ResizeOverlay = @This();

const std = @import("std");
const brand = @import("../../brand.zig");
const win32 = @import("win32").everything;
const Config = @import("../../config.zig").Config;
const App = @import("App.zig");
const Surface = @import("Surface.zig");
const OverlayLabel = @import("OverlayLabel.zig");

const log = std.log.scoped(.win32);

var class: OverlayLabel.Class = .{
    .name = win32.L(brand.windows.window_class_prefix ++ "ResizeOverlay"),
};
/// `after-first` ignores the size changes of a pane that has just appeared,
/// with the same delay as GTK.
const first_delay_ms = 250;

label: OverlayLabel = .{ .class = &class },
/// The last size of the pane, including its search bar. Opening the search
/// bar is not a resize.
width: i32 = 0,
height: i32 = 0,
/// When the pane was first laid out in a visible window.
first_shown: ?u64 = null,
pending: bool = false,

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
    if (!show and !self.label.shown) return;

    self.place(app, surface, show) catch |err| {
        log.warn("failed to show the resize overlay: {}", .{err});
        self.hide();
    };
}

pub fn hide(self: *ResizeOverlay) void {
    self.label.hide();
}

pub fn deinit(self: *ResizeOverlay) void {
    self.label.deinit();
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

    if (restart) {
        const core = surface.core_surface orelse return;
        const grid = core.size.grid();
        var buf: [48]u8 = undefined;
        const text = try std.fmt.bufPrint(&buf, "{d} x {d}", .{ grid.columns, grid.rows });
        try self.label.prepare(surface.windowHwnd(), app.config, app.high_contrast, text);
    }

    const size = self.label.measure(dpi, std.math.maxInt(i32));
    const origin = position(
        app.config.@"resize-overlay-position",
        pane,
        size,
        OverlayLabel.scaled(8, dpi),
    );
    try self.label.show(origin, size, dpi);
    if (restart) try self.label.hideAfter(app.config.@"resize-overlay-duration".asMilliseconds());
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
