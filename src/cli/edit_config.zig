const std = @import("std");
const builtin = @import("builtin");
const assert = @import("../quirks.zig").inlineAssert;
const args = @import("args.zig");
const Allocator = std.mem.Allocator;
const Action = @import("ghostty.zig").Action;
const brand = @import("../brand.zig");
const configpkg = @import("../config.zig");
const internal_os = @import("../os/main.zig");
const Config = configpkg.Config;
const global = @import("../global.zig");

pub const Options = struct {
    pub fn deinit(self: Options) void {
        _ = self;
    }

    /// Enables `-h` and `--help` to work.
    pub fn help(self: Options) !void {
        _ = self;
        return Action.help_error;
    }
};

/// The `edit-config` command opens the Ghostty configuration file in the
/// editor specified by the `$VISUAL` or `$EDITOR` environment variables.
///
/// IMPORTANT: This command will not reload the configuration after
/// editing. You will need to manually reload the configuration using the
/// application menu, configured keybind, or by restarting Ghostty. We
/// plan to auto-reload in the future, but Ghostty isn't capable of
/// this yet.
///
/// The filepath opened is the default user-specific configuration
/// file, which is typically located at `$XDG_CONFIG_HOME/ghostty/config.ghostty`.
/// On macOS, this may also be located at
/// `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty`.
/// On macOS, whichever path exists and is non-empty will be prioritized,
/// prioritizing the Application Support directory if neither are
/// non-empty.
///
/// This command prefers the `$VISUAL` environment variable over `$EDITOR`,
/// if both are set. If neither are set, it will print an error
/// and exit.
///
/// The command waits for the editor and returns its exit code. On Windows,
/// `cmd` and PowerShell return to the prompt without waiting, and a terminal
/// editor opens in a console window of its own.
pub fn run(alloc: Allocator) !u8 {
    // Implementation note (by @mitchellh): I do proper memory cleanup
    // throughout this command, even though we plan on doing `exec`.
    // I do this out of good hygiene in case we ever change this to
    // not using `exec` anymore and because this command isn't performance
    // critical where setting up the defer cleanup is a problem.

    var buffer: [1024]u8 = undefined;
    var stderr_writer = std.Io.File.stderr().writerStreaming(global.io(), &buffer);
    const stderr = &stderr_writer.interface;

    var opts: Options = .{};
    defer opts.deinit();

    {
        var iter = try args.argsIterator(alloc, global.args());
        defer iter.deinit();
        try args.parse(Options, alloc, &opts, &iter);
    }

    const result = runInner(alloc, stderr);
    // Flushing *shouldn't* fail but...
    stderr.flush() catch {};
    return result;
}

fn runInner(alloc: Allocator, stderr: *std.Io.Writer) !u8 {
    // We require libc because we want to use std.c.environ for envp
    // and not have to build that ourselves. We can remove this
    // limitation later but Ghostty already heavily requires libc
    // so this is not a big deal.
    comptime assert(builtin.link_libc);

    // We load the configuration once because that will write our
    // default configuration files to disk. We don't use the config.
    var config = try Config.load(alloc);
    defer config.deinit();

    // Find the preferred path.
    const path = try configpkg.preferredDefaultFilePath(alloc);
    defer alloc.free(path);

    const command = internal_os.getConfigEditCommand(alloc, path, .{ .default_editor = .failure }) catch |err| {
        switch (err) {
            error.NoEditorConfigured => {
                try stderr.print(
                    \\The $EDITOR or $VISUAL environment variable is not set or is empty.
                    \\This environment variable is required to edit the {s} configuration
                    \\via this CLI command.
                    \\
                    \\Please set the environment variable to your preferred terminal
                    \\text editor and try again.
                    \\
                    \\If you prefer to edit the configuration file another way,
                    \\you can find the configuration file at the following path:
                    \\
                    \\
                ,
                    .{brand.display_name},
                );

                try printPath(stderr, path);
                return 1;
            },
            error.WriteFailed,
            error.OutOfMemory,
            => |e| return e,
        }
    };
    defer alloc.free(command);

    if (comptime builtin.target.os.tag == .windows) {
        return runWindows(alloc, command) catch |err| {
            try stderr.print(
                \\Failed to execute the editor ({t}).
                \\
                \\Command: {s}
                \\
            , .{ err, command });
            try stderr.writeAll("Path: ");
            try printPath(stderr, path);
            return 1;
        };
    }

    // Run/replace process (using execve)
    const argv = [_:null]?[*:0]const u8{
        "/bin/sh",
        "-c",
        command.ptr,
    };
    const envp = std.c.environ;
    const err = std.posix.errno(std.posix.system.execve(argv[0].?, &argv, envp));

    // If we reached this point then exec failed.
    try stderr.print(
        \\Failed to execute the editor (E{t}).
        \\
        \\This is usually due to the executable path not existing, invalid
        \\permissions, or the shell environment not being set up
        \\correctly.
        \\
        \\Command: {s}
        \\
    , .{
        err,
        command,
    });
    try stderr.writeAll("Path: ");
    try printPath(stderr, path);
    return 1;
}

