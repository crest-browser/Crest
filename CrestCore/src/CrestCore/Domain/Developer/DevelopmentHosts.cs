using CrestCore.Contracts;

namespace CrestCore.Domain;

/// The sites a person names as their own development work, beside the
/// addresses that are local by themselves. Each is a host without its scheme
/// or port. A name stands for its subdomains too, so `dev.example.com` covers
/// `feature.dev.example.com` on any port; an IPv4 address stands for itself.
/// No listed host covers another: naming a site takes the ones under it off.
public sealed class DevelopmentHosts {
    #region Static Variables

    public const int MaximumHosts = 256;

    public static DevelopmentHosts Empty { get; } = new([]);

    #endregion

    #region Variables

    /// Every host, lowercase and in ordinal order.
    public IReadOnlyList<string> Hosts { get; }

    #endregion

    #region Constructors

    private DevelopmentHosts(SortedSet<string> hosts) {
        Hosts = [.. hosts];
    }

    #endregion

    #region Actions - Hosts

    /// The hosts among `stored` that still read as one, without repeats or
    /// a host another one covers.
    public static DevelopmentHosts Restore(IEnumerable<string>? stored) {
        var hosts = Empty;
        foreach (string text in stored ?? []) hosts = hosts.Setting(text, isListed: true) ?? hosts;
        return hosts;
    }

    /// The host `text` names, typed as a host or as an address: a dotted DNS
    /// name or IPv4 address. Null for anything else, a single-label name
    /// included, which is local by itself.
    public static string? Host(string? text) {
        string trimmed = (text ?? "").Trim();
        if (trimmed.Length == 0) return null;
        if (!trimmed.Contains("://", StringComparison.Ordinal)) trimmed = "https://" + trimmed;
        if (!Uri.TryCreate(trimmed, UriKind.Absolute, out var address)) return null;
        if (address.HostNameType is not (UriHostNameType.Dns or UriHostNameType.IPv4)) return null;
        string host;
        try {
            host = address.IdnHost.Trim('.').ToLowerInvariant();
        } catch (UriFormatException) {
            // A host with a character IDNA refuses, such as a zero-width joiner, parses but has no IDNA form.
            return null;
        }
        return host.Contains('.') && host.Length <= SiteOrigin.MaximumDnsHostLength ? host : null;
    }

    /// The listed host that covers `host`: itself or a parent domain of it.
    public string? Covering(string? host) {
        if (Hosts.Count == 0 || Host(host) is not { } named) return null;
        return Hosts.FirstOrDefault(listed => Covers(listed, named));
    }

    /// The hosts with `host` listed or not, or null when it names no host or
    /// the list is full. Listing a host one already covers changes nothing,
    /// and listing one takes off the hosts under it.
    public DevelopmentHosts? Setting(string? host, bool isListed) {
        if (Host(host) is not { } named) return null;
        if (isListed && Covering(named) is not null) return this;
        var hosts = new SortedSet<string>(Hosts, StringComparer.Ordinal);
        if (isListed) {
            hosts.RemoveWhere(listed => Covers(named, listed));
            if (hosts.Count == MaximumHosts) return null;
            hosts.Add(named);
        } else {
            hosts.Remove(named);
        }
        return hosts.Count == 0 ? Empty : new(hosts);
    }

    /// Whether `listed` is `host` or, being a name, a parent domain of it.
    private static bool Covers(string listed, string host) => host == listed
        || Uri.CheckHostName(listed) == UriHostNameType.Dns && host.EndsWith("." + listed, StringComparison.Ordinal);

    #endregion
}
