# ``OleAutomationDataTypes``

Swift types for the OLE Automation data types defined in [MS-OAUT], read from binary data.

## Overview

Each value type here reads itself from a `DataStream`, throwing instead of reading past the end of the data, writes itself to an `OutputDataStream`, and converts to a Swift value. [MS-OAUT](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-oaut) defines the formats.

```swift
var stream = DataStream(data)
let modified = try DATE(dataStream: &stream)
print(modified.dateValue)                   // a Date

let type = try VARTYPE(dataStream: &stream)
print(type.type, type.isArray)              // Optional(i2) true
```

Every type is `Sendable`.

## Topics

### Values

- ``DATE``
- ``CURRENCY``
- ``DECIMAL``
- ``VARIANT_BOOL``

### Variant types

- ``VARTYPE``
- ``VARENUM``

### Type library flags

- ``LIBFLAGS``
- ``VARFLAGS``
