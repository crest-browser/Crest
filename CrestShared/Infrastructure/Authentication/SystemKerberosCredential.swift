import Foundation
import GSS

/// The Kerberos credential the system holds for the person, such as a ticket
/// from signing in to a domain or `kinit`, which answers a server's Negotiate
/// challenge without asking. Crest only asks whether one is held; it never
/// reads, creates or changes one.
enum SystemKerberosCredential {
    // MARK: - Actions - Lookup

    /// Whether the system holds a Kerberos credential that hasn't expired.
    /// Asks the system's credential cache, a local service, off the main
    /// actor; it never contacts a server.
    static func isHeld() async -> Bool {
        await Task.detached(priority: .userInitiated) { holdsCredential() }.value
    }

    private static func holdsCredential() -> Bool {
        // Kerberos 5's mechanism, 1.2.840.113554.1.2.2.
        var kerberos: [UInt8] = [0x2A, 0x86, 0x48, 0x86, 0xF7, 0x12, 0x01, 0x02, 0x02]
        return kerberos.withUnsafeMutableBytes { bytes in
            var mechanism = gss_OID_desc(length: OM_uint32(bytes.count), elements: bytes.baseAddress)
            return withUnsafeMutablePointer(to: &mechanism) { mechanism in
                var mechanisms = gss_OID_set_desc(count: 1, elements: mechanism)
                var minor: OM_uint32 = 0
                var credential: gss_cred_id_t?
                var lifetime: OM_uint32 = 0
                let major = gss_acquire_cred(
                    &minor, nil, OM_uint32(GSS_C_INDEFINITE), &mechanisms, gss_cred_usage_t(GSS_C_INITIATE),
                    &credential, nil, &lifetime)
                if credential != nil {
                    gss_release_cred(&minor, &credential)
                }
                return major == GSS_S_COMPLETE && lifetime > 0
            }
        }
    }
}
