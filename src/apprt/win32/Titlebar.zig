//! Native Windows titlebar appearance derived from Ghostty configuration.

const std = @import("std");
const win32 = @import("win32").everything;
const apprt = @import("../../apprt.zig");
const Config = @import("../../config/Config.zig");

const log = std.log.scoped(.win32_titlebar);

const Appearance = struct {
    dark: bool,
    caption_color: u32 = dwm_color_default,
    text_color: u32 = dwm_color_default,
};

/// Apply the configured light/dark preference and optional Ghostty colors to
/// the native non-client area. Color attributes are supported by Windows 11;
/// older systems retain their native colors while still attempting dark mode.
/// `system_dark` is the Windows app mode, used by the `system` theme.
/// `override` is the session theme from the `set_window_theme` action.
pub fn apply(
    hwnd: win32.HWND,
    config: *const Config,
    override: apprt.action.WindowTheme,
    high_contrast: bool,
    system_dark: bool,
) void {
    const value = if (high_contrast)
        highContrastAppearance(win32.GetSysColor(win32.COLOR_WINDOW))
    else
        appearance(config, effectiveTheme(config, override), system_dark);

    var dark: win32.BOOL = if (value.dark) win32.TRUE else win32.FALSE;
    setAttribute(hwnd, dwmwa_use_immersive_dark_mode, &dark) catch |err|
        log.debug("native titlebar theme unavailable: {}", .{err});

    var caption_color = value.caption_color;
    setAttribute(hwnd, dwmwa_caption_color, &caption_color) catch |err|
        log.debug("native titlebar caption color unavailable: {}", .{err});

    var text_color = value.text_color;
    setAttribute(hwnd, dwmwa_text_color, &text_color) catch |err|
        log.debug("native titlebar text color unavailable: {}", .{err});
}

fn effectiveTheme(
    config: *const Config,
    override: apprt.action.WindowTheme,
) Config.WindowTheme {
    return switch (override) {
        .config => config.@"window-theme",
        .system => .system,
        .light => .light,
        .dark => .dark,
    };
}

fn appearance(config: *const Config, theme: Config.WindowTheme, system_dark: bool) Appearance {
    const caption_background = config.@"window-titlebar-background" orelse
        config.background;
    const dark = switch (theme) {
        .auto => config.background
            .toTerminalRGB()
            .perceivedLuminance() <= 0.5,
        .ghostty => caption_background
            .toTerminalRGB()
            .perceivedLuminance() <= 0.5,
        // DWM draws a dark frame for TRUE whatever the Windows mode, so the
        // app sets the attribute from the mode itself.
        .system => system_dark,
        .dark => true,
        .light => false,
    };

    if (theme != .ghostty) return .{ .dark = dark };

    return .{
        .dark = dark,
        .caption_color = colorRef(caption_background),
        .text_color = colorRef(
            config.@"window-titlebar-foreground" orelse config.foreground,
        ),
    };
}

fn highContrastAppearance(system_background: u32) Appearance {
    return .{
        .dark = colorRefIsDark(system_background),
        // Reset any configured DWM colors so Windows can apply the active
        // high-contrast caption and text colors to the non-client area.
        .caption_color = dwm_color_default,
        .text_color = dwm_color_default,
    };
}

fn colorRefIsDark(color: u32) bool {
    const red = color & 0xFF;
    const green = (color >> 8) & 0xFF;
    const blue = (color >> 16) & 0xFF;
    return red * 299 + green * 587 + blue * 114 <= 127_500;
}

fn colorRef(color: Config.Color) u32 {
    // COLORREF stores bytes in 0x00BBGGRR order.
    return @as(u32, color.r) |
        (@as(u32, color.g) << 8) |
        (@as(u32, color.b) << 16);
}

fn setAttribute(
    hwnd: win32.HWND,
    attribute: u32,
    value: *const anyopaque,
) error{SetWindowAttribute}!void {
    const result = DwmSetWindowAttribute(hwnd, attribute, value, @sizeOf(u32));
    if (!win32.SUCCEEDED(result)) return error.SetWindowAttribute;
}

