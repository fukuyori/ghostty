//! Tells the scrolling of a precision touchpad from that of a mouse wheel.
//!
//! Windows sends both as WM_MOUSEWHEEL, and GetCurrentInputMessageSource
//! calls both a mouse. Measured on Windows 11, the raw reports of the touchpad
//! arrive up to 2 ms before each wheel message while the fingers are down, and
//! the inertia after that sends wheel messages at most 31 ms apart. High
//! resolution mouse wheels send small deltas too, so the delta decides nothing.

const Touchpad = @This();

const std = @import("std");
const win32 = @import("win32").everything;

const log = std.log.scoped(.win32);

const window_ms = 100;

last_report: ?u64 = null,
last_wheel: ?u64 = null,

/// Ask for the raw reports of precision touchpads. Without INPUTSINK, Windows
/// sends them only while the application is in the foreground.
pub fn register(hwnd: win32.HWND) void {
    var device = [_]win32.RAWINPUTDEVICE{.{
        // HID usage page "digitizer", usage "touch pad".
        .usUsagePage = 0x0D,
        .usUsage = 0x05,
        .dwFlags = .{},
        .hwndTarget = hwnd,
    }};
    if (win32.RegisterRawInputDevices(&device, 1, @sizeOf(win32.RAWINPUTDEVICE)) == 0) {
        log.warn("touchpads scroll like a mouse wheel: RegisterRawInputDevices err={d}", .{
            @backingInt(win32.GetLastError()),
        });
    }
}

/// WM_INPUT. Only touchpads are registered.
pub fn report(self: *Touchpad, now: u64) void {
    self.last_report = now;
}

/// Whether a wheel message comes from a touchpad.
pub fn wheel(self: *Touchpad, now: u64) bool {
    const touchpad = recent(self.last_report, now) or recent(self.last_wheel, now);
    self.last_wheel = if (touchpad) now else null;
    return touchpad;
}

fn recent(time: ?u64, now: u64) bool {
    return now -| (time orelse return false) <= window_ms;
}

test "Win32 touchpad scrolling" {
    const testing = std.testing;
    var touchpad: Touchpad = .{};
    try testing.expect(!touchpad.wheel(1000));
    touchpad.report(2000);
    try testing.expect(touchpad.wheel(2002));
    // Inertia continues without reports.
    try testing.expect(touchpad.wheel(2002 + window_ms));
    try testing.expect(touchpad.wheel(2002 + 2 * window_ms));
    // A later mouse wheel, and the one after it.
    try testing.expect(!touchpad.wheel(2003 + 3 * window_ms));
    try testing.expect(!touchpad.wheel(2004 + 3 * window_ms));
}
