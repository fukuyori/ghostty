//! Reports the loss of a D3D11 device at once.
//!
//! The renderer notices a lost device when it presents. A window without
//! focus or output presents nothing, so after a GPU reset it stayed empty
//! until the pointer moved over it.

const DeviceLossWatch = @This();

const win32 = @import("win32").everything;

const log = @import("std").log.scoped(.win32);

/// Posted to the surface window from a thread pool thread.
pub const WM_DEVICE_LOST = win32.WM_USER + 7;

device: *win32.ID3D11Device4,
event: win32.HANDLE,
wait: win32.HANDLE,
cookie: u32,

/// Null when Windows offers no notification; presenting still finds the loss.
pub fn init(hwnd: win32.HWND, base: *win32.ID3D11Device) ?DeviceLossWatch {
    var raw: *anyopaque = undefined;
    if (!win32.SUCCEEDED(base.IUnknown.QueryInterface(win32.IID_ID3D11Device4, &raw))) {
        log.info("this D3D11 device does not report its loss", .{});
        return null;
    }
    const device: *win32.ID3D11Device4 = @ptrCast(@alignCast(raw));

    const event = win32.CreateEventW(null, win32.TRUE, win32.FALSE, null) orelse {
        log.warn("CreateEventW(device loss) failed: err={d}", .{@backingInt(win32.GetLastError())});
        _ = device.IUnknown.Release();
        return null;
    };
    var wait: ?win32.HANDLE = null;
    if (win32.RegisterWaitForSingleObject(
        &wait,
        event,
        signaled,
        hwnd,
        win32.INFINITE,
        .{ .EXECUTEONLYONCE = 1 },
    ) == 0) {
        log.warn("RegisterWaitForSingleObject failed: err={d}", .{@backingInt(win32.GetLastError())});
        _ = win32.CloseHandle(event);
        _ = device.IUnknown.Release();
        return null;
    }
    var cookie: u32 = 0;
    const result = device.RegisterDeviceRemovedEvent(event, &cookie);
    if (!win32.SUCCEEDED(result)) {
        log.warn("RegisterDeviceRemovedEvent failed: hresult=0x{x}", .{@as(u32, @bitCast(result))});
        _ = win32.UnregisterWaitEx(wait, win32.INVALID_HANDLE_VALUE);
        _ = win32.CloseHandle(event);
        _ = device.IUnknown.Release();
        return null;
    }
    return .{ .device = device, .event = event, .wait = wait.?, .cookie = cookie };
}

pub fn deinit(self: *DeviceLossWatch) void {
    self.device.UnregisterDeviceRemoved(self.cookie);
    // Waits for a running callback, which only posts a message.
    _ = win32.UnregisterWaitEx(self.wait, win32.INVALID_HANDLE_VALUE);
    _ = win32.CloseHandle(self.event);
    _ = self.device.IUnknown.Release();
    self.* = undefined;
}

fn signaled(context: ?*anyopaque, _: win32.BOOLEAN) callconv(.winapi) void {
    _ = win32.PostMessageW(@ptrCast(context), WM_DEVICE_LOST, 0, 0);
}