const dwmwa_use_immersive_dark_mode: u32 = 20;
const dwmwa_caption_color: u32 = 35;
const dwmwa_text_color: u32 = 36;
const dwm_color_default: u32 = 0xFFFFFFFF;

extern "dwmapi" fn DwmSetWindowAttribute(
    hwnd: win32.HWND,
    attribute: u32,
    value: *const anyopaque,
    value_size: u32,
) callconv(.winapi) win32.HRESULT;

test "Win32 titlebar auto theme follows terminal background" {
    var config = try Config.default(std.testing.allocator);
    defer config.deinit();

    config.@"window-theme" = .auto;
    config.background = .{ .r = 0x10, .g = 0x20, .b = 0x30 };
    try std.testing.expect(appearance(&config, config.@"window-theme", false).dark);

    config.background = .{ .r = 0xEE, .g = 0xEE, .b = 0xEE };
    try std.testing.expect(!appearance(&config, config.@"window-theme", true).dark);
}

test "Win32 system titlebar theme follows the Windows mode" {
    var config = try Config.default(std.testing.allocator);
    defer config.deinit();

    config.@"window-theme" = .system;
    try std.testing.expect(appearance(&config, config.@"window-theme", true).dark);
    try std.testing.expect(!appearance(&config, config.@"window-theme", false).dark);
}

test "Win32 Ghostty titlebar uses configured colors" {
    var config = try Config.default(std.testing.allocator);
    defer config.deinit();

    config.@"window-theme" = .ghostty;
    config.background = .{ .r = 0xFF, .g = 0xFF, .b = 0xFF };
    config.@"window-titlebar-background" = .{ .r = 0x12, .g = 0x34, .b = 0x56 };
    config.@"window-titlebar-foreground" = .{ .r = 0xAB, .g = 0xCD, .b = 0xEF };

    const value = appearance(&config, config.@"window-theme", false);
    try std.testing.expect(value.dark);
    try std.testing.expectEqual(@as(u32, 0x00563412), value.caption_color);
    try std.testing.expectEqual(@as(u32, 0x00EFCDAB), value.text_color);
}

test "Win32 session theme replaces the configured titlebar theme" {
    var config = try Config.default(std.testing.allocator);
    defer config.deinit();

    config.@"window-theme" = .ghostty;
    config.background = .{ .r = 0xFF, .g = 0xFF, .b = 0xFF };
    try std.testing.expectEqual(Config.WindowTheme.ghostty, effectiveTheme(&config, .config));

    // An override also drops the Ghostty caption colors.
    const dark = appearance(&config, effectiveTheme(&config, .dark), false);
    try std.testing.expect(dark.dark);
    try std.testing.expectEqual(dwm_color_default, dark.caption_color);
    try std.testing.expect(!appearance(&config, effectiveTheme(&config, .light), true).dark);
    try std.testing.expect(appearance(&config, effectiveTheme(&config, .system), true).dark);
}

test "Win32 native titlebar attributes match the DWM ABI" {
    try std.testing.expectEqual(@as(u32, 20), dwmwa_use_immersive_dark_mode);
    try std.testing.expectEqual(@as(u32, 35), dwmwa_caption_color);
    try std.testing.expectEqual(@as(u32, 36), dwmwa_text_color);
    try std.testing.expectEqual(@as(u32, 0xFFFFFFFF), dwm_color_default);
}

test "Win32 high contrast titlebar restores system-managed colors" {
    const dark = highContrastAppearance(0x00000000);
    try std.testing.expect(dark.dark);
    try std.testing.expectEqual(dwm_color_default, dark.caption_color);
    try std.testing.expectEqual(dwm_color_default, dark.text_color);

    const light = highContrastAppearance(0x00FFFFFF);
    try std.testing.expect(!light.dark);
    try std.testing.expectEqual(dwm_color_default, light.caption_color);
    try std.testing.expectEqual(dwm_color_default, light.text_color);
}
