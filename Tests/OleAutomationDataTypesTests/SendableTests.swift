import XCTest
import OleAutomationDataTypes

/// Compiles only while `T` is `Sendable`.
private func requireSendable<T: Sendable>(_: T.Type) {}

final class SendableTests: XCTestCase {
    /// If a type below stops being `Sendable`, this file stops compiling.
    func testPublicTypesAreSendable() {
        requireSendable(CURRENCY.self)
        requireSendable(DATE.self)
        requireSendable(DECIMAL.self)
        requireSendable(LIBFLAGS.self)
        requireSendable(VARENUM.self)
        requireSendable(VARFLAGS.self)
        requireSendable(VARIANT_BOOL.self)
        requireSendable(VARTYPE.self)
    }
}
