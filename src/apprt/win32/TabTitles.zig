//! Tab and window titles for the Win32 runtime: title actions, the tab-title
//! dialog, focused-window title synchronization, and title-change notification.

const std = @import("std");
const win32 = @import("win32").everything;
const apprt = @import("../../apprt.zig");
const brand = @import("../../brand.zig");
const App = @import("App.zig");
const Bell = @import("Bell.zig");
const TabBarController = @import("TabBarController.zig");
const Surface = @import("Surface.zig");
const TabBarAccessibility = @import("TabBarAccessibility.zig");
const Window = @import("Window.zig");
const DeferredActions = @import("DeferredActions.zig");

const log = std.log.scoped(.win32);

const tab_title_dialog_id: usize = 102;
const tab_title_edit_id: i32 = 1001;
const tab_title_capacity: usize = 512;
const dialog_ok_id: u16 = 1;
const dialog_cancel_id: u16 = 2;

pub fn tabTitleChanged(self: *App, surface: *const Surface) void {
    const window = self.windowForSurface(surface) orelse return;
    TabBarController.invalidate(window);
    TabBarAccessibility.sync(self, window, false, false);
    TabBarAccessibility.notifyChildNameChanged(window, surface);
}

pub fn syncWindowTitle(self: *App, surface: *Surface) void {
    const window = self.windowForSurface(surface);
    const base = if (window) |w|
        w.titleForSurface(surface) orelse surface.title orelse brand.display_name
    else
        surface.title orelse brand.display_name;
    const ringing = if (window) |w| if (w.tabForSurface(surface)) |tab| tab.bellRinging() else false else false;
    const value = Bell.decorate(self.alloc, base, ringing) catch base;
    defer if (value.ptr != base.ptr) self.alloc.free(value);

    // A window title replaces the tab's title in the caption only. The pane
    // keeps its own name for assistive technology.
    const window_base = if (window) |w| w.title_override orelse base else base;
    const window_value = if (window_base.ptr == base.ptr)
        value
    else
        Bell.decorate(self.alloc, window_base, ringing) catch window_base;
    defer if (window_value.ptr != value.ptr and window_value.ptr != window_base.ptr) self.alloc.free(window_value);

    surface.applyTitle(value, window_value) catch |err| {
        log.warn("failed to synchronize focused surface title: {}", .{err});
    };
}

/// `set_window_title`: an empty title returns to the active tab's title.
pub fn setWindowTitle(
    self: *App,
    target: apprt.Target,
    value: apprt.action.SetTitle,
) !bool {
    const surface = App.targetSurface(target) orelse {
        log.warn("set_window_title targeted the application", .{});
        return false;
    };
    const window = self.windowForSurface(surface) orelse {
        log.warn("set_window_title targeted an unowned surface", .{});
        return false;
    };
    try window.setTitleOverride(self.alloc, value.title);
    window.focusedSurface().syncTitle();
    return true;
}

/// `copy_title_to_clipboard`: the terminal's title, not a tab or window title
/// set over it. An empty title has no effect.
pub fn copyTitleToClipboard(target: apprt.Target) bool {
    const surface = App.targetSurface(target) orelse return false;
    const title = surface.title orelse return false;
    if (title.len == 0) return false;
    surface.setClipboard(.standard, &.{.{ .mime = "text/plain", .data = title }}, false) catch |err| {
        log.warn("failed to copy the title: {}", .{err});
        return false;
    };
    return true;
}

pub fn setTitle(target: apprt.Target, value: apprt.action.SetTitle) !bool {
    switch (target) {
        .app => {
            log.warn("set_title targeted the application", .{});
            return false;
        },
        .surface => |surface| {
            try surface.rt_surface.setTitle(value.title);
            return true;
        },
    }
}

pub fn setTabTitle(
    self: *App,
    target: apprt.Target,
    value: apprt.action.SetTitle,
) !bool {
    const surface = App.targetSurface(target) orelse {
        log.warn("set_tab_title targeted the application", .{});
        return false;
    };
    const window = self.windowForSurface(surface) orelse {
        log.warn("set_tab_title targeted an unowned surface", .{});
        return false;
    };
    if (!try window.setTabTitle(self.alloc, surface, value.title)) return false;
    TabBarController.invalidate(window);
    TabBarAccessibility.sync(self, window, false, false);
    TabBarAccessibility.notifyChildNameChanged(window, surface);
    if (window.focusedSurface() == surface or
        window.tabForSurface(surface) == window.active_tab)
    {
        window.focusedSurface().syncTitle();
    }
    return true;
}

pub fn promptTitle(
    self: *App,
    target: apprt.Target,
    value: apprt.action.PromptTitle,
) !bool {
    if (value != .tab) {
        log.warn("Win32 prompt_title is only implemented for tabs", .{});
        return false;
    }
    const surface = App.targetSurface(target) orelse {
        log.warn("prompt_tab_title targeted the application", .{});
        return false;
    };
    const window = self.windowForSurface(surface) orelse {
        log.warn("prompt_tab_title targeted an unowned surface", .{});
        return false;
    };
    const index = window.tabIndexForSurface(surface) orelse return false;
    return try promptTabTitle(self, window, index);
}

