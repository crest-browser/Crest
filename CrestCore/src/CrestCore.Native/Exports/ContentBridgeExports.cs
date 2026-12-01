using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;

using CrestCore.Application;
using CrestCore.Contracts;

namespace CrestCore.Native;

public static unsafe partial class Exports {
    #region Actions - Content bridges

    /// Supplies the embedded bridge to the native host with its testing hooks disabled.
    [UnmanagedCallersOnly(EntryPoint = "crest_host_bridge_source_v1", CallConvs = [typeof(CallConvCdecl)])]
    public static int HostBridgeSource(byte* name, nuint length, CrestBuffer* output) {
        if (output == null) return CoreStatus.InvalidArgument;
        *output = default;
        if (name == null || length is 0 or > 64) return CoreStatus.InvalidArgument;
        try {
            var sourceName = Encoding.UTF8.GetString(new ReadOnlySpan<byte>(name, (int)length));
            if (sourceName == "desktop_reader") {
                *output = Allocate(Encoding.UTF8.GetBytes(ReaderModeBridge.HostSource()));
                return CoreStatus.Ok;
            }
            var bridge = ContentBridge.Named(sourceName);
            if (bridge is null) return CoreStatus.InvalidArgument;
            *output = Allocate(Encoding.UTF8.GetBytes(bridge.Script(includeTestingHooks: false).Source));
            return CoreStatus.Ok;
        } catch {
            return CoreStatus.InternalError;
        }
    }

    #endregion
}
