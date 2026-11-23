#if DEBUG
import Foundation
import Testing
@testable import KlikMenu

@MainActor
struct UITestConfigurationTests {
    private let launch = "-ui-test-menu"

    @Test func requiresUITestLaunchArgument() {
        #expect(UITestConfiguration(arguments: []) == nil)
        #expect(UITestConfiguration(arguments: ["-ui-test-empty", "-ui-test-keep-order"]) == nil)
    }

    @Test func defaultsToStandardMenuAndClearsOrder() throws {
        let configuration = try #require(UITestConfiguration(arguments: [launch]))
        #expect(configuration.scenario == .standard)
        #expect(!configuration.keepOrder)
    }

    @Test func parsesMenuWithImages() throws {
        let configuration = try #require(UITestConfiguration(arguments: [launch, "-ui-test-images"]))
        #expect(configuration.scenario == .images)
    }

    @Test func parsesEmptyMenu() throws {
        let configuration = try #require(UITestConfiguration(arguments: [launch, "-ui-test-empty"]))
        #expect(configuration.scenario == .empty)
    }

    @Test func parsesNotFoundMenu() throws {
        let configuration = try #require(UITestConfiguration(arguments: [launch, "-ui-test-not-found"]))
        #expect(configuration.scenario == .notFound)
    }

    @Test func preservesOrderWhenRequested() throws {
        let configuration = try #require(UITestConfiguration(arguments: [launch, "-ui-test-keep-order"]))
        #expect(configuration.keepOrder)
    }

    @Test func notFoundTakesPriorityOverEmpty() throws {
        let configuration = try #require(UITestConfiguration(
            arguments: [launch, "-ui-test-empty", "-ui-test-not-found"]
        ))
        #expect(configuration.scenario == .notFound)
    }

    @Test func ignoresUnrelatedArgumentsAndIsDeterministic() {
        let base = [launch, "-ui-test-empty", "-ui-test-keep-order"]
        let extra = ["app", "-AppleLocale", "pl_PL"] + base + ["-unrelated"]
        #expect(UITestConfiguration(arguments: base) == UITestConfiguration(arguments: extra))
        #expect(UITestConfiguration(arguments: extra) == UITestConfiguration(arguments: extra))
    }

    @Test @MainActor func environmentResetIsIsolatedAndHonorsKeepOrder() throws {
        let suite = "UITestConfigurationTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let testKey = "klikmenu.orderList.v1.\(UITestConfiguration.menuSlug)"
        let otherKey = "klikmenu.orderList.v1.real-restaurant"
        defaults.set("test order", forKey: testKey)
        defaults.set("other order", forKey: otherKey)

        AppBootstrap.prepareUITestEnvironment(configuration: nil, defaults: defaults)
        #expect(defaults.string(forKey: testKey) == "test order")

        let keep = try #require(UITestConfiguration(arguments: [launch, "-ui-test-keep-order"]))
        AppBootstrap.prepareUITestEnvironment(configuration: keep, defaults: defaults)
        #expect(defaults.string(forKey: testKey) == "test order")

        let reset = try #require(UITestConfiguration(arguments: [launch]))
        AppBootstrap.prepareUITestEnvironment(configuration: reset, defaults: defaults)
        #expect(defaults.object(forKey: testKey) == nil)
        #expect(defaults.string(forKey: otherKey) == "other order")
    }
}
#endif
