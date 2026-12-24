//! Decides when the application quits without windows
//! (`quit-after-last-window-closed` and its delay).

const std = @import("std");
const win32 = @import("win32").everything;
const App = @import("App.zig");

const log = std.log.scoped(.win32);

/// Timers of the wakeup window; see ConfigActions, DeferredActions and
/// ShellOpen for the others.
pub const timer_id: usize = 0x3604;

const Decision = union(enum) {
    stay,
    quit,
    /// Quit after this many milliseconds without a window.
    wait: u32,
};

/// No surface remains, or the application started without a window.
pub fn start(app: *App) void {
    stop(app);
    switch (decide(
        app.config.@"quit-after-last-window-closed",
        if (app.config.@"quit-after-last-window-closed-delay") |value| value.asMilliseconds() else null,
        app.global_hotkeys.count() > 0,
    )) {
        .stay => {},
        .quit => win32.PostQuitMessage(0),
        .wait => |ms| {
            const hwnd = app.wakeup_hwnd orelse return win32.PostQuitMessage(0);
            if (win32.SetTimer(hwnd, timer_id, ms, null) == 0) {
                log.warn("SetTimer(quit) failed; quitting now: err={d}", .{@backingInt(win32.GetLastError())});
                return win32.PostQuitMessage(0);
            }
            app.quit_timer_active = true;
            log.info("quitting in {d} ms unless a window opens", .{ms});
        },
    }
}

/// A new surface keeps the application running.
pub fn stop(app: *App) void {
    if (!app.quit_timer_active) return;
    app.quit_timer_active = false;
    if (app.wakeup_hwnd) |hwnd| _ = win32.KillTimer(hwnd, timer_id);
}

pub fn expired(app: *App) void {
    if (!app.quit_timer_active) return;
    stop(app);
    // A reload can remove the setting while the timer runs.
    if (app.windows.items.len > 0 or !app.config.@"quit-after-last-window-closed") return;
    log.info("quitting after the configured delay without a window", .{});
    win32.PostQuitMessage(0);
}

/// Without `quit-after-last-window-closed` the application stays only while
/// a global keybinding can bring a window back.
fn decide(quit_after_last: bool, delay_ms: ?u32, reachable: bool) Decision {
    if (!quit_after_last) return if (reachable) .stay else .quit;
    const ms = delay_ms orelse return .quit;
    // The documented minimum, and the largest timeout SetTimer accepts.
    return .{ .wait = std.math.clamp(ms, std.time.ms_per_s, 0x7FFFFFFF) };
}

test "Win32 quit decision without windows" {
    const testing = std.testing;
    try testing.expectEqual(Decision.quit, decide(false, null, false));
    try testing.expectEqual(Decision.stay, decide(false, null, true));
    // The delay belongs to quit-after-last-window-closed.
    try testing.expectEqual(Decision.quit, decide(false, 5000, false));
    try testing.expectEqual(Decision.quit, decide(true, null, true));
    try testing.expectEqual(Decision{ .wait = 5000 }, decide(true, 5000, false));
    try testing.expectEqual(Decision{ .wait = 5000 }, decide(true, 5000, true));
    try testing.expectEqual(Decision{ .wait = 1000 }, decide(true, 10, true));
    try testing.expectEqual(Decision{ .wait = 0x7FFFFFFF }, decide(true, std.math.maxInt(u32), true));
}
