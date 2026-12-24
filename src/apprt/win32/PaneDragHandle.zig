//! The handle at the top of a pane (`drag-handle`). Dragging it onto another
//! pane of the same tab moves the pane beside that one. The handle and the
//! marked half of the target are popups owned by the terminal window, like the
//! split dividers, and work with every renderer.

const PaneDragHandle = @This();

const std = @import("std");
const brand = @import("../../brand.zig");
const win32 = @import("win32").everything;
const App = @import("App.zig");
const Mouse = @import("Mouse.zig");
const OverlayLabel = @import("OverlayLabel.zig");
const QuickTerminal = @import("QuickTerminal.zig");
const Surface = @import("Surface.zig");
const Window = @import("Window.zig");
const WindowCommands = @import("WindowCommands.zig");

const log = std.log.scoped(.win32);

const handle_class = win32.L(brand.windows.window_class_prefix ++ "PaneDragHandle");
const target_class = win32.L(brand.windows.window_class_prefix ++ "PaneDropTarget");
var classes_registered = false;

/// Same size as on macOS.
const handle_width = 80;
const handle_height = 12;

/// Checks where the pointer is while `auto` shows the handle. The handle can
/// appear under a pointer at rest, and Windows then reports no leave.
const pointer_timer = 1;
const pointer_interval_ms = 100;

/// The handle being dragged. A process has one pointer capture.
var active: ?*Surface = null;

/// Escape ended a drag and is still held down.
var escape_pressed: bool = false;

hwnd: ?win32.HWND = null,
shown: bool = false,
hovered: bool = false,
/// Screen position of the button press.
press: ?win32.POINT = null,
dragging: bool = false,
target_hwnd: ?win32.HWND = null,

const Edge = enum { left, right, up, down };
const Drop = struct { target: *Surface, edge: Edge, rect: win32.RECT };

pub fn deinit(self: *PaneDragHandle) void {
    self.hide();
    const hwnd = self.hwnd orelse return;
    self.hwnd = null;
    _ = win32.SetWindowLongPtrW(hwnd, win32.GWLP_USERDATA, 0);
    if (win32.DestroyWindow(hwnd) == 0) {
        log.warn("DestroyWindow(drag handle) failed: err={d}", .{@backingInt(win32.GetLastError())});
    }
}

/// Also ends a drag that started here.
pub fn hide(self: *PaneDragHandle) void {
    self.endDrag();
    if (!self.shown) return;
    self.shown = false;
    self.hovered = false;
    if (self.hwnd) |hwnd| {
        _ = win32.KillTimer(hwnd, pointer_timer);
        _ = win32.ShowWindow(hwnd, win32.SW_HIDE);
    }
}

/// The visible pane moved, changed its size or got another configuration.
pub fn layout(surface: *Surface) void {
    const self = &surface.drag_handle;
    if (wanted(surface)) self.place(surface) else self.hide();
}

/// The pointer moved over the pane or left it.
pub fn pointerChanged(surface: *Surface) void {
    const self = &surface.drag_handle;
    if (self.press != null) return;
    if (!wanted(surface)) return self.hide();
    if (!self.shown) self.place(surface);
}

fn wanted(surface: *Surface) bool {
    const app = surface.rtApp();
    const window = app.windowForSurface(surface) orelse return false;
    if (window.tabForSurface(surface) != window.active_tab) return false;
    return switch (app.config.@"drag-handle") {
        .never => false,
        .always => true,
        .auto => window.activeSurfaceCount() > 1 and
            !window.activeTabIsZoomed() and
            (surface.drag_handle.press != null or pointerNear(surface, window)),
    };
}

/// Over the handle, or in the top fifth of the pane as on macOS.
fn pointerNear(surface: *Surface, window: *const Window) bool {
    var point: win32.POINT = undefined;
    if (win32.GetCursorPos(&point) == 0) return false;
    const hit = win32.WindowFromPoint(point) orelse return false;
    if (hit == surface.drag_handle.hwnd) return true;
    if (hit != surface.hwnd or
        !surface.mouse_visible or
        surface.mouse_buttons_down != 0 or
        window.split_divider_hover != null or
        window.split_divider_drag != null) return false;
    var pane: win32.RECT = undefined;
    if (win32.GetWindowRect(surface.hwnd, &pane) == 0) return false;
    const reach = @max(
        OverlayLabel.scaled(handle_height, windowDpi(surface)),
        @divTrunc(pane.bottom - pane.top, 5),
    );
    return point.y < pane.top + reach;
}

