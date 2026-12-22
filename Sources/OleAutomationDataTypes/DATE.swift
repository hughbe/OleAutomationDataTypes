//
//  DATE.swift
//  
//
//  Created by Hugh Bellamy on 03/11/2020.
//

import DataStream
import Foundation
import WindowsDataTypes

/// [MS-OAUT] 2.2.25 DATE
/// DATE is a type that specifies date and time information. It is represented as an 8-byte floating-point number.
/// This type is declared as follows:
/// typedef double DATE;
/// The date information is represented by whole-number increments, starting with December 30, 1899 midnight as time zero. The time information
/// is represented by the fraction of a day since the preceding midnight. For example, 6:00 A.M. on January 4, 1900 would be represented by the
/// value 5.25 (5 and 1/4 of a day past December 30, 1899).
public struct DATE: Hashable, Sendable {
    /// The days from December 30, 1899 midnight. The fraction is the time of day and always counts forward from midnight, so -1.25 is
    /// 6:00 A.M. on December 29, 1899.
    public let rawValue: Double

    /// Returns nil if `rawValue` isn't a date from January 1, 100 to December 31, 9999, which are the dates that Windows accepts.
    public init?(rawValue: Double) {
        // -657434 is January 1, 100. Its times of day run down to, but don't include, -657435.
        guard rawValue > -657435 && rawValue < 2958466 else {
            return nil
        }
        self.rawValue = rawValue
    }

    /// Returns nil if `date` isn't from January 1, 100 to December 31, 9999 UTC.
    public init?(_ date: Date) {
        let days = date.timeIntervalSinceReferenceDate / 86400 + DATE.daysTo2001
        let wholeDays = days.rounded(.down)
        self.init(rawValue: wholeDays < 0 ? wholeDays - (days - wholeDays) : days)
    }

    public init(dataStream: inout DataStream) throws {
        guard let value = DATE(rawValue: try dataStream.readDouble(endianess: .littleEndian)) else {
            throw WindowsDataTypesError.corrupted
        }
        self = value
    }

    /// The date and time as a `Date`. A DATE has no time zone, so this reads it as UTC.
    public var dateValue: Date {
        let wholeDays = rawValue.rounded(.towardZero)
        let fraction = abs(rawValue - wholeDays)
        return Date(timeIntervalSinceReferenceDate: (wholeDays - DATE.daysTo2001) * 86400 + fraction * 86400)
    }

    /// Writes the value as a little-endian 64-bit floating-point number.
    public func write(to dataStream: inout OutputDataStream) {
        dataStream.write(rawValue, endianess: .littleEndian)
    }

    /// The days from December 30, 1899 to January 1, 2001, which `Date` counts from.
    private static let daysTo2001: Double = 36892
}
