using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

using CrestCore.Application;

namespace CrestCore.Native;

public static unsafe partial class Exports {
    #region Actions - Filter downloads

    [UnmanagedCallersOnly(EntryPoint = "crest_host_enable_filter_downloads_v1", CallConvs = [typeof(CallConvCdecl)])]
    public static int HostEnableFilterDownloads(ulong app, int protectsScriptlets) {
        try {
            if (!Apps.TryGetValue(app, out var crest)) return CoreStatus.InvalidHandle;
            crest.Filters.EnableNativeDownloads(protectsScriptlets != 0);
            return CoreStatus.Ok;
        } catch {
            return CoreStatus.InternalError;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "crest_host_due_filter_downloads_v1", CallConvs = [typeof(CallConvCdecl)])]
    public static int HostDueFilterDownloads(ulong app, CrestBuffer* output) {
        if (output == null) return CoreStatus.InvalidArgument;
        *output = default;
        try {
            if (!Apps.TryGetValue(app, out var crest)) return CoreStatus.InvalidHandle;
            var downloads = crest.Filters.DueNative();
            var writer = new WireWriter();
            writer.WriteCount(downloads.Count);
            foreach (var download in downloads) {
                writer.WriteGuid(download.Id);
                writer.WriteString(download.Url);
                writer.WriteString(download.EntityTag ?? "");
                writer.WriteString(download.LastModified ?? "");
            }
            *output = Allocate(writer.WrittenSpan);
            return CoreStatus.Ok;
        } catch {
            return CoreStatus.InternalError;
        }
    }

    [UnmanagedCallersOnly(EntryPoint = "crest_host_finish_filter_download_v1", CallConvs = [typeof(CallConvCdecl)])]
    public static int HostFinishFilterDownload(ulong app, byte* input, nuint length, CrestBuffer* output) =>
        Call(app, input, length, output, _ => FilterLibrary.MaximumListBytes + 256 * 1024, (crest, reader, writer) => {
            var id = reader.ReadGuid();
            var address = reader.ReadString();
            var outcome = (FilterDownloadOutcome)reader.ReadEnum(4);
            var text = reader.ReadString();
            var entityTag = reader.ReadString();
            var lastModified = reader.ReadString();
            reader.EnsureEnd();
            var filters = crest.Filters;
            WriteChanges(writer, crest.ChangeFilters(() => outcome switch {
                FilterDownloadOutcome.Fetched => filters.Fetched(id, text,
                    entityTag.Length == 0 ? null : entityTag, lastModified.Length == 0 ? null : lastModified, address),
                FilterDownloadOutcome.NotModified => filters.NotModified(id, address) || filters.Failed(id, address),
                FilterDownloadOutcome.TooLarge => filters.TooLarge(id, address),
                _ => filters.Failed(id, address)
            }));
        });

    private enum FilterDownloadOutcome { Failed, Fetched, NotModified, TooLarge }

    #endregion
}