fn windowDpi(surface: *const Surface) u32 {
    return @max(96, win32.GetDpiForWindow(surface.windowHwnd()));
}

fn place(self: *PaneDragHandle, surface: *Surface) void {
    var pane: win32.RECT = undefined;
    if (win32.GetWindowRect(surface.hwnd, &pane) == 0) return self.hide();
    const dpi = windowDpi(surface);
    const width = @min(pane.right - pane.left, OverlayLabel.scaled(handle_width, dpi));
    const height = @min(pane.bottom - pane.top, OverlayLabel.scaled(handle_height, dpi));
    if (width <= 0 or height <= 0) return self.hide();

    const hwnd = self.hwnd orelse hwnd: {
        const created = create(
            handle_class,
            .{ .LAYERED = 1, .NOACTIVATE = 1, .TOOLWINDOW = 1 },
            surface.windowHwnd(),
        ) catch |err| {
            log.warn("failed to create the drag handle: {}", .{err});
            return;
        };
        self.hwnd = created;
        _ = win32.SetWindowLongPtrW(created, win32.GWLP_USERDATA, @bitCast(@intFromPtr(surface)));
        break :hwnd created;
    };
    self.updateAlpha(surface);
    // Keep the order: showing the handle must not raise a background window.
    if (win32.SetWindowPos(
        hwnd,
        null,
        pane.left + @divTrunc(pane.right - pane.left - width, 2),
        pane.top,
        width,
        height,
        .{ .NOZORDER = 1, .NOACTIVATE = 1, .SHOWWINDOW = 1 },
    ) == 0) {
        log.warn("SetWindowPos(drag handle) failed: err={d}", .{@backingInt(win32.GetLastError())});
        return;
    }
    self.shown = true;
    if (surface.rtApp().config.@"drag-handle" == .auto) {
        _ = win32.SetTimer(hwnd, pointer_timer, pointer_interval_ms, null);
    } else {
        _ = win32.KillTimer(hwnd, pointer_timer);
    }
}

fn updateAlpha(self: *const PaneDragHandle, surface: *Surface) void {
    const strong = self.hovered or self.press != null or surface.rtApp().high_contrast;
    _ = win32.SetLayeredWindowAttributes(self.hwnd, 0, if (strong) 255 else 150, .{ .ALPHA = 1 });
    _ = win32.InvalidateRect(self.hwnd, null, win32.TRUE);
}

fn setHovered(self: *PaneDragHandle, surface: *Surface, value: bool) void {
    if (self.hovered == value) return;
    self.hovered = value;
    self.updateAlpha(surface);
}

/// Called before TranslateMessage: Escape cancels a drag and does not reach
/// the terminal.
pub fn filterMessage(msg: *const win32.MSG) bool {
    if (msg.wParam != @backingInt(win32.VK_ESCAPE)) return false;
    if (msg.message == win32.WM_KEYUP) {
        defer escape_pressed = false;
        return escape_pressed;
    }
    if (msg.message != win32.WM_KEYDOWN) return false;
    // Holding the key repeats the message.
    if (escape_pressed) return true;
    const surface = active orelse return false;
    escape_pressed = true;
    surface.drag_handle.endDrag();
    pointerChanged(surface);
    return true;
}

/// Where the pointer was at a button message. A quick drag has moved it on by
/// the time the message is handled.
fn messagePoint(hwnd: win32.HWND, lparam: win32.LPARAM) win32.POINT {
    var point = Mouse.mouseClientPoint(lparam);
    _ = win32.ClientToScreen(hwnd, &point);
    return point;
}

