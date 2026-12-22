import DataStream
import Foundation
import WindowsDataTypes
import XCTest
@testable import OleAutomationDataTypes

final class SpecificationTests: XCTestCase {
    func testDecimalDecodingAndConversion() throws {
        var positive = DataStream(decimalBytes(scale: 2, sign: 0, hi32: 0, lo64: 525))
        let positiveValue = try DECIMAL(dataStream: &positive)
        XCTAssertEqual(5.25, positiveValue.doubleValue)
        XCTAssertEqual(0, positive.remainingCount)

        var negative = DataStream(decimalBytes(scale: 2, sign: 0x80, hi32: 0, lo64: 525))
        XCTAssertEqual(-5.25, try DECIMAL(dataStream: &negative).doubleValue)

        var high = DataStream(decimalBytes(scale: 0, sign: 0, hi32: 1, lo64: 0))
        XCTAssertEqual(18_446_744_073_709_551_616, try DECIMAL(dataStream: &high).doubleValue)
    }

    func testDecimalValidatesScaleAndSignAndIgnoresReserved() throws {
        var reserved = DataStream(decimalBytes(reserved: 1, scale: 0, sign: 0, hi32: 0, lo64: 0))
        XCTAssertEqual(1, try DECIMAL(dataStream: &reserved).wReserved)

        var scale = DataStream(decimalBytes(scale: 29, sign: 0, hi32: 0, lo64: 0))
        assertCorrupted(try DECIMAL(dataStream: &scale))

        var sign = DataStream(decimalBytes(scale: 0, sign: 1, hi32: 0, lo64: 0))
        assertCorrupted(try DECIMAL(dataStream: &sign))
    }

    func testVariantBool() throws {
        var trueStream = DataStream(le(UInt16(0xFFFF)))
        XCTAssertTrue(try VARIANT_BOOL(dataStream: &trueStream).boolValue)

        var falseStream = DataStream(le(UInt16(0)))
        XCTAssertFalse(try VARIANT_BOOL(dataStream: &falseStream).boolValue)

        // Some programs write 1 for true.
        var one = DataStream(le(UInt16(1)))
        XCTAssertTrue(try VARIANT_BOOL(dataStream: &one).boolValue)

        XCTAssertEqual(-1, VARIANT_BOOL(true).rawValue)
        XCTAssertEqual(0, VARIANT_BOOL(false).rawValue)
    }

    func testCurrencyConversion() throws {
        var positive = DataStream(le(Int64(52500)))
        XCTAssertEqual(5.25, try CURRENCY(dataStream: &positive).doubleValue)

        var negative = DataStream(le(Int64(-52500)))
        XCTAssertEqual(-5.25, try CURRENCY(dataStream: &negative).doubleValue)
    }

    func testDateConversionForPositiveAndNegativeValues() throws {
        var positive = DataStream(leDouble(5.25))
        let positiveDate = try DATE(dataStream: &positive).dateValue
        XCTAssertEqual([1900, 1, 4, 6], dateComponents(positiveDate))

        var negative = DataStream(leDouble(-1.25))
        let negativeDate = try DATE(dataStream: &negative).dateValue
        XCTAssertEqual([1899, 12, 29, 6], dateComponents(negativeDate))

        var negativeNoon = DataStream(leDouble(-0.5))
        var positiveNoon = DataStream(leDouble(0.5))
        let negativeBase = try DATE(dataStream: &negativeNoon).dateValue
        let positiveBase = try DATE(dataStream: &positiveNoon).dateValue
        XCTAssertEqual([1899, 12, 30, 12], dateComponents(negativeBase))
        XCTAssertEqual(negativeBase, positiveBase)
    }

    func testDateRejectsNonFiniteAndOutOfRangeValues() throws {
        for rawValue in [Double.nan, Double.infinity, -657436, -657435, 2958466] {
            var stream = DataStream(leDouble(rawValue))
            assertCorrupted(try DATE(dataStream: &stream))
        }
    }

    func testDateLimits() throws {
        // Midnight and noon on January 1, 100. Foundation's calendar can't check these: it uses Julian dates before 1582.
        XCTAssertEqual(-59_011_459_200, try XCTUnwrap(DATE(rawValue: -657434)).dateValue.timeIntervalSince1970)
        XCTAssertEqual(-59_011_416_000, try XCTUnwrap(DATE(rawValue: -657434.5)).dateValue.timeIntervalSince1970)
        XCTAssertEqual([9999, 12, 31, 12], dateComponents(try XCTUnwrap(DATE(rawValue: 2958465.5)).dateValue))
        XCTAssertNil(DATE(Date.distantPast))
    }

    func testDateFromDate() throws {
        for rawValue in [0, 0.25, 5.25, -1, -1.25, -1.75, 45000.5, -657434.5] {
            XCTAssertEqual(rawValue, DATE(try XCTUnwrap(DATE(rawValue: rawValue)).dateValue)?.rawValue)
        }
    }

