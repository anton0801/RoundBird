import Foundation

enum Reply {
    case route(String)
    case miss
}

enum Deed {
    case begin
    case conversion([String: String])
    case deeplinks([String: String])
    case connectivity(Bool)
    case merged([String: String])
    case reply(Reply)
    case tapAllow
    case tapSkip
    case permission(Bool)
    case expire
}
