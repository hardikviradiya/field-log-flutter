# Field Log

An offline shop visit journal for Android and iOS. With Flutter (Dart 3.13.2 or compatible 3.x) and a running emulator or simulator, run `flutter run` from this directory. Select the phone if prompted.

## Try a dropped connection

1. Disable Wi-Fi and cellular data on the emulator. Tap Log visit, enter a shop and pick an outcome. Notes are optional.
2. Save, force-close and reopen the app. The visit should still say Pending.
3. Reconnect. The status should change to Synced. Use the refresh icon to retry immediately.

## How it works

- The form waits for a SQLite insert before closing. The same row serves as the queue entry, so an interruption between saving and sending leaves it pending.
- The list uses local midnight boundaries. Sync includes older days. The pending count covers the entire queue.
- A local stub checks network interface availability and writes a receipt keyed by visit ID. Replaying a receipt replaces it. Only acknowledged visits get marked synced. No data leaves the device. An active Wi-Fi interface without internet can still succeed in this simulation.
- Retries run on launch, resume, connection changes and every 15 seconds while active. There is no background worker.

Run `flutter test` for the SQLite restart and retry test and `flutter analyze` for static checks.

## Next change

Replace the receipt stub with an authenticated API using a stable client-generated UUID per visit. Keep the same UUID across retries so a lost response cannot create duplicate records on the server.
