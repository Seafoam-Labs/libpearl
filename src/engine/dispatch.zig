//! Client side of the engine boundary (Tier 2-Z, decision (a)): the
//! pearl-themes module compiles engine files with `engine_impl = false`, so
//! stateful functions marshal through `pearl_themes_dispatch` into the core
//! shared library. Types and pure functions stay source-shared. Same-process
//! lockstep: GIO cancellable pointers cross as integer addresses.
const std = @import("std");

pub const Result = extern struct {
    code: c_int,
    json: ?[*:0]u8,
    msg: ?[*:0]u8,
};

pub const error_names = [_][]const u8{
    // Code 0 is success; this slot never crosses the boundary.
    "Success",
    "AnimatedThemeImage",
    "Cancelled",
    "CompleteRenderPaletteUnavailable",
    "Conflict",
    "CreateDirectoryFailed",
    "CustomStarshipConfigRequiresManualSetup",
    "DuplicateField",
    "DuplicateProfileOutput",
    "DuplicateRepositoryId",
    "DuplicateThemeAsset",
    "DuplicateThemeDefault",
    "DuplicateThemeId",
    "DuplicateThemeProfile",
    "DuplicateThemeRelease",
    "EmptyPalette",
    "EmptyRenderData",
    "EmptyStyle",
    "EmptyTheme",
    "ExpectedRejection",
    "FileTooLarge",
    "GeneratorCancelled",
    "GeneratorFailed",
    "GeneratorOutputTooLarge",
    "GithubTreeLimit",
    "HttpsRequired",
    "ImageRequired",
    "InsufficientContrast",
    "InvalidColor",
    "InvalidConfig",
    "InvalidDecimal",
    "InvalidDocument",
    "InvalidEnum",
    "InvalidFile",
    "InvalidGithubObject",
    "InvalidGithubPage",
    "InvalidGithubRepository",
    "InvalidGithubThemePath",
    "InvalidIconTheme",
    "InvalidInputAccepted",
    "InvalidPalette",
    "InvalidPaletteName",
    "InvalidProfile",
    "InvalidProfileLedger",
    "InvalidProfileOutput",
    "InvalidProfileOutputName",
    "InvalidProfileTemplate",
    "InvalidPublication",
    "InvalidPublicationIndexUrl",
    "InvalidQtPath",
    "InvalidQtRadius",
    "InvalidRange",
    "InvalidRenderData",
    "InvalidRepositoryUrl",
    "InvalidResponse",
    "InvalidStyleToken",
    "InvalidThemeAssetUrl",
    "InvalidThemeCss",
    "InvalidThemeCssColor",
    "InvalidThemeCssDimension",
    "InvalidThemeCssImport",
    "InvalidThemeDigest",
    "InvalidThemeId",
    "InvalidThemeImage",
    "InvalidThemeImageStyle",
    "InvalidThemeJournal",
    "InvalidThemePath",
    "InvalidThemeReceipt",
    "InvalidThemeRelease",
    "InvalidThemeSources",
    "InvalidThemeText",
    "InvalidThemeVariant",
    "InvalidThemeVersion",
    "InvalidType",
    "LookupFailed",
    "ManualProfileActivation",
    "MatugenUnavailable",
    "MissingField",
    "MissingPaletteApi",
    "MissingProfileApi",
    "MissingRenderDataApi",
    "MissingRenderRole",
    "MissingStyleApi",
    "MutableThemeRelease",
    "NetworkUnavailable",
    "OutOfMemory",
    "PaletteAlreadyExists",
    "PaletteFileMissing",
    "ProfileAdapterMismatch",
    "ProfileApplicationMismatch",
    "ProfileAssetMissing",
    "ProfileCatalogChanged",
    "ProfileCatalogLimit",
    "ProfileDestinationChanged",
    "ProfileDirectory",
    "ProfileLedgerLimit",
    "ProfileOwnershipConflict",
    "ProfileRestoreFailed",
    "ProfileReviewChanged",
    "ProfileReviewTooLarge",
    "ProfileSelectionRequired",
    "ProfileSnapshotCorrupt",
    "ProfileSnapshotLimit",
    "ProfileStagingFailed",
    "ProfileUnavailable",
    "ProfileWriterBusy",
    "ProfileWriterUnavailable",
    "PublicationAttributionRequired",
    "PublicationInputMissing",
    "PublicationMetadataRequired",
    "PublicationOutputExists",
    "QtDirectoryUnavailable",
    "ReadFailed",
    "RenderDataRequiresPalette",
    "RenderPaletteMismatch",
    "RepositoryIdentityMismatch",
    "RepositoryPageLimit",
    "ReservedThemeId",
    "ReservedThemeProfile",
    "SaveFailed",
    "ThemeArchive",
    "ThemeArchiveDuplicate",
    "ThemeArchiveLimit",
    "ThemeArchiveOutputRequired",
    "ThemeArchiveSpecialFile",
    "ThemeAssetDigestMismatch",
    "ThemeAssetMissing",
    "ThemeAssetStore",
    "ThemeAssetStoreLimit",
    "ThemeCatalogBytesLimit",
    "ThemeCatalogChanged",
    "ThemeCatalogLimit",
    "ThemeChangedDuringRead",
    "ThemeCssImportCycle",
    "ThemeCssImportDepth",
    "ThemeCssTooLarge",
    "ThemeDefaultProfileMissing",
    "ThemeDirectory",
    "ThemeDirectoryDepth",
    "ThemeDirectoryMissing",
    "ThemeDownloadDigestMismatch",
    "ThemeDownloadFailed",
    "ThemeDownloadLimit",
    "ThemeEdited",
    "ThemeEntryLimit",
    "ThemeFile",
    "ThemeFileLimit",
    "ThemeImageDimensions",
    "ThemeImageLimit",
    "ThemeImageSize",
    "ThemePublishFailed",
    "ThemeRead",
    "ThemeRecoveryConflict",
    "ThemeRemoveFailed",
    "ThemeRepositoryConflict",
    "ThemeRepositoryStorage",
    "ThemeRepositoryStorageLimit",
    "ThemeResourceInvalid",
    "ThemeSnapshotCorrupt",
    "ThemeSnapshotDirectory",
    "ThemeSnapshotLimit",
    "ThemeSpecialFile",
    "ThemeStagingFailed",
    "ThemeStoreDirectory",
    "ThemeStyleUnavailable",
    "ThemeUnavailable",
    "ThemeVariantUnavailable",
    "ThemeWriterBusy",
    "ThemeWriterUnavailable",
    "TooManyApplications",
    "UnknownApplicationAdapter",
    "UnknownField",
    "UnmanagedTheme",
    "Unsupported",
    "UnsupportedMaterialDefaults",
    "UnsupportedMatugenVersion",
    "UnsupportedPaletteApi",
    "UnsupportedPaletteCompiler",
    "UnsupportedProfileSchema",
    "UnsupportedRenderData",
    "UnsupportedRepositorySchema",
    "UnsupportedStyleApi",
    "UnsupportedThemeApi",
    "UnsupportedThemeCssProperty",
    "UnsupportedThemeSchema",
    "UnsupportedThemeSelector",
    "background",
    "border",
    "dark",
    "default",
    "light",
    "AbsolutePublicationPathRequired",
};

