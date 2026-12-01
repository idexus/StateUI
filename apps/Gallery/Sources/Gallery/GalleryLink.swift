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

    /// The link opening the notes `resource` names - `s-17`, or a panel's `g-` bookmark - on their own: the Gallery's
    /// scheme, or a fragment on the Web.
    static func studio(_ resource: String) -> String {
        #if WEB
        "#studio/" + resource
        #else
        "stateui-gallery://studio/" + resource
        #endif
    }

    /// What a studio link names; nil for a link of anything else.
    static func studioResource(in address: String) -> String? {
        guard let range = address.firstRange(of: "studio/") else { return nil }
        let named = address[range.upperBound...].prefix { $0 != "?" && $0 != "#" }
        return named.isEmpty ? nil : String(named)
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
