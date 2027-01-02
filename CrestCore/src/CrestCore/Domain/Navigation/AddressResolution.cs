using CrestCore.Contracts;

namespace CrestCore.Domain;

#region Types

/// Internal pages use the selected engine. Source can open in another registered engine.
public readonly record struct NavigationCapabilities(bool CanOpenInternalPages, bool CanViewSource) {
    public static NavigationCapabilities All { get; } = new(true, true);
}

#endregion

/// What a typed or chosen address loads, and the rules every Space applies to
/// the addresses it holds. `HttpFallback` is the http address that loads
/// instead when `Url` is an https address Crest chose for a site typed without
/// a scheme and it can't be reached over https; an address typed with its
/// scheme, or one Crest holds, has none.
public sealed record AddressResolution(string Url, string? SearchQuery, string? HttpFallback = null) {
    #region Static Variables

    // Browser-owned URL spellings that are shared by address and tab rules.
    /// The longest text a person types that Crest reads as an address or a search.
    public const int MaximumTypedLength = 4_096;
    /// The longest address a Space holds.
    public const int MaximumUrlLength = 16_384;
    public const string ViewSourceScheme = "view-source";
    internal const string ViewSourcePrefix = ViewSourceScheme + ":";
    public const string AboutBlank = "about:blank";
    public const string ChromeScheme = "chrome";
    public const string CrestScheme = "crest";
    public const string ChromeExtensionScheme = "chrome-extension";
    public const string ChromePrefix = ChromeScheme + "://";
    public const string CrestPrefix = CrestScheme + "://";
    public const string ChromeExtensionPrefix = ChromeExtensionScheme + "://";

    /// The endings of names reserved for one device or one local network:
    /// loopback, multicast DNS, home networks and private use, testing, and
    /// the one home routers give their devices. No public certificate can name
    /// them.
    private static readonly string[] LocalNameEndings = [".localhost", ".local", ".home.arpa", ".internal", ".test", ".lan"];

    /// The words that narrow a search, which are not a user name before a password.
    private static readonly string[] SearchOperators = ["site:", "filetype:", "intitle:"];

    #endregion

    #region Actions - Navigation

    /// The address a page loads for what the person typed or chose in a Space
    /// that searches with `provider`, on an engine that shows internal pages
    /// or not: an address as it is, or a search with the provider. Throws
    /// `Rejected` with `UnsupportedAddress` when the input names nothing a
    /// page can load, as blank input does.
    public static string Loading(string input, SearchProvider provider, NavigationCapabilities capabilities) =>
        Typed(input, provider, capabilities).Url;

    /// What `input` loads, as `Loading` says, with the http address to load
    /// instead when it names a site without a scheme that https can't reach.
    public static AddressResolution Typed(string input, SearchProvider provider, NavigationCapabilities capabilities) {
        ArgumentNullException.ThrowIfNull(input);
        ArgumentNullException.ThrowIfNull(provider);
        // The empty document is an address on every engine, whatever its fragment.
        var value = input.Trim();
        if (value == AboutBlank || value.StartsWith(AboutBlank + "#", StringComparison.Ordinal))
            return new(value, null);
        AddressResolution? resolution;
        try {
            resolution = Resolve(input, provider, capabilities);
        } catch (Rejected refused) when (refused.Rejection is UnsupportedAddress) {
            throw new Rejected(new UnsupportedAddress(input));
        }
        if (resolution is null || !Uri.TryCreate(resolution.Url, UriKind.Absolute, out _))
            throw new Rejected(new UnsupportedAddress(input));
        return resolution;
    }

    /// The address a saved or pinned tab comes to belong to for what the
    /// person typed, read by the rules for typed text in a Space that
    /// searches with `provider`, and spelled as an engine reports the page
    /// there, so the tab is seen to be at it once it arrives. Throws
    /// `Rejected` with `UnsupportedAddress` for input that names no address
    /// a Space holds: blank input, a search, an internal page, or an address
    /// that carries a user name.
    public static string Saved(string input, SearchProvider provider) {
        var resolution = Typed(input, provider, capabilities: default);
        if (resolution.SearchQuery is not null) throw new Rejected(new UnsupportedAddress(input));
        ValidateUrl(resolution.Url);
        return AsReported(resolution.Url);
    }

