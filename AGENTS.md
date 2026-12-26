# Repository Guidelines

## Project Structure

`NotchMonitor` is an offline, read-only macOS hardware monitor targeting the M2 MacBook Air (Apple Silicon, notch display, macOS 14+, Swift 6.0). Read `macos_r_f_l.md` for the authoritative specification, MVP status, and deferred extension backlog, and `README.md` for build and launch instructions.

The Swift Package Manager manifest (`Package.swift`) enforces architectural boundaries across four product targets:

- `Sources/Core/` (`NotchMonitorCore`): `Foundation`-only domain models (`Models/`), persisted settings & collection profiles (`Settings/`), the 60-entry ring buffer (`Buffer/SnapshotBuffer.swift`), elapsed-time threshold/cooldown alert evaluation (`Alert/AlertEvaluator.swift`), UI-isolation protocols (`Rendering/MonitorRenderer.swift`), and deterministic dummy data (`Dummy/DummySnapshotGenerator.swift`).
- `Sources/Collectors/` (`NotchMonitorCollectors`): Read-only OS and hardware sampling modules (`CPUMetricsCollector`, `MemoryMetricsCollector`, `GPUMetricsCollector`, `DiskMetricsCollector`, `NetworkMetricsCollector`, `BatteryMetricsCollector`, `TemperatureMetricsCollector`, `SensorMetricsCollector`, `ProcessMetricsCollector`, `SelfMetricsCollector`, `IOHIDEventBridge`, and `SystemSnapshotCollector`). Links `IOKit` and `CoreGraphics`.
- `Sources/UI/` (`NotchMonitorUI`): SwiftUI views and presentation stores (`MonitorRenderers.swift`, `NotchCompactView.swift`, `PinnedPanelView.swift`). Depends only on `NotchMonitorCore` so OS APIs cannot leak into the UI layer (F-5.1).
- `Sources/App/` (`NotchMonitor` executable): AppKit lifecycle, non-activating `NSPanel` management (`AppDelegate.swift`), notch geometry (`NotchLayout.swift`), local notifications (`LocalAlertNotifier.swift`), launch-at-login (`LaunchAtLoginController.swift`), and entry point (`main.swift`).

Keep tests in `Tests/CoreTests/` and packaging scripts in `scripts/` (such as `scripts/build-app.sh`, which outputs to `dist/NotchMonitor.app`).

## Architecture Constraints

- **Strictly Read-Only (F-6.1)**: Never add OS or hardware write/control APIs (no fan control, no HID activation writes for accelerometer/gyroscope). Use passive reads only and surface unavailable readings as `nil` (`N/A` / `--` in UI).
- **Zero External Dependencies & Zero Network Transmission (F-8.1)**: Keep `dependencies: []` in `Package.swift`. Do not add telemetry, crash reporting, remote calls, or commands requiring `sudo`.
- **UI Separation (F-5.1)**: Keep `NotchMonitorUI` independent of `NotchMonitorCollectors` and system sampling APIs.
- **Single-Display Scope (R-9 Out of Scope)**: Design for the built-in M2 MacBook Air display unless requirements in `macos_r_f_l.md` change.

## Local Development

Run commands from the repository root on macOS:

```sh
swift test
swift build
swift run NotchMonitor
swift run NotchMonitor -- --dummy
```

To build and launch the `.app` bundle (required for `UserNotifications` local alerts):

```sh
./scripts/build-app.sh
open dist/NotchMonitor.app
```

## Swift Style

Use four-space indentation, `UpperCamelCase` for types, and `lowerCamelCase` for functions and properties. Follow Swift 6 strict concurrency (`Sendable`, `@MainActor` for AppKit/SwiftUI state). Distinguish missing or invalid readings (`nil`) from measured zero (`0.0`). No formatter or linter is configured.

## Testing

Automated tests use Swift Testing (`import Testing`) in `Tests/CoreTests/`:

- `SnapshotBufferTests.swift` (60-entry ring buffer behavior and wrap-around)
- `AlertEvaluatorTests.swift` (elapsed 10-second sustained breaches across 1s/3s/5s/10s cadences, 300-second per-kind cooldown, invalid/missing values)
- `CollectorParsingTests.swift` (pure parsing/formatting helpers for GPU, lid angle, temperature, CPU P/E core ordering, memory pressure, and formatters)
- `SettingsAndProfileTests.swift` (`MonitorSettings` atomic JSON persistence, fallback on corrupt/partial JSON, `CollectionProfile` Low Power / tab / module resolution)
- `LaunchAtLoginTests.swift` (`LaunchAtLoginPolicy` enabled/disabled/requiresApproval/error/unavailable outcome evaluation)

Use fixed inputs to test normal readings, measured zero, missing data, and invalid values (`NaN`, out-of-range, negative). Name tests after expected behavior, such as `testMissingGPUReadingDoesNotDisplayZero`.

On a Mac, verify manually by comparing readings against Activity Monitor, confirming roughly 1-second refresh cadence, checking notch alignment and pin/unpin toggling, testing local notifications via the bundled `.app`, and verifying that Quit stops monitoring.

## Commits and Pull Requests

Use short imperative commit subjects such as `Handle missing GPU readings`. In pull requests, describe the change, link relevant issues, and list checks performed and remaining uncertainties. Include screenshots for notch or panel UI changes and the Mac model and macOS version for hardware findings.