    func testDecimalIsTheNearestDouble() throws {
        // The digits of each value as text, which Double parses with a single rounding.
        let values: [(UInt8, UInt32, UInt64, String)] = [
            (28, 0, 1, "1e-28"),
            (28, 0, 7922816251426433759, "7922816251426433759e-28"),
            (0, 0xFFFF_FFFF, .max, "79228162514264337593543950335"),
            (28, 0xFFFF_FFFF, .max, "79228162514264337593543950335e-28"),
            (1, 1, 0, "18446744073709551616e-1"),
            (3, 0, 10_000_000_000_000_000_001, "10000000000000000001e-3"),
            (22, 0, 1 << 53, "9007199254740992e-22"),
        ]
        for (scale, hi32, lo64, text) in values {
            let expected = try XCTUnwrap(Double(text))
            XCTAssertEqual(expected, DECIMAL(scale: scale, hi32: hi32, lo64: lo64)?.doubleValue, text)
            XCTAssertEqual(-expected, DECIMAL(isNegative: true, scale: scale, hi32: hi32, lo64: lo64)?.doubleValue, text)
        }
        XCTAssertNil(DECIMAL(scale: 29, lo64: 1))
    }

    func testVartypeCombinesTypeAndFlags() {
        let array = VARTYPE(rawValue: 0x2002)
        XCTAssertEqual(.i2, array.type)
        XCTAssertTrue(array.isArray)
        XCTAssertFalse(array.isByRef)
        XCTAssertEqual(0x600C, VARTYPE(.variant, isArray: true, isByRef: true).rawValue)
        XCTAssertNil(VARTYPE(rawValue: 0x000F).type)
    }

    func testWritingGivesTheBytesRead() throws {
        var output = OutputDataStream()
        let bytes = leDouble(-1.25) + le(Int64(-52500)) + decimalBytes(scale: 2, sign: 0x80, hi32: 3, lo64: 525) + le(UInt16(0xFFFF)) + le(UInt16(0x2002))
        var stream = DataStream(bytes)
        try DATE(dataStream: &stream).write(to: &output)
        try CURRENCY(dataStream: &stream).write(to: &output)
        try DECIMAL(dataStream: &stream).write(to: &output)
        try VARIANT_BOOL(dataStream: &stream).write(to: &output)
        try VARTYPE(dataStream: &stream).write(to: &output)
        XCTAssertEqual(0, stream.remainingCount)
        XCTAssertEqual(bytes, [UInt8](output.data))
    }

    func testVariantAndFeatureConstantsMatchSpecification() throws {
        let variantValues: [UInt16: VARENUM] = [
            0x0000: .empty, 0x0001: .null, 0x0002: .i2, 0x0003: .i4,
            0x0004: .r4, 0x0005: .r8, 0x0006: .cy, 0x0007: .date,
            0x0008: .bstr, 0x0009: .dispatch, 0x000A: .error, 0x000B: .bool,
            0x000C: .variant, 0x000D: .unknown, 0x000E: .decimal, 0x0010: .i1,
            0x0011: .ui1, 0x0012: .ui2, 0x0013: .ui4, 0x0014: .i8,
            0x0015: .ui8, 0x0016: .int, 0x0017: .uint, 0x0018: .void,
            0x0019: .hresult, 0x001A: .ptr, 0x001B: .safearray, 0x001C: .carray,
            0x001D: .userDefined, 0x001E: .lpstr, 0x001F: .lpwstr, 0x0024: .record,
            0x0025: .intPtr, 0x0026: .uintPtr, 0x2000: .array, 0x4000: .byRef,
        ]
        for (rawValue, expected) in variantValues {
            XCTAssertEqual(expected, VARENUM(rawValue: rawValue))
        }

        XCTAssertEqual(0x1FFF, VARFLAGS.all.rawValue)
        XCTAssertEqual(0x0F, LIBFLAGS.all.rawValue)
    }

    private func decimalBytes(reserved: UInt16 = 0, scale: UInt8, sign: UInt8, hi32: UInt32, lo64: UInt64) -> [UInt8] {
        return le(reserved) + [scale, sign] + le(hi32) + le(lo64)
    }

    private func dateComponents(_ date: Date) -> [Int] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        return [components.year!, components.month!, components.day!, components.hour!]
    }

    private func assertCorrupted<T>(_ expression: @autoclosure () throws -> T, file: StaticString = #filePath, line: UInt = #line) {
        do {
            _ = try expression()
            XCTFail("Expected corrupted data error", file: file, line: line)
        } catch WindowsDataTypesError.corrupted {
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }
}

private func le<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
    var value = value.littleEndian
    return withUnsafeBytes(of: &value) { Array($0) }
}

private func leDouble(_ value: Double) -> [UInt8] {
    return le(value.bitPattern)
}
