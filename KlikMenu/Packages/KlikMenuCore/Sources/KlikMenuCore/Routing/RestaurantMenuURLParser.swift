import Foundation

public enum RestaurantMenuURLParser: Sendable {
    public static let requiredHost = "app.klikmenu.pl"
    public static let menuPathPrefix = "menu"
    
    public static func parse(_ urlString: String) -> RestaurantMenuRoute? {
        guard let url = URL(string: urlString) else { return nil }
        return parse(url)
    }
    
    public static func parse(_ url: URL) -> RestaurantMenuRoute? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        return parse(components)
    }
    
    public static func parse(_ components: URLComponents) -> RestaurantMenuRoute? {
        parse(
            components,
            allowsLocalDevelopmentHTTP: RestaurantMenuURLSecurityPolicy.allowsLocalDevelopmentHTTP
        )
    }
    
    static func parse(
        _ components: URLComponents,
        allowsLocalDevelopmentHTTP: Bool
    ) -> RestaurantMenuRoute? {
        guard case .allowed = RestaurantMenuURLSecurityPolicy.validate(
            components: components,
            allowsLocalDevelopmentHTTP: allowsLocalDevelopmentHTTP
        ) else { return nil }
        
        let segments = components.percentEncodedPath.split(
            separator: "/", omittingEmptySubsequences: false
        )
        guard segments.count == 3, segments[0].isEmpty, segments[1] == menuPathPrefix else {
            return nil
        }
        
        guard let slug = String(segments[2]).removingPercentEncoding,
              isValidSlug(slug) else {
            return nil
        }
        
        return RestaurantMenuRoute(slug: slug)
    }
    
    /// OpenAPI restaurant slug: `^[a-z0-9]+(?:-[a-z0-9]+)*$` (max 120).
    private static func isValidSlug(_ slug: String) -> Bool {
        guard (1...120).contains(slug.count) else { return false }
        return slug.wholeMatch(of: /^[a-z0-9]+(?:-[a-z0-9]+)*$/) != nil
    }
}
