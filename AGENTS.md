# Repository Guidelines

## Project Structure

This macOS menu bar monitor is in the specification stage. The only Swift code currently lives in `tools/`. Read `SPEC.md` for current requirements and `SENSOR_CHECK.md` for hardware findings. Treat `SPEC_PROCESS.md` as design history.

Keep the first release’s app code in two files:

- `App.swift` handles launch, quit, the menu bar, the detail panel, and display preferences.
- `ResourceMonitor.swift` owns CPU, memory, and GPU sampling, update timing, state, and shared data types. Keep measurements independent of presentation.

Keep tests, build configuration, and probes separate. Document app build and launch steps in `README.md` when implemented.

## Local Development

There is no app build target or automated test runner yet. On macOS, run these commands from the repository root to compile and run the five-second, read-only HID probe:

```sh
xcrun swiftc tools/sensor-probe.swift -o /tmp/mac-resource-monitor-sensor-probe
/tmp/mac-resource-monitor-sensor-probe
```

Review `SENSOR_CHECK.md` before using `tools/sensor-activation-probe.swift`. It changes accelerometer and gyroscope reporting settings. Full restoration of the original state remains unverified.

Keep the app and probes offline. Avoid external dependencies, telemetry, and commands requiring `sudo`.

## Swift Style

Follow the probes’ four-space indentation. Use UpperCamelCase for types, lowerCamelCase for functions and properties, and lowercase hyphenated filenames for standalone probes. No formatter or linter is configured.

## Testing

No test framework or coverage threshold is configured. Use fixed inputs to test normal readings, measured zero, missing data, and invalid values. Name tests after the expected behavior, such as `testMissingGPUReadingDoesNotDisplayZero`.

On a Mac, compare readings with Activity Monitor, check that values refresh roughly once per second, and verify that Quit stops monitoring.

## Commits and Pull Requests

This checkout has no Git history to establish a commit convention. Use short imperative subjects such as `Handle missing GPU readings`. In pull requests, describe the change, link relevant issues, and list checks performed and remaining uncertainties. Include screenshots for menu bar changes and the Mac model and macOS version for hardware findings.