fn beginPress(self: *PaneDragHandle, surface: *Surface, point: win32.POINT) void {
    if (QuickTerminal.allowsFocus(surface)) _ = win32.SetFocus(surface.hwnd);
    self.press = point;
    active = surface;
    _ = win32.SetCapture(self.hwnd);
    self.updateAlpha(surface);
}

fn endDrag(self: *PaneDragHandle) void {
    if (self.press == null) return;
    self.press = null;
    self.dragging = false;
    active = null;
    if (self.target_hwnd) |hwnd| _ = win32.DestroyWindow(hwnd);
    self.target_hwnd = null;
    // Sends WM_CAPTURECHANGED, which finds nothing left to end.
    if (win32.GetCapture() == self.hwnd) _ = win32.ReleaseCapture();
}

/// The pointer went far enough from the press to drag instead of click.
fn movedTo(self: *PaneDragHandle, point: win32.POINT) bool {
    if (self.dragging) return true;
    const start = self.press orelse return false;
    const dx: i32 = @intCast(@abs(point.x - start.x));
    const dy: i32 = @intCast(@abs(point.y - start.y));
    self.dragging = dx >= win32.GetSystemMetrics(win32.SM_CXDRAG) or
        dy >= win32.GetSystemMetrics(win32.SM_CYDRAG);
    return self.dragging;
}

fn drag(self: *PaneDragHandle, surface: *Surface) void {
    var point: win32.POINT = undefined;
    if (win32.GetCursorPos(&point) == 0) return;
    if (!self.movedTo(point)) return;
    const drop = dropAt(surface, point);
    _ = win32.SetCursor(win32.LoadCursorW(null, if (drop == null) win32.IDC_NO else win32.IDC_SIZEALL));
    self.markTarget(surface, drop);
}

fn release(self: *PaneDragHandle, surface: *Surface, point: win32.POINT) void {
    if (self.press == null) return;
    const drop = if (self.movedTo(point)) dropAt(surface, point) else null;
    self.endDrag();
    self.updateAlpha(surface);
    if (drop) |value| {
        const app = surface.rtApp();
        if (app.windowForSurface(surface)) |window| _ = WindowCommands.moveSplit(
            app,
            window,
            surface,
            value.target,
            switch (value.edge) {
                .left, .right => .horizontal,
                .up, .down => .vertical,
            },
            value.edge == .right or value.edge == .down,
        );
    }
    pointerChanged(surface);
}

/// The other visible pane of the tab under the point.
fn dropAt(surface: *Surface, point: win32.POINT) ?Drop {
    const window = surface.rtApp().windowForSurface(surface) orelse return null;
    // Another window can cover the pane.
    const hit = win32.WindowFromPoint(point) orelse return null;
    if (win32.GetAncestor(hit, win32.GA_ROOTOWNER) != window.hwnd) return null;
    for (window.active_tab.surfaces.items) |candidate| {
        if (candidate == surface or win32.IsWindowVisible(candidate.hwnd) == 0) continue;
        var rect: win32.RECT = undefined;
        if (win32.GetWindowRect(candidate.hwnd, &rect) == 0) continue;
        if (point.x < rect.left or point.x >= rect.right or
            point.y < rect.top or point.y >= rect.bottom) continue;
        return .{ .target = candidate, .edge = edgeAt(rect, point), .rect = rect };
    }
    return null;
}

/// The nearest edge relative to the size of the pane, as on GTK and macOS.
fn edgeAt(rect: win32.RECT, point: win32.POINT) Edge {
    const width: f64 = @floatFromInt(rect.right - rect.left);
    const height: f64 = @floatFromInt(rect.bottom - rect.top);
    const left = @as(f64, @floatFromInt(point.x - rect.left)) / width;
    const up = @as(f64, @floatFromInt(point.y - rect.top)) / height;
    const nearest = @min(left, 1 - left, up, 1 - up);
    if (nearest == left) return .left;
    if (nearest == 1 - left) return .right;
    if (nearest == up) return .up;
    return .down;
}

/// The half of the pane that the moved one will take.
fn dropRect(rect: win32.RECT, edge: Edge) win32.RECT {
    const x = rect.left + @divTrunc(rect.right - rect.left, 2);
    const y = rect.top + @divTrunc(rect.bottom - rect.top, 2);
    var result = rect;
    switch (edge) {
        .left => result.right = x,
        .right => result.left = x,
        .up => result.bottom = y,
        .down => result.top = y,
    }
    return result;
}

