//
//  VARIANT_BOOL.swift
//  
//
//  Created by Hugh Bellamy on 03/11/2020.
//

import DataStream

/// [MS-OAUT] 2.2.27 VARIANT_BOOL
/// The VARIANT_BOOL type specifies Boolean values.
/// This type is declared as follows:
/// typedef short VARIANT_BOOL;
/// The values MUST be defined as:
/// VARIANT_TRUE 0xFFFF MUST indicate a Boolean value of TRUE.
/// VARIANT_FALSE 0x0000 MUST indicate a Boolean value of FALSE.
/// Other values are kept as they are and count as TRUE, because some programs write 1 instead of VARIANT_TRUE.
public struct VARIANT_BOOL: Hashable, Sendable {
    public let rawValue: Int16

    public init(rawValue: Int16) {
        self.rawValue = rawValue
    }

    public init(_ value: Bool) {
        self.rawValue = Int16(bitPattern: value ? VARIANT_TRUE : VARIANT_FALSE)
    }

    public init(dataStream: inout DataStream) throws {
        self.rawValue = try dataStream.read(endianess: .littleEndian)
    }

    public var boolValue: Bool {
        return rawValue != VARIANT_FALSE
    }

    /// Writes the value as a little-endian 16-bit integer.
    public func write(to dataStream: inout OutputDataStream) {
        dataStream.write(rawValue, endianess: .littleEndian)
    }
}

public let VARIANT_TRUE: UInt16 = 0xFFFF
public let VARIANT_FALSE: UInt16 = 0x0000