pub fn errIndex(err: anyerror) c_int {
    const n = @errorName(err);
    for (error_names[1..], 1..) |v, i| if (std.mem.eql(u8, n, v)) return @intCast(i);
    return -1;
}

pub fn codeError(rc: c_int) anyerror {
    inline for (error_names[1..], 1..) |v, i| {
        if (i == rc) return @field(anyerror, v);
    }
    return error.InvalidResponse;
}

extern fn pearl_themes_dispatch(op: [*:0]const u8, input: [*:0]const u8, out: *Result) callconv(.c) void;

/// Call an engine operation in the core; returns the parsed output JSON.
/// The returned parse is owned by `alloc`.
pub fn call(alloc: std.mem.Allocator, op: []const u8, input: anytype) anyerror!std.json.Parsed(std.json.Value) {
    const text = std.json.Stringify.valueAlloc(alloc, input, .{}) catch return error.InvalidDocument;
    defer alloc.free(text);
    const z = alloc.dupeSentinel(u8, text, 0) catch return error.InvalidDocument;
    defer alloc.free(z);
    const oz = alloc.dupeSentinel(u8, op, 0) catch return error.InvalidDocument;
    defer alloc.free(oz);
    var res: Result = .{ .code = 0, .json = null, .msg = null };
    pearl_themes_dispatch(oz, z, &res);
    if (res.msg) |m| std.heap.c_allocator.free(std.mem.span(m));
    if (res.code != 0) return codeError(res.code);
    const j = res.json orelse return error.InvalidResponse;
    const span = std.mem.span(j);
    defer std.heap.c_allocator.free(span);
    return std.json.parseFromSlice(std.json.Value, alloc, span, .{}) catch return error.InvalidResponse;
}

pub fn optPtr(s: ?[]const u8) ?[*]const u8 {
    return if (s) |x| x.ptr else null;
}
pub fn optLen(s: ?[]const u8) usize {
    return if (s) |x| x.len else 0;
}

pub fn cancelPtr(cancel: anytype) u64 {
    const p = cancel orelse return 0;
    return @intFromPtr(p);
}

pub fn ptrCancel(v: u64) ?*@import("gio2").Cancellable {
    if (v == 0) return null;
    return @ptrFromInt(@as(usize, @intCast(v)));
}

pub fn b64(alloc: std.mem.Allocator, bytes: []const u8) anyerror![]const u8 {
    const enc = std.base64.standard.Encoder;
    const buf = alloc.alloc(u8, enc.calcSize(bytes.len)) catch return error.InvalidDocument;
    return enc.encode(buf, bytes);
}

pub fn unb64(alloc: std.mem.Allocator, text: []const u8) anyerror![]const u8 {
    const dec = std.base64.standard.Decoder;
    const n = dec.calcSizeForSlice(text) catch return error.InvalidDocument;
    const buf = alloc.alloc(u8, n) catch return error.InvalidDocument;
    dec.decode(buf, text) catch return error.InvalidDocument;
    return buf;
}

test "error codes round-trip and never collide with success" {
    inline for (error_names[1..]) |name| {
        const rc = errIndex(@field(anyerror, name));
        try std.testing.expect(rc > 0);
        try std.testing.expectEqualStrings(name, @errorName(codeError(rc)));
    }
    try std.testing.expectEqual(error.AbsolutePublicationPathRequired, codeError(errIndex(error.AbsolutePublicationPathRequired)));
    try std.testing.expectEqual(error.InvalidResponse, codeError(0));
}

test "dispatch reports its own failures by name" {
    const impl = @import("dispatch_impl.zig");
    var out: Result = undefined;
    impl.handle("io.read", "not json", &out);
    defer if (out.msg) |m| std.heap.c_allocator.free(std.mem.span(m));
    try std.testing.expectEqual(error.InvalidDocument, codeError(out.code));
}
