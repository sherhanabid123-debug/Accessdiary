import AccessDiaryCore
import Testing
@testable import AccessDiary

@Suite("AccessDiary App Integration Tests")
struct AccessDiaryAppTests {
    @Test("Schema contains all expected SwiftData model types")
    func schemaModelCount() {
        #expect(AccessDiarySchema.models.count == 6)
    }
}
