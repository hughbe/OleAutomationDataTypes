//
//  DECIMAL.swift
//  
//
//  Created by Hugh Bellamy on 03/11/2020.
//

import DataStream
import WindowsDataTypes

/// [MS-OAUT] 2.2.26 DECIMAL
/// The DECIMAL structure specifies a sign and scale for a number. Decimal variables are represented as 96-bit unsigned integers that are scaled
/// by a variable power of 10.
/// typedef struct tagDEC {
///  WORD wReserved;
///  BYTE scale;
///  BYTE sign;
///  ULONG Hi32;
///  ULONGLONG Lo64;
/// } DECIMAL;
public struct DECIMAL: Hashable, Sendable {
    public let wReserved: WORD
    public let scale: BYTE
    public let sign: BYTE
    public let hi32: ULONG
    public let lo64: ULONGLONG
    
    public init(dataStream: inout DataStream) throws {
        /// wReserved: MUST be set to 0 and MUST be ignored by the recipient.
        self.wReserved = try dataStream.read(endianess: .littleEndian)
        
        /// scale: MUST be the power of 10 by which to divide the 96-bit integer represented by Hi32 * 2^64 +Lo64. The value MUST be in the
        /// range of 0 to 28, inclusive.
        /// Value Meaning
        /// 0 — 28 Order of magnitude of the decimal number.
        self.scale = try dataStream.read(endianess: .littleEndian)
        if self.scale > 28 {
            throw WindowsDataTypesError.corrupted
        }
        
        /// sign: MUST equal one of the following values.
        /// Value Meaning
        /// 0 The decimal contains a positive value.
        /// 0x80 The decimal contains a negative value.
        self.sign = try dataStream.read()
        guard self.sign == 0 || self.sign == 0x80 else {
            throw WindowsDataTypesError.corrupted
        }
        
        /// Hi32: MUST be the high 32 bits of the 96-bit integer that is scaled and signed to represent the final DECIMAL value.
        self.hi32 = try dataStream.read(endianess: .littleEndian)
        
        /// Lo64: MUST be the low 64 bits of the 96-bit integer that is scaled and signed to represent the final DECIMAL value.
        self.lo64 = try dataStream.read(endianess: .littleEndian)
    }
    
    /// Returns nil if `scale` is more than 28. The value is the 96-bit integer `hi32 * 2^64 + lo64` divided by 10 to the power of `scale`.
    public init?(isNegative: Bool = false, scale: BYTE, hi32: ULONG = 0, lo64: ULONGLONG) {
        guard scale <= 28 else {
            return nil
        }
        self.wReserved = 0
        self.scale = scale
        self.sign = isNegative ? 0x80 : 0
        self.hi32 = hi32
        self.lo64 = lo64
    }

    /// The nearest `Double` to the value.
    public var doubleValue: Double {
        let value: Double
        if hi32 == 0 && lo64 <= 1 << 53 && scale <= 22 {
            // Both numbers are exact as Doubles, so the division is the only rounding.
            value = Double(lo64) / DECIMAL.powersOf10[Int(scale)]
        } else {
            // Converting the integer and dividing would each round. Parsing the number as text rounds once.
            let (high, low) = (10_000_000_000_000_000_000 as UInt64).dividingFullWidth((UInt64(hi32), lo64))
            let lowDigits = String(low)
            let digits = high == 0 ? lowDigits : "\(high)" + String(repeating: "0", count: 19 - lowDigits.count) + lowDigits
            value = Double("\(digits)e-\(scale)")!
        }
        return sign == 0x80 ? -value : value
    }

    /// Writes the 16 bytes of the structure, little-endian.
    public func write(to dataStream: inout OutputDataStream) {
        dataStream.write(wReserved, endianess: .littleEndian)
        dataStream.write(scale)
        dataStream.write(sign)
        dataStream.write(hi32, endianess: .littleEndian)
        dataStream.write(lo64, endianess: .littleEndian)
    }

    /// The powers of 10 that a `Double` holds exactly.
    private static let powersOf10: [Double] = [
        1e0, 1e1, 1e2, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11, 1e12, 1e13, 1e14, 1e15, 1e16, 1e17, 1e18, 1e19, 1e20, 1e21, 1e22,
    ]
}