fn markTarget(self: *PaneDragHandle, surface: *Surface, drop: ?Drop) void {
    const value = drop orelse {
        if (self.target_hwnd) |hwnd| _ = win32.ShowWindow(hwnd, win32.SW_HIDE);
        return;
    };
    const hwnd = self.target_hwnd orelse hwnd: {
        const created = create(
            target_class,
            .{ .LAYERED = 1, .TRANSPARENT = 1, .NOACTIVATE = 1, .TOOLWINDOW = 1 },
            surface.windowHwnd(),
        ) catch |err| {
            log.warn("failed to create the drop target: {}", .{err});
            return;
        };
        _ = win32.SetLayeredWindowAttributes(created, 0, 100, .{ .ALPHA = 1 });
        self.target_hwnd = created;
        break :hwnd created;
    };
    const rect = dropRect(value.rect, value.edge);
    if (win32.SetWindowPos(
        hwnd,
        null,
        rect.left,
        rect.top,
        rect.right - rect.left,
        rect.bottom - rect.top,
        .{ .NOZORDER = 1, .NOACTIVATE = 1, .SHOWWINDOW = 1 },
    ) == 0) {
        log.warn("SetWindowPos(drop target) failed: err={d}", .{@backingInt(win32.GetLastError())});
    }
}

fn create(class: [*:0]const u16, ex_style: win32.WINDOW_EX_STYLE, owner: win32.HWND) !win32.HWND {
    try registerClasses();
    const style: win32.WINDOW_STYLE = @bitCast(@as(u32, @bitCast(win32.WS_POPUP)));
    return win32.CreateWindowExW(
        ex_style,
        class,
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
    ) orelse error.CreateWindowFailed;
}

fn registerClasses() !void {
    if (classes_registered) return;
    var wc: win32.WNDCLASSEXW = .{
        .cbSize = @sizeOf(win32.WNDCLASSEXW),
        .style = .{ .HREDRAW = 1, .VREDRAW = 1 },
        .lpfnWndProc = handleProc,
        .cbClsExtra = 0,
        .cbWndExtra = 0,
        .hInstance = win32.GetModuleHandleW(null),
        .hIcon = null,
        .hCursor = win32.LoadCursorW(null, win32.IDC_SIZEALL),
        .hbrBackground = null,
        .lpszMenuName = null,
        .lpszClassName = handle_class,
        .hIconSm = null,
    };
    if (win32.RegisterClassExW(&wc) == 0) return error.RegisterClassFailed;
    wc.lpfnWndProc = targetProc;
    wc.lpszClassName = target_class;
    if (win32.RegisterClassExW(&wc) == 0) return error.RegisterClassFailed;
    classes_registered = true;
}

fn surfaceFor(hwnd: win32.HWND) ?*Surface {
    const value = win32.GetWindowLongPtrW(hwnd, win32.GWLP_USERDATA);
    if (value == 0) return null;
    return @ptrFromInt(@as(usize, @bitCast(value)));
}

