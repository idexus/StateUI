// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The model's days, times and zone names, seen by `import StateUI` alone: the four types and nothing else of the
// module declaring them, whose C library an application imports by its own name.
// Design: docs/design/foundation/c-library.md#the-models-types
@_exported import struct StateUIFoundation.LocalDate
@_exported import struct StateUIFoundation.LocalDateTime
@_exported import struct StateUIFoundation.LocalTime
@_exported import struct StateUIFoundation.TimeZoneName