    /// `url` as it is, when it is an absolute address an engine loads for
    /// Crest itself: a held address is never a search, so no rule for typed
    /// input applies. Null when it is not one, or names an internal page an
    /// engine that shows none can't load.
    public static string? Held(string url, NavigationCapabilities capabilities) {
        ArgumentNullException.ThrowIfNull(url);
        string value = url.Trim();
        if (IsInternalPage(value)) return capabilities.CanOpenInternalPages ? value : null;
        if (IsViewSource(value)) return capabilities.CanViewSource ? SourceAddress(value) : null;
        return Uri.TryCreate(value, UriKind.Absolute, out var parsed)
            && UrlScheme.DispositionOf(parsed.Scheme, isAppInitiated: true) == ExternalSchemeDisposition.Engine
            ? value : null;
    }

    /// What `input` loads with `provider`, or null for blank input. Throws
    /// `Rejected` with `UnsupportedAddress` for input too long to be an
    /// address, or an internal page no Space may hold.
    public static AddressResolution? Resolve(string input, SearchProvider provider, NavigationCapabilities capabilities = default) {
        string value = input.Trim();
        if (value.Length == 0) return null;
        if (value.Length > MaximumTypedLength) throw new Rejected(new UnsupportedAddress(value));
        if (IsViewSource(value)) {
            if (!capabilities.CanViewSource || SourceAddress(value) is not { } source) throw new Rejected(new UnsupportedAddress(value));
            return new(source, null);
        }
        if (value == AboutBlank || IsInternalPage(value)) {
            if (!capabilities.CanOpenInternalPages) return Search(value, provider);
            ValidateUrl(value, allowsInternalPages: true);
            return new(value, null);
        }
        if (Uri.TryCreate(value, UriKind.Absolute, out var explicitUrl) && WebScheme.Named(explicitUrl.Scheme) is not null
            && explicitUrl.Host.Length > 0) return new(value, null);
        if (LocalFile(value) is { } localFile) return new(localFile, null);
        return SchemelessAddress(value) ?? Search(value, provider);
    }

    private static AddressResolution Search(string value, SearchProvider provider) {
        // Even an incomplete or malformed host can follow a complete password.
        if (HasPassword(value)) throw new Rejected(new UnsupportedAddress(value));
        return new(provider.Search(value), value);
    }

    /// What `input`, typed without a scheme, loads when it names a host, as
    /// `Resolve` reads it; null when it names none.
    public static AddressResolution? Schemeless(string input) {
        ArgumentNullException.ThrowIfNull(input);
        return SchemelessAddress(input.Trim());
    }

    /// A registered app may receive a typed address only when the scheme
    /// belongs to another app and the text is a single complete URL.
    internal static bool CanHandOff(string value) {
        if (value.Length > MaximumTypedLength || value.Any(c => char.IsWhiteSpace(c) || char.IsControl(c))
            || value.IndexOf(':') == value.Length - 1
            || !Uri.TryCreate(value, UriKind.Absolute, out var url)) return false;
        return url.Scheme is not (ChromeScheme or CrestScheme)
            && UrlScheme.DispositionOf(url.Scheme, isAppInitiated: true) == ExternalSchemeDisposition.HandOff;
    }

    /// The colon in a leading scheme never names a local host's port.
    /// A URL embedded in a path or query still belongs to that address.
    internal static bool HasLeadingScheme(string value) => AuthorityStart(value) > 0;

    private static int AuthorityStart(string value) {
        int separator = value.IndexOf("://", StringComparison.Ordinal);
        return separator > 0 && Uri.CheckSchemeName(value[..separator]) ? separator + 3 : 0;
    }

    /// Whether `address` holds a user name with a password.
    internal static bool CarriesPassword(Uri address) {
        int colon = address.UserInfo.IndexOf(':');
        return colon >= 0 && colon < address.UserInfo.Length - 1;
    }

    /// Whether `value`, typed as one address, holds a password, even when the
    /// rest of it names no host.
    internal static bool HasPassword(string value) {
        if (!value.Contains('@')) return false;
        var rest = value.AsSpan(AuthorityStart(value));
        int end = rest.IndexOfAny('/', '?', '#');
        var authority = end < 0 ? rest : rest[..end];
        if (!authority.ContainsAny(" \t\r\n") && HoldsLogin(authority)) return true;
        if (value.Any(char.IsWhiteSpace)) return false;

        // A login can also follow a slash, as in site:example.com/user:password@host
        // or a scheme typed with one slash too many.
        foreach (var part in value.AsSpan().SplitAny('/', '\\', '?', '#'))
            if (HoldsLogin(value.AsSpan(part))) return true;

        // A raw /, ? or # can split a mistyped password. Keep it out of
        // search unless the prefix is a valid host and port, as in localhost:3000/@user.
        string narrowed = WithoutSearchOperators(value);
        rest = narrowed.AsSpan(AuthorityStart(narrowed));
        end = rest.IndexOfAny('/', '?', '#');
        return end >= 0 && rest[..end].Contains(':') && rest[end..].Contains('@')
            && (narrowed.Length < value.Length || !Uri.TryCreate(WebScheme.Http.Address(rest[..end].ToString()), UriKind.Absolute, out _));
    }

