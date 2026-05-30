# Playbook: hardware, embedded, IoT, boards, AR, sensors

For Raspberry Pi, microcontrollers and boards (ESP32, RP2040, Arduino, STM32), IoT devices, AR glasses, and sensor systems. Hardware is the literal "fighter jet" case: a bug can brick a device, lose field data, or, if the system has actuators or power output, hurt someone. Run the shared machinery (`protocol.md`, `chaos-and-safety.md`, `prod-readiness.md`) too.

## Physical safety first (read before any test)

- If the system drives a motor, relay, heater, high voltage, laser, or any actuator: do not run a test that energizes it without a confirmed safe rig, with no person or property in the path. Ask the user to confirm the rig before any actuation test. State this in the report.
- Never flash untested firmware to the only device, or to a device in the field. Use a dedicated dev unit.
- Over-the-air updates must have a verified rollback (A/B partitions, a watchdog that reverts a bad image). A bad OTA that bricks a fielded device is the worst-case outcome. Test the rollback explicitly, or mark it a critical gap.

## Device-in-the-loop vs simulation

- If a real dev device is reachable (over USB, serial, BLE, or the network), run hardware-in-the-loop: flash, run, and observe real behavior. Capture serial/console output as the artifact.
- If no device is reachable, use the emulator or simulator (QEMU for some boards, the vendor simulator, or the AR glasses simulator), do static analysis of the timing and resource math, and record that real-device testing is an open gap. Simulation is not proof; it is a partial check with a named gap.

## Firmware / boards

- **Flash and boot.** Flash the build, confirm it boots, and confirm the watchdog is configured so a hang resets the device.
- **Power loss mid-write.** Cut power while writing to flash or EEPROM. Confirm the device recovers and does not corrupt its config or brick. This is the embedded equivalent of crash-mid-write.
- **Timing and real-time deadlines.** If the code has hard deadlines (an interrupt that must complete in N microseconds, a control loop at a fixed rate), measure that it holds under load, not just at idle.
- **Memory constraints.** No heap fragmentation over long runs, no stack overflow on the deepest call path. On constrained parts, confirm the build fits flash and RAM with headroom.
- **Bus errors and recovery.** I2C, SPI, UART: inject a disconnect or a noisy line. Confirm the driver recovers or fails cleanly instead of hanging forever.

## IoT / connectivity

- **Connection drop and reconnect.** Drop WiFi/cellular/BLE. Confirm the device buffers or queues, reconnects with backoff, and does not lose data or spin.
- **Clock and time.** The device handles clock sync, drift, and a wrong RTC without breaking time-based logic.
- **Security.** No default credentials, TLS for network traffic, the device cannot be trivially taken over. Delegate the depth to the `cso` skill.
- **Power and thermal.** Battery drain on the real workload is acceptable; the device does not overheat under sustained load.

## AR glasses (Even Realities and similar)

The user builds for AR glasses via the evenhub SDK. Use the existing skills as the authority on the SDK and testing:

- `everything-evenhub:test-with-simulator` and `everything-evenhub:simulator-automation` for running and driving the simulator.
- `everything-evenhub:glasses-ui`, `everything-evenhub:font-measurement`, and `everything-evenhub:design-guidelines` for HUD correctness (text fits, renders, and is legible on the lens).
- `everything-evenhub:device-features`, `everything-evenhub:handle-input`, and `everything-evenhub:background-state` for input, device features, and lifecycle.

Test matrix for an AR app:

- HUD renders correctly: text fits the lens, does not overflow, is legible. Use the font-measurement skill to verify, do not eyeball it.
- Input handling: gestures, taps, and voice are handled, including rapid and malformed input.
- BLE connection drop and reconnect: the glasses disconnect; the app degrades cleanly and reconnects.
- Latency budget: HUD updates land within the budget so the display does not lag the world.
- Background and lifecycle: the app handles being backgrounded and resumed, and clears the HUD when it should (the HUD auto-clears, so verify nothing is left stuck on the lens).
- Graceful degradation when the device disconnects mid-session.

## Sensors

- **Range and validity.** Reject out-of-range readings. Handle NaN and the sensor's error value.
- **Stuck sensor.** A sensor that returns the same value forever is a failure mode: confirm the code detects a frozen reading rather than trusting it.
- **Noise and calibration.** Filtering behaves; calibration is applied; units are correct (a units bug is a classic field failure).

## Delegate

- Device and network security: the `cso` skill.
- Root cause of any failure: the `investigate` skill.
- AR SDK specifics: the `everything-evenhub:*` skills above.

## Durable tests to leave behind

Host-side unit tests for the logic that can run off-device (parsing, state machines, sensor math) with hardware mocked, plus a documented hardware-in-the-loop checklist for the parts that need a real device. Where a check can only be done on hardware, the durable artifact is the checklist and the last captured device log, with the gap noted.
