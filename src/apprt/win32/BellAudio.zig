//! Plays `bell-audio-path` with the Media Foundation media engine, which
//! decodes and plays on its own threads. One engine is kept and replayed.
//!
//! Media Foundation is absent from the N editions of Windows until the Media
//! Feature Pack is installed, so its library is loaded on the first bell and
//! not when the application starts.

const BellAudio = @This();

const std = @import("std");
const win32 = @import("win32").everything;
const Path = @import("../../config.zig").Config.Path;

const log = std.log.scoped(.win32_bell);

const Library = struct {
    MFStartup: *const @TypeOf(win32.MFStartup),
    MFShutdown: *const @TypeOf(win32.MFShutdown),
    MFCreateAttributes: *const @TypeOf(win32.MFCreateAttributes),
};

library: ?Library = null,
/// Set after a failure that a later bell cannot repair.
unavailable: bool = false,
engine: ?*win32.IMFMediaEngine = null,
/// The file the engine has as its source.
source: ?[:0]u8 = null,
/// A missing file is reported once, not on every bell.
missing_reported: bool = false,

pub fn play(self: *BellAudio, alloc: std.mem.Allocator, config_path: Path, volume: f64) void {
    if (self.unavailable) return;
    const path, const required = switch (config_path) {
        .optional => |path| .{ path, false },
        .required => |path| .{ path, true },
    };
    if (path.len == 0) return;
    self.playFile(alloc, path, volume) catch |err| switch (err) {
        error.FileNotFound => {
            if (required and !self.missing_reported) log.warn("bell-audio-path does not exist: {s}", .{path});
            self.missing_reported = true;
        },
        else => log.warn("failed to play the bell sound {s}: {}", .{ path, err }),
    };
}

pub fn deinit(self: *BellAudio, alloc: std.mem.Allocator) void {
    if (self.engine) |engine| {
        _ = engine.Shutdown();
        _ = engine.IUnknown.Release();
    }
    if (self.library) |library| _ = library.MFShutdown();
    if (self.source) |source| alloc.free(source);
    self.* = .{};
}

fn playFile(self: *BellAudio, alloc: std.mem.Allocator, path: [:0]const u8, volume: f64) !void {
    const wide = try std.unicode.utf8ToUtf16LeAllocZ(alloc, path);
    defer alloc.free(wide);
    if (win32.GetFileAttributesW(wide) == win32.INVALID_FILE_ATTRIBUTES) return error.FileNotFound;
    self.missing_reported = false;

    const engine = self.engine orelse engine: {
        const created = self.createEngine() catch |err| {
            self.unavailable = true;
            return err;
        };
        self.engine = created;
        break :engine created;
    };

    // A source that failed is loaded again: the file can have been replaced.
    const failed = notify.failed.swap(false, .acq_rel);
    const same = if (self.source) |source| std.mem.eql(u8, source, path) else false;
    if (!same or failed) {
        const copy = try alloc.dupeSentinel(u8, path, 0);
        errdefer alloc.free(copy);
        const url = win32.SysAllocString(wide.ptr) orelse return error.OutOfMemory;
        defer win32.SysFreeString(url);
        if (self.source) |source| alloc.free(source);
        self.source = null;
        try check("SetSource", engine.SetSource(url));
        self.source = copy;
    } else {
        // Like GTK, a bell during the previous one starts the sound again.
        try check("SetCurrentTime", engine.SetCurrentTime(0));
    }
    try check("SetVolume", engine.SetVolume(std.math.clamp(volume, 0.0, 1.0)));
    try check("Play", engine.Play());
}