/// Prints the path. Where it can be put in a file URL as it is, it is linked
/// with an OSC8 sequence.
fn printPath(stderr: *std.Io.Writer, path: []const u8) !void {
    if (comptime builtin.target.os.tag == .windows) {
        try stderr.print("{s}\n", .{path});
    } else {
        try stderr.print(
            "\x1b]8;;file://{s}\x1b\\{s}\x1b]8;;\x1b\\\n",
            .{ path, path },
        );
    }
}

/// Runs the editor, waits for it and returns its exit code.
///
/// The standard handles are not passed on. Our executable uses the GUI
/// subsystem and has no console, so a terminal editor gets a new console and
/// must use the handles of that console.
fn runWindows(alloc: Allocator, command: []const u8) !u8 {
    const windows = internal_os.windows;

    // CreateProcess only adds ".exe" to a name, but some editors are started
    // by a batch file, such as "code".
    const process = for ([_][]const u8{ "", ".cmd", ".bat" }) |ext| {
        const line = try withProgramExtension(alloc, command, ext);
        defer alloc.free(line);
        break spawnWindows(alloc, line) catch |err| switch (err) {
            error.FileNotFound => continue,
            else => |e| return e,
        };
    } else return error.FileNotFound;
    defer _ = windows.exp.kernel32.CloseHandle(process);

    if (windows.exp.kernel32.WaitForSingleObject(process, windows.INFINITE) != windows.WAIT_OBJECT_0) {
        return windows.unexpectedError(windows.GetLastError());
    }
    var code: windows.DWORD = undefined;
    if (windows.exp.kernel32.GetExitCodeProcess(process, &code) == windows.FALSE) {
        return windows.unexpectedError(windows.GetLastError());
    }
    // Exit codes are 32 bits on Windows. Never turn a failure into success.
    return std.math.cast(u8, code) orelse 1;
}

fn spawnWindows(alloc: Allocator, line: []const u8) !std.os.windows.HANDLE {
    const windows = internal_os.windows;
    const line_w = try std.unicode.utf8ToUtf16LeAllocZ(alloc, line);
    defer alloc.free(line_w);

    var startup = std.mem.zeroes(windows.STARTUPINFOW);
    startup.cb = @sizeOf(windows.STARTUPINFOW);
    var info: windows.PROCESS_INFORMATION = undefined;
    if (windows.exp.kernel32.CreateProcessW(
        null,
        line_w.ptr,
        null,
        null,
        windows.FALSE,
        0,
        null,
        null,
        &startup,
        &info,
    ) == windows.FALSE) return switch (windows.GetLastError()) {
        .FILE_NOT_FOUND, .PATH_NOT_FOUND => error.FileNotFound,
        .ACCESS_DENIED => error.AccessDenied,
        else => |e| windows.unexpectedError(e),
    };
    _ = windows.exp.kernel32.CloseHandle(info.hThread);
    return info.hProcess;
}

/// Adds an extension to the program, the first token of a command line.
fn withProgramExtension(
    alloc: Allocator,
    command: []const u8,
    ext: []const u8,
) Allocator.Error![]u8 {
    const quoted = command.len > 0 and command[0] == '"';
    const end = if (quoted)
        std.mem.findScalarPos(u8, command, 1, '"') orelse command.len
    else
        std.mem.findAny(u8, command, " \t") orelse command.len;
    return std.mem.concat(alloc, u8, &.{ command[0..end], ext, command[end..] });
}

test "withProgramExtension" {
    const testing = std.testing;
    const cases = [_][2][]const u8{
        .{ "code --wait \"C:\\a b\\c\"", "code.cmd --wait \"C:\\a b\\c\"" },
        .{ "\"C:\\a b\\code\" -w \"C:\\c\"", "\"C:\\a b\\code.cmd\" -w \"C:\\c\"" },
        .{ "code", "code.cmd" },
    };
    for (cases) |case| {
        const actual = try withProgramExtension(testing.allocator, case[0], ".cmd");
        defer testing.allocator.free(actual);
        try testing.expectEqualStrings(case[1], actual);
    }
}
