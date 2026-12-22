//
//  VARTYPE.swift
//

import DataStream

/// The value of a vt field ([MS-OAUT] 2.2.7 and 2.2.29.2): a type, optionally combined with VT_ARRAY and VT_BYREF.
/// typedef unsigned short VARTYPE;
public struct VARTYPE: Hashable, Sendable {
    public let rawValue: UInt16

    public init(rawValue: UInt16) {
        self.rawValue = rawValue
    }

    public init(_ type: VARENUM, isArray: Bool = false, isByRef: Bool = false) {
        self.rawValue = type.rawValue | (isArray ? VARENUM.array.rawValue : 0) | (isByRef ? VARENUM.byRef.rawValue : 0)
    }

    public init(dataStream: inout DataStream) throws {
        self.rawValue = try dataStream.read(endianess: .littleEndian)
    }

    /// The type without its flags, or nil if [MS-OAUT] doesn't define it.
    public var type: VARENUM? {
        return VARENUM(rawValue: rawValue & 0x0FFF)
    }

    /// Whether VT_ARRAY is set: the value is a SAFEARRAY of `type`.
    public var isArray: Bool {
        return rawValue & VARENUM.array.rawValue != 0
    }

    /// Whether VT_BYREF is set: the value is a reference to `type`.
    public var isByRef: Bool {
        return rawValue & VARENUM.byRef.rawValue != 0
    }

    /// Writes the value as a little-endian 16-bit integer.
    public func write(to dataStream: inout OutputDataStream) {
        dataStream.write(rawValue, endianess: .littleEndian)
    }
}
