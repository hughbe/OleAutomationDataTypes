//
//  FuzzTests.swift
//
//
//  These types are read from files written by other programs, so any bytes can arrive. Reading must throw, never crash,
//  and so must using what was read.
//
//  Each run is the same. The default takes well under a second; set FUZZ_ITERATIONS for a long run, for example
//  FUZZ_ITERATIONS=1000000 swift test --filter FuzzTests.
//

import DataStream
import Foundation
import OleAutomationDataTypes
import XCTest

final class FuzzTests: XCTestCase {
    /// SplitMix64: the same sequence on every platform, so a failure can be reproduced.
    struct Generator: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private static var iterations: Int {
        return ProcessInfo.processInfo.environment["FUZZ_ITERATIONS"].flatMap(Int.init) ?? 5_000
    }

    /// Every type that reads itself from a DataStream, and everything computed from it.
    private static let parsers: [(String, @Sendable (inout DataStream) throws -> Void)] = [
        ("DATE", { let date = try DATE(dataStream: &$0).dateValue; _ = DATE(date) }),
        ("CURRENCY", { _ = try CURRENCY(dataStream: &$0).doubleValue }),
        ("DECIMAL", { _ = try DECIMAL(dataStream: &$0).doubleValue }),
        ("VARIANT_BOOL", { _ = try VARIANT_BOOL(dataStream: &$0).boolValue }),
        ("VARTYPE", { let type = try VARTYPE(dataStream: &$0); _ = (type.type, type.isArray, type.isByRef) }),
    ]

    /// Bytes that matter to these types: zero, all ones, the sign byte and the largest scale.
    private static func input(using g: inout Generator) -> [UInt8] {
        let count = Int.random(in: 0...24, using: &g)
        return (0..<count).map { _ in
            Bool.random(using: &g) ? [0x00, 0x01, 0x1C, 0x40, 0x7F, 0x80, 0xC1, 0xFF].randomElement(using: &g)! : UInt8.random(in: 0...255, using: &g)
        }
    }

    func testDamagedInput() {
        for (index, (name, parse)) in Self.parsers.enumerated() {
            var g = Generator(state: 0x3D70 &+ UInt64(index))
            var parsed = 0
            for _ in 0..<Self.iterations {
                var stream = DataStream(Self.input(using: &g))
                if (try? parse(&stream)) != nil {
                    parsed += 1
                }
            }
            // Most inputs are long enough to read, so a parser that never succeeds isn't being tested.
            XCTAssertGreaterThan(parsed, 0, name)
        }
    }
}