fn handleProc(
    hwnd: win32.HWND,
    msg: u32,
    wparam: win32.WPARAM,
    lparam: win32.LPARAM,
) callconv(.winapi) win32.LRESULT {
    const surface = surfaceFor(hwnd) orelse return win32.DefWindowProcW(hwnd, msg, wparam, lparam);
    const self = &surface.drag_handle;
    switch (msg) {
        win32.WM_ERASEBKGND => return 1,
        win32.WM_PAINT => {
            var ps: win32.PAINTSTRUCT = std.mem.zeroes(win32.PAINTSTRUCT);
            const hdc = win32.BeginPaint(hwnd, &ps) orelse return 0;
            defer _ = win32.EndPaint(hwnd, &ps);
            paint(surface, hwnd, hdc);
            return 0;
        },
        win32.WM_TIMER => pointerChanged(surface),
        win32.WM_LBUTTONDOWN => self.beginPress(surface, messagePoint(hwnd, lparam)),
        win32.WM_LBUTTONUP => self.release(surface, messagePoint(hwnd, lparam)),
        win32.WM_CAPTURECHANGED => {
            self.endDrag();
            self.updateAlpha(surface);
        },
        win32.WM_MOUSEMOVE => if (self.press != null) self.drag(surface) else {
            var event: win32.TRACKMOUSEEVENT = .{
                .cbSize = @sizeOf(win32.TRACKMOUSEEVENT),
                .dwFlags = win32.TME_LEAVE,
                .hwndTrack = hwnd,
                .dwHoverTime = 0,
            };
            _ = win32.TrackMouseEvent(&event);
            self.setHovered(surface, true);
        },
        win32.WM_MOUSELEAVE => {
            self.setHovered(surface, false);
            pointerChanged(surface);
        },
        win32.WM_MOUSEWHEEL, win32.WM_MOUSEHWHEEL => return win32.SendMessageW(surface.hwnd, msg, wparam, lparam),
        else => return win32.DefWindowProcW(hwnd, msg, wparam, lparam),
    }
    return 0;
}

/// Three dots on the terminal background.
fn paint(surface: *Surface, hwnd: win32.HWND, hdc: win32.HDC) void {
    var client: win32.RECT = undefined;
    if (win32.GetClientRect(hwnd, &client) == 0) return;
    const app = surface.rtApp();
    const background, const foreground = if (app.high_contrast) .{
        win32.GetSysColor(win32.COLOR_WINDOW),
        win32.GetSysColor(win32.COLOR_WINDOWTEXT),
    } else .{ colorRef(app.config.background), colorRef(app.config.foreground) };
    fill(hdc, client, background);

    const dot = OverlayLabel.scaled(3, windowDpi(surface));
    const x = @divTrunc(client.right - dot, 2);
    const y = @divTrunc(client.bottom - dot, 2);
    for ([_]i32{ -2, 0, 2 }) |step| {
        const left = x + step * dot;
        fill(hdc, .{ .left = left, .top = y, .right = left + dot, .bottom = y + dot }, foreground);
    }
}

fn colorRef(color: anytype) u32 {
    return @as(u32, color.r) | (@as(u32, color.g) << 8) | (@as(u32, color.b) << 16);
}

fn fill(hdc: win32.HDC, rect: win32.RECT, color: u32) void {
    const brush = win32.CreateSolidBrush(color) orelse return;
    defer _ = win32.DeleteObject(brush);
    _ = win32.FillRect(hdc, &rect, brush);
}

fn targetProc(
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
            var client: win32.RECT = undefined;
            if (win32.GetClientRect(hwnd, &client) != 0) {
                fill(hdc, client, win32.GetSysColor(win32.COLOR_HIGHLIGHT));
            }
            return 0;
        },
        else => return win32.DefWindowProcW(hwnd, msg, wparam, lparam),
    }
}

test "Win32 pane drop edge and marked half" {
    const testing = std.testing;
    const pane: win32.RECT = .{ .left = -200, .top = 100, .right = 200, .bottom = 200 };
    const cases = .{
        .{ -190, 150, Edge.left, win32.RECT{ .left = -200, .top = 100, .right = 0, .bottom = 200 } },
        .{ 190, 150, Edge.right, win32.RECT{ .left = 0, .top = 100, .right = 200, .bottom = 200 } },
        .{ 0, 110, Edge.up, win32.RECT{ .left = -200, .top = 100, .right = 200, .bottom = 150 } },
        .{ 0, 190, Edge.down, win32.RECT{ .left = -200, .top = 150, .right = 200, .bottom = 200 } },
        // 30 pixels from the left are nearer than 10 from the top, relative
        // to the size.
        .{ -170, 110, Edge.left, win32.RECT{ .left = -200, .top = 100, .right = 0, .bottom = 200 } },
    };
    inline for (cases) |case| {
        const edge = edgeAt(pane, .{ .x = case[0], .y = case[1] });
        try testing.expectEqual(case[2], edge);
        try testing.expectEqual(case[3], dropRect(pane, edge));
    }
}
