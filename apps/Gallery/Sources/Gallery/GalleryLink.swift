import StateUI

// listing: GalleryLink
/// What a gallery link names: `stateui-gallery://sample/tap` - or, on the Web,
/// the page's address ending `#sample/tap` - is the Tap sample.
enum GalleryLink {
    /// The sample a link names; nil for a link of anything else.
    static func sample(in address: String) -> String? {
        let parts = address.split(separator: "/", omittingEmptySubsequences: false)
        guard let place = parts.lastIndex(where: { $0 == "sample" || $0.hasSuffix("#sample") }),
              place + 1 < parts.count
        else { return nil }
        // The id whole, as far as a query or a fragment after it.
        let id = parts[place + 1].prefix { $0 != "?" && $0 != "#" }
        return id.isEmpty ? nil : String(id)
    }

    /// The link opening the notes `keys` - `s-17` - on their own: the Gallery's scheme, or a fragment on the Web.
    static func studio(_ keys: [String]) -> String {
        #if WEB
        "#studio/" + keys.joined(separator: ",")
        #else
        "stateui-gallery://studio/" + keys.joined(separator: ",")
        #endif
    }

    /// The note keys a studio link names, in its order; nil for a link of anything else.
    static func studioKeys(in address: String) -> [String]? {
        guard let range = address.firstRange(of: "studio/") else { return nil }
        let keys = address[range.upperBound...].prefix { $0 != "?" && $0 != "#" }.split(separator: ",").map(String.init)
        return keys.isEmpty ? nil : keys
    }

    /// The link to the sample `id`: the Gallery's own scheme, or a fragment of the page on the Web.
    static func sample(_ id: String) -> String {
        #if WEB
        "#sample/\(id)"
        #else
        "stateui-gallery://sample/\(id)"
        #endif
    }
}
// listing: end
