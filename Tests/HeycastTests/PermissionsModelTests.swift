import Foundation
import Testing

@testable import Heycast

@Suite struct PermissionsModelTests {
    @Test func moveWarningOnlyOutsideApplications() {
        #expect(
            !PermissionsModel.needsMoveToApplications(
                for: URL(fileURLWithPath: "/Applications/Heycast.app")
            )
        )
        #expect(
            PermissionsModel.needsMoveToApplications(
                for: URL(fileURLWithPath: "/Users/someone/Downloads/Heycast.app")
            )
        )
        #expect(
            PermissionsModel.needsMoveToApplications(
                for: URL(fileURLWithPath: "/Users/someone/Code/heycast/dist/Heycast.app")
            )
        )
    }
}