const TabTitleDialogContext = struct {
    initial: [*:0]const u16,
    result: [tab_title_capacity:0]u16 = @as([tab_title_capacity:0]u16, @splat(0)),
    result_len: usize = 0,
    accepted: bool = false,
};

fn tabTitleDialogContext(hwnd: win32.HWND) ?*TabTitleDialogContext {
    const ptr = win32.GetWindowLongPtrW(hwnd, win32.GWLP_USERDATA);
    if (ptr == 0) return null;
    return @ptrFromInt(@as(usize, @bitCast(ptr)));
}

fn tabTitleDialogProc(
    hwnd: win32.HWND,
    msg: u32,
    wparam: win32.WPARAM,
    lparam: win32.LPARAM,
) callconv(.winapi) win32.LRESULT {
    switch (msg) {
        win32.WM_INITDIALOG => {
            const context: *TabTitleDialogContext = @ptrFromInt(
                @as(usize, @bitCast(lparam)),
            );
            _ = win32.SetWindowLongPtrW(
                hwnd,
                win32.GWLP_USERDATA,
                @bitCast(@intFromPtr(context)),
            );
            _ = win32.SetDlgItemTextW(hwnd, tab_title_edit_id, context.initial);
            _ = win32.SendDlgItemMessageW(
                hwnd,
                tab_title_edit_id,
                win32.EM_SETLIMITTEXT,
                tab_title_capacity - 1,
                0,
            );
            _ = win32.SendDlgItemMessageW(
                hwnd,
                tab_title_edit_id,
                win32.EM_SETSEL,
                0,
                -1,
            );
            return 1;
        },
        win32.WM_COMMAND => {
            const command: u16 = @truncate(wparam);
            switch (command) {
                dialog_ok_id => {
                    const context = tabTitleDialogContext(hwnd) orelse return 0;
                    const len = win32.GetDlgItemTextW(
                        hwnd,
                        tab_title_edit_id,
                        &context.result,
                        tab_title_capacity,
                    );
                    context.result_len = @intCast(@max(0, len));
                    context.accepted = true;
                    _ = win32.EndDialog(hwnd, dialog_ok_id);
                    return 1;
                },
                dialog_cancel_id => {
                    _ = win32.EndDialog(hwnd, dialog_cancel_id);
                    return 1;
                },
                else => {},
            }
        },
        win32.WM_CLOSE => {
            _ = win32.EndDialog(hwnd, dialog_cancel_id);
            return 1;
        },
        else => {},
    }
    return 0;
}

pub fn promptTabTitle(self: *App, window: *Window, index: usize) !bool {
    const surface = window.focusedSurfaceAt(index) orelse return false;
    const core = surface.core_surface orelse return false;
    return DeferredActions.enqueue(self, .{ .rename = core.id });
}

/// Only called by the outer message loop, never from a core key callback.
pub fn showPrompt(self: *App, id: u64) !void {
    const surface = DeferredActions.resolve(self, id) orelse return;
    const window = self.windowForSurface(surface) orelse return;
    const index = window.tabIndexForSurface(surface) orelse return;
    const initial = window.tabTitleAt(index) orelse brand.display_name;
    const initial_wide = try std.unicode.utf8ToUtf16LeAllocZ(self.alloc, initial);
    defer self.alloc.free(initial_wide);

    var context: TabTitleDialogContext = .{ .initial = initial_wide.ptr };
    const resource: [*:0]const u16 = @ptrFromInt(tab_title_dialog_id);
    const result = win32.DialogBoxParamW(
        win32.GetModuleHandleW(null),
        resource,
        window.hwnd,
        tabTitleDialogProc,
        @bitCast(@intFromPtr(&context)),
    );
    if (result == -1) {
        log.warn("DialogBoxParamW(tab title) failed: err={d}", .{
            @backingInt(win32.GetLastError()),
        });
        return;
    }
    if (!context.accepted) return;

    // The shell can exit or the tab can move while the modal loop runs.
    const live_surface = DeferredActions.resolve(self, id) orelse return;
    const live_window = self.windowForSurface(live_surface) orelse return;

    const title = try std.unicode.utf16LeToUtf8Alloc(
        self.alloc,
        context.result[0..context.result_len],
    );
    defer self.alloc.free(title);
    if (!try live_window.setTabTitle(self.alloc, live_surface, title)) return;
    TabBarController.invalidate(live_window);
    TabBarAccessibility.sync(self, live_window, false, false);
    TabBarAccessibility.notifyChildNameChanged(live_window, live_surface);
    if (live_window.active_tab == live_window.tabForSurface(live_surface)) {
        live_window.focusedSurface().syncTitle();
    }
}