fn createEngine(self: *BellAudio) !*win32.IMFMediaEngine {
    if (self.library == null) {
        const library = try loadLibrary();
        try check("MFStartup", library.MFStartup(
            (win32.MF_SDK_VERSION << 16) | win32.MF_API_VERSION,
            win32.MFSTARTUP_LITE,
        ));
        self.library = library;
    }

    var object: ?*anyopaque = null;
    try check("CoCreateInstance", win32.CoCreateInstance(
        &win32.CLSID_MFMediaEngineClassFactory,
        null,
        .{ .INPROC_SERVER = 1 },
        win32.IID_IMFMediaEngineClassFactory,
        @ptrCast(&object),
    ));
    const factory: *win32.IMFMediaEngineClassFactory = @ptrCast(@alignCast(object orelse return error.MediaFoundation));
    defer _ = factory.IUnknown.Release();

    var attributes: ?*win32.IMFAttributes = null;
    try check("MFCreateAttributes", self.library.?.MFCreateAttributes(&attributes, 1));
    defer _ = attributes.?.IUnknown.Release();
    try check("SetUnknown", attributes.?.SetUnknown(&win32.MF_MEDIA_ENGINE_CALLBACK, &notify.interface.IUnknown));

    var engine: ?*win32.IMFMediaEngine = null;
    try check("CreateInstance", factory.CreateInstance(
        @bitCast(@backingInt(win32.MF_MEDIA_ENGINE_AUDIOONLY)),
        attributes,
        &engine,
    ));
    return engine orelse error.MediaFoundation;
}

fn loadLibrary() !Library {
    // LOAD_LIBRARY_SEARCH_SYSTEM32: never a file of the working directory.
    const module = win32.LoadLibraryExW(
        win32.L("mfplat.dll"),
        null,
        @bitCast(@as(u32, 0x00000800)),
    ) orelse return error.MediaFoundationNotInstalled;
    var library: Library = undefined;
    inline for (@typeInfo(Library).@"struct".field_names) |name| {
        const proc = win32.GetProcAddress(module, name) orelse return error.MediaFoundation;
        @field(library, name) = @ptrCast(proc);
    }
    return library;
}

fn check(name: []const u8, hr: win32.HRESULT) !void {
    if (hr >= 0) return;
    log.warn("{s} failed: HRESULT=0x{x}", .{ name, @as(u32, @bitCast(hr)) });
    return error.MediaFoundation;
}

/// Receives engine events on threads of Media Foundation. It lives as long as
/// the process, so it does not count references.
const Notify = struct {
    interface: win32.IMFMediaEngineNotify = .{ .vtable = &vtable },
    failed: std.atomic.Value(bool) = .init(false),

    const vtable: win32.IMFMediaEngineNotify.VTable = .{
        .base = .{
            .QueryInterface = queryInterface,
            .AddRef = addRef,
            .Release = release,
        },
        .EventNotify = eventNotify,
    };

    fn queryInterface(
        value: *const win32.IUnknown,
        iid: *const win32.Guid,
        output: **anyopaque,
    ) callconv(.winapi) win32.HRESULT {
        const result: *?*anyopaque = @ptrCast(output);
        const known = std.mem.eql(u8, std.mem.asBytes(iid), std.mem.asBytes(win32.IID_IUnknown)) or
            std.mem.eql(u8, std.mem.asBytes(iid), std.mem.asBytes(win32.IID_IMFMediaEngineNotify));
        result.* = if (known) @ptrCast(@constCast(value)) else null;
        return if (known) win32.S_OK else win32.E_NOINTERFACE;
    }

    fn addRef(_: *const win32.IUnknown) callconv(.winapi) u32 {
        return 2;
    }

    fn release(_: *const win32.IUnknown) callconv(.winapi) u32 {
        return 1;
    }

    fn eventNotify(
        _: *const win32.IMFMediaEngineNotify,
        event: u32,
        param1: usize,
        param2: u32,
    ) callconv(.winapi) win32.HRESULT {
        if (event == @backingInt(win32.MF_MEDIA_ENGINE_EVENT_ERROR)) {
            notify.failed.store(true, .release);
            log.warn("the bell sound cannot be played: error={d} HRESULT=0x{x}", .{ param1, param2 });
        } else if (event == @backingInt(win32.MF_MEDIA_ENGINE_EVENT.PLAYING)) {
            log.debug("bell sound playing", .{});
        }
        return win32.S_OK;
    }
};

var notify: Notify = .{};

test "Win32 bell sound ignores a missing file" {
    const testing = std.testing;
    var audio: BellAudio = .{};
    defer audio.deinit(testing.allocator);
    audio.play(testing.allocator, .{ .optional = "C:\\ghostty-no-such-bell.wav" }, 0.5);
    try testing.expect(audio.missing_reported);
    try testing.expect(audio.engine == null and !audio.unavailable);
}
