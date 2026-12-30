// Listens at a socket and says how the app's own check answers for each program that connects. The requirement itself
// is cut out of the app's source beside this file.
import Darwin
import Foundation

setvbuf(stdout, nil, _IONBF, 0)
let requirement = BrowserAgentHelperRequirement(bundle: Bundle(path: CommandLine.arguments[2])!)!
print("requirement for replaced helpers:", requirement.replaced == nil ? "none" : "made")
let listener = socket(AF_UNIX, SOCK_STREAM, 0)
var address = sockaddr_un(); address.sun_family = sa_family_t(AF_UNIX); address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
unlink(CommandLine.arguments[1])
withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: Array(CommandLine.arguments[1].utf8)) }
_ = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(listener, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
listen(listener, 8)
while true {
    let client = accept(listener, nil, nil)
    // Time for a program that connected to turn into another one.
    if CommandLine.arguments.count > 3 { sleep(2) }
    var token = audit_token_t(); var length = socklen_t(MemoryLayout<audit_token_t>.size)
    getsockopt(client, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &length)
    print("CHECK pid \(token.val.5) inside=\(requirement.isInsideApp(token)) released=\(requirement.isReleased(token)) older=\(requirement.startedBeforeCrest(token)) accepted=\(requirement.isSatisfied(by: token))")
    close(client)
}
