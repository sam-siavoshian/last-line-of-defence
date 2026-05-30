# Playbook: mobile and desktop

For Expo / React Native mobile apps and Electron / Tauri desktop apps. Run the shared machinery (`protocol.md`, `chaos-and-safety.md`, `prod-readiness.md`) too.

## Test the release build, not just dev

The single most common mobile/desktop miss: it works in the dev server and breaks when packaged. Build and run the production/release build, not just `expo start` or `electron .` in dev. Save the build log as an artifact.

## Expo / React Native

- **Build clean.** Run the real build (`eas build`, or `expo prebuild` then a native build, or at least a release JS bundle). Confirm it builds without error from a clean state.
- **Runs on simulator/device.** Launch on a simulator (iOS Simulator or Android emulator) and a real device if reachable. No red-box errors on the main flows.
- **Hermes / release behavior.** Test the release bundle, where minification and Hermes can surface bugs the dev bundle hides.
- **Offline.** Turn off the network. The app degrades cleanly: cached data shows, mutations queue or fail with a clear message, no crash.
- **Permissions.** Camera, location, notifications: the prompt fires, and denial is handled (the app does not crash or soft-lock when permission is refused).
- **Deep links and navigation.** Links route correctly. Back navigation does not corrupt state. The app resumes correctly from background.
- **Bundle size.** Note the bundle size; a large regression is a finding.

For Expo UI patterns and navigation correctness, the `building-native-ui` skill is a useful reference while reviewing.

## Electron / Tauri

- **Build and package.** Produce the packaged app (`electron-builder`, Forge, or `tauri build`). Run the packaged app, not the dev process.
- **IPC security (critical for Electron).** Confirm `contextIsolation` is on, `nodeIntegration` is off, the remote module is not used, and every IPC message from the renderer is validated in the main process. A renderer must not be able to invoke arbitrary main-process behavior. This is the main attack surface; delegate the depth to the `cso` skill and use the `electron` skill for the correct patterns.
- **CSP.** A Content Security Policy is set and the app does not load remote code into a privileged context.
- **Auto-update.** If the app auto-updates, the update is signed and verified, and a bad update does not brick the app. Test the rollback path.
- **File system and native access.** File access is scoped to what the app needs. The app does not expose arbitrary read/write to the renderer.
- **Native crash handling.** A crash is caught and reported, not a silent disappearance.

## Break it

- Kill the network mid-action.
- Background and foreground the app repeatedly.
- Send malformed deep links and malformed IPC messages.
- Low memory / low storage on the device.
- Rotate the device, change system font size and dark mode mid-session.

## Delegate

- IPC and packaging security: the `cso` skill (plus the `electron` skill for patterns).
- Root cause of any failure: the `investigate` skill.
- Native UI flows and screenshots on simulator: use the simulator's own automation where available.

## Durable tests to leave behind

Unit tests for the business logic, component tests for the UI logic, an offline-behavior test, and for Electron an IPC-validation test set. A packaged-build smoke check in CI if the pipeline supports it.
