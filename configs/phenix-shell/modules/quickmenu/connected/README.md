# Connected-device dashboard prototype

This is a demo integrated into the existing Phenix dashboard, not a production device service. It never establishes real connections, reads files, injects input or changes displays.

## Explore

- Overview → Displays → Extend display → Galaxy Tab.
- Overview → Devices → Galaxy Tab → Extend display: same canonical setup view, in Displays.
- Devices → Send files → Android phone: simulated action.
- Offline PC is listed but disabled for task execution. TV cannot extend.
- Start and stop simulated sessions; conflicting mirror/extend sessions on the same target are rejected.
- Back returns to the preceding navigation context, including a different tab.

## Backend boundary

ConnectedPage consumes an injected backend exposing devices, sessions, feedback, start(deviceId, actionId, options), and stop(sessionId). DeviceModel.js contains pure capability and routing queries. The mock provider is deliberately separate; production needs an asynchronous request/result contract, provider availability, explicit remote approval, verified identities, persistent sessions and real errors. The service should be session-global rather than per-screen in production. Transport discovery and selection are not part of the view.

## Verification

Run `node tests/connected-devices-model.test.cjs` (15 assertions). QML runtime, rendering and geometry tests are still required. Existing dashboard components supply theme and layout. The bar is unchanged; entry is via overview, swipe and launcher dashboard tab listing. Bluetooth and Audio stay untouched; cross-domain profiles for those tabs remain future integration. The demo uses standard Qt controls in setup where the exact styled equivalent was not verified. The added overview tiles need a real 1920×1080 and narrow viewport fit check.