    /// Whether `text` reads as a user name and a password before an at sign.
    /// Nothing stands between the two signs in a package name such as npm:@types/node.
    private static bool HoldsLogin(ReadOnlySpan<char> text) {
        int colon = text.IndexOf(':');
        return colon >= 0 && colon + 1 < text.LastIndexOf('@');
    }

    internal static bool CanSearchExternalAddress(string value) {
        // In mailto:user@host the colon belongs to the scheme.
        const string mail = "mailto:";
        return value.StartsWith(mail, StringComparison.OrdinalIgnoreCase) && !HasLeadingScheme(value)
            ? !HasPassword(value[mail.Length..]) : !HasPassword(value);
    }

    /// A sentence can be searched deliberately, but a credential inside it
    /// must not become the text of a learned palette choice.
    internal static bool ContainsPassword(string text) {
        if (!text.Contains('@') || !text.Contains(':')) return false;
        foreach (string word in text.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries)) {
            if (HasPassword(word) || HasPassword(EmbeddedAddress(word))) return true;
        }
        return false;
    }

    private static string EmbeddedAddress(string word) {
        // A link may be quoted, parenthesized or embedded in Markdown.
        int scheme = word.IndexOf("://", StringComparison.Ordinal);
        return scheme < 0 ? word : word[(scheme + 3)..];
    }

    #endregion

    #region Actions - Search suggestions

    /// A remote suggestion discloses the edit before the person chooses
    /// whether to search. A port can look like a password as it is typed.
    internal static bool AllowsSuggestions(string text) {
        string value = text.Trim();
        if (value.Length == 0 || value.StartsWith('/') || value.StartsWith('\\')
            || value.StartsWith("~/", StringComparison.Ordinal) || value.Contains(":\\", StringComparison.Ordinal)
            || value.StartsWith("file:", StringComparison.OrdinalIgnoreCase) || IsViewSource(value)) return false;

        if (value.Any(char.IsWhiteSpace)) {
            foreach (string word in value.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries)) {
                string link = EmbeddedAddress(word);
                if (HasPrivateParameters(word) || HasPassword(word) || HasPassword(link)) return false;
                string narrowed = EmbeddedAddress(WithoutSearchOperators(word));
                int separator = narrowed.IndexOf(':');
                if (separator >= 0 && separator + 1 < narrowed.Length) return false;
            }
            return true;
        }

        if (value.Equals(WebScheme.Https.Prefix, StringComparison.OrdinalIgnoreCase)
            || value.Equals(WebScheme.Http.Prefix, StringComparison.OrdinalIgnoreCase)) return true;
        if (HasPassword(value) || HasPrivateParameters(value)) return false;
        string subject = WithoutSearchOperators(value);
        if (subject.Length < value.Length) return subject.Length == 0 || AllowsSuggestions(subject);

        // Stop at the first possible password character, before an @ arrives.
        int colon = value.IndexOf(':');
        if (colon >= 0) return colon == value.Length - 1;

        int slash = value.IndexOf('/');
        var prefix = slash < 0 ? value.AsSpan() : value.AsSpan(0, slash);
        if (prefix.Equals("localhost", StringComparison.OrdinalIgnoreCase) || (slash >= 0 && prefix.Contains('.'))) return false;
        int at = value.LastIndexOf('@');
        if (at > 0 && (at == value.Length - 1 || value.AsSpan(at + 1).Contains('.'))) return false;
        // Uri expands short numbers like 10.0 into IPv4 addresses.
        return value.Count(c => c == '.') != 3 || Uri.CheckHostName(value) != UriHostNameType.IPv4;
    }

    /// What `value` looks for, without the operators that narrow the search.
    private static string WithoutSearchOperators(string value) {
        int start = 0;
        while (SearchOperators.FirstOrDefault(narrowing =>
            string.Compare(value, start, narrowing, 0, narrowing.Length, StringComparison.OrdinalIgnoreCase) == 0) is { } found)
            start += found.Length;
        return value[start..];
    }

    private static bool HasPrivateParameters(string word) {
        int separator = word.IndexOfAny(['?', '#']);
        if (separator <= 0 || separator == word.Length - 1) return false;
        var prefix = word.AsSpan(0, separator);
        return prefix.ContainsAny('.', '/', ':') || word.AsSpan(separator).Contains('=')
            || prefix.Equals("localhost", StringComparison.OrdinalIgnoreCase);
    }

    #endregion

    #region Actions - Address parsing

    /// What `value`, typed without a scheme, loads when it names a host: one
    /// that only this network answers over http, and any other dotted host
    /// over https, falling back to http when https can't reach it. A password
    /// falls back only on a local address. Null when it names no host.
    private static AddressResolution? SchemelessAddress(string value) {
        if (value.Any(char.IsWhiteSpace) || HasLeadingScheme(value)
            || !Uri.TryCreate(WebScheme.Http.Address(value), UriKind.Absolute, out var typed) || typed.Host.Length == 0)
            return null;
        // A password travels unencrypted only on this device or its own network.
        // A bare name such as printer never opened without one, so it starts on https.
        if (CarriesPassword(typed)) {
            if (IsBareName(typed) || !new LocalDevelopmentAddress(typed.Scheme, typed.Host).IsLocal)
                return new(WebScheme.Https.Address(value), null);
        } else if (IsBareName(typed) && HasPassword(value)) {
            // A mistyped scheme is no host: https:/user:password@example.com.
            return null;
        }
        if (IsLocal(typed, value)) return new(WebScheme.Http.Address(value), null);
        int dot = value.IndexOf('.');
        if (dot < 0) return null;
        // Text such as c#.net names no host, and neither does GLM-5.2: a name that ends in a
        // number has to spell an IPv4 address. A dot after a slash can belong to a page of this
        // network, as in wiki/page.html. With a user name, all of them stay out of searches.
        int end = value.AsSpan(0, dot).IndexOfAny('/', '?', '#');
        if (typed.UserInfo.Length == 0 && (end >= 0 && value[end] != '/' || WebAddress.CanonicalDomain(typed.Host) is null)) return null;
        return new(WebScheme.Https.Address(value), null, HttpFallback: WebScheme.Http.Address(value));
    }

    /// Whether `address`, read from `typed` without a scheme, names a host
    /// only this device or its network answers: an IPv6 address, which only
    /// brackets spell; an IPv4 address written out in full; `localhost`; a
    /// name reserved for local networks; or a single-label name typed with a
    /// port, as a device on the network is. Short numbers such as `3.14`
    /// parse as IPv4 addresses but are not written as one, and a single word
    /// without a port is a search.
    private static bool IsLocal(Uri address, string typed) {
        if (address.HostNameType == UriHostNameType.IPv6) return true;
        if (address.HostNameType == UriHostNameType.IPv4) return typed.StartsWith(address.Host, StringComparison.Ordinal);
        string host = address.Host.TrimEnd('.');
        return IsLocalName(host) || (!host.Contains('.') && typed.StartsWith(host + ":", StringComparison.OrdinalIgnoreCase));
    }

    /// Whether `address` names one word that isn't this device, such as `printer`.
    private static bool IsBareName(Uri address) {
        string host = address.Host.Trim('.');
        return !host.AsSpan().ContainsAny('.', ':') && !IsLocalName(host);
    }

    /// Whether `host` is `localhost` or a name reserved for one device or one
    /// local network.
    internal static bool IsLocalName(string host) =>
        host.Equals("localhost", StringComparison.OrdinalIgnoreCase)
        || LocalNameEndings.Any(ending => host.EndsWith(ending, StringComparison.OrdinalIgnoreCase));

    internal static bool IsViewSource(string value) => value.StartsWith(ViewSourcePrefix, StringComparison.OrdinalIgnoreCase);

    /// A source tab wraps one explicit document URL. Chromium reads its own
    /// scheme inside the wrapper, where the engine's usual crest:// rewrite
    /// does not reach. Never interpret the inner text as a search or a path.
    private static string? SourceAddress(string value) {
        var inner = value[ViewSourcePrefix.Length..];
        if (inner.Length == 0 || char.IsWhiteSpace(inner[0]) || inner.Any(char.IsControl)) return null;
        if (inner.StartsWith(CrestPrefix, StringComparison.OrdinalIgnoreCase)) inner = ChromePrefix + inner[CrestPrefix.Length..];
        if (inner.StartsWith("file://", StringComparison.OrdinalIgnoreCase))
            return inner.Length > "file://".Length && LocalFile(inner) is { } file ? ViewSourcePrefix + file : null;
        if (!Uri.TryCreate(inner, UriKind.Absolute, out var page) || page.UserInfo.Length > 0 || page.Host.Length == 0) return null;
        return WebScheme.Named(page.Scheme) is not null || IsInternalPage(inner) && ValidInternalPage(page)
            ? ViewSourcePrefix + inner : null;
    }

    private static bool ValidInternalPage(Uri page) =>
        (page.Scheme == ChromeScheme || page.Scheme == CrestScheme) && page.Host.Length > 0
        || page.Scheme == ChromeExtensionScheme && page.Host.Length == 32 && page.Host.All(c => c is >= 'a' and <= 'p');

    /// Whether `value` names one of the browser's own pages.
    private static bool IsInternalPage(string value) =>
        value.StartsWith(ChromePrefix, StringComparison.OrdinalIgnoreCase)
        || value.StartsWith(CrestPrefix, StringComparison.OrdinalIgnoreCase)
        || value.StartsWith(ChromeExtensionPrefix, StringComparison.OrdinalIgnoreCase);

    /// An explicit `file://` URL, or an absolute path the person typed. Only these
    /// three spellings reach a local document; everything else stays a search, and
    /// nothing here touches the file system, so the decision stays deterministic.
    private static string? LocalFile(string value) {
        string candidate = value;
        if (candidate.StartsWith('~')) {
            if (candidate.Length > 1 && candidate[1] != '/') return null;
            string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            if (home.Length == 0) return null;
            candidate = home.TrimEnd('/') + candidate[1..];
        } else if (!candidate.StartsWith('/') && !candidate.StartsWith("file:", StringComparison.OrdinalIgnoreCase)) {
            return null;
        }
        if (!Uri.TryCreate(candidate, UriKind.Absolute, out var parsed) || parsed.Scheme != Uri.UriSchemeFile
            || parsed.UserInfo.Length > 0 || parsed.AbsolutePath.Length == 0) return null;
        if (parsed.Host.Length == 0) return parsed.AbsoluteUri;
        // `file://localhost/…` names this device the long way round; anything else
        // is a remote authority Crest does not read as a local document.
        if (!parsed.Host.Equals("localhost", StringComparison.OrdinalIgnoreCase)) return null;
        return new UriBuilder(parsed) { Host = string.Empty }.Uri.AbsoluteUri;
    }

    /// The http or https address `url` as an engine reports it: its scheme in
    /// lowercase, its host in ASCII, and `/` for a path it leaves out. The rest
    /// stays as spelled, unless the scheme isn't followed by `//` and the host,
    /// as in `https:\\host`, which is read whole. Any other address is left as
    /// it is.
    private static string AsReported(string url) {
        if (!Uri.TryCreate(url, UriKind.Absolute, out var parsed) || WebScheme.Named(parsed.Scheme) is not { } scheme)
            return url;
        string host = parsed.HostNameType == UriHostNameType.Dns ? parsed.IdnHost : parsed.Host;
        string port = parsed.IsDefaultPort ? "" : $":{parsed.Port}";
        string origin = $"{scheme.Prefix}{host}{port}";
        int authority = scheme.Prefix.Length;
        if (!url.StartsWith(scheme.Prefix, StringComparison.OrdinalIgnoreCase) || url[authority] is '/' or '\\')
            return $"{origin}{parsed.PathAndQuery}{parsed.Fragment}";
        int rest = url.IndexOfAny(['/', '?', '#'], authority);
        string path = rest < 0 ? "/" : url[rest] == '/' ? url[rest..] : $"/{url[rest..]}";
        return $"{origin}{path}";
    }

    #endregion

    #region Actions - Validation

    /// Throws `Rejected` with `UnsupportedAddress` for an address no Space
    /// holds.
    public static void ValidateUrl(string? url, bool allowsInternalPages = false) {
        if (url is null || url.Length > MaximumUrlLength || !Uri.TryCreate(url, UriKind.Absolute, out var parsed)
            || (WebScheme.Named(parsed.Scheme) is null
                && url != AboutBlank
                // A local document is a legitimate tab URL on every engine. It stays
                // out of sync, which the sync projection decides by scheme, not here.
                && !(parsed.Scheme == Uri.UriSchemeFile && parsed.Host.Length == 0 && parsed.AbsolutePath.Length > 0)
                && !(allowsInternalPages && ValidInternalPage(parsed)))
            || !string.IsNullOrEmpty(parsed.UserInfo))
            throw new Rejected(new UnsupportedAddress(url ?? ""));
    }

    #endregion
}
