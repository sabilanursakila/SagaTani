# Push notifications Saga Tani

Function `notifyDeviceActivity` sends an FCM notification when ESP32 creates `logs/{deviceId}/{logId}`. Recipients are the device owner and linked members. Users with `users/{uid}/pengaturan/notifikasi == false` are skipped.

The Flutter app stores FCM tokens at `users/{uid}/fcmTokens/{tokenKey}` after permission is granted. The token key is URL-safe Base64 of the FCM token, so it works as a Realtime Database key.

## Deploy

From the Flutter project folder, sign in to the Firebase account that owns project `sagatani-3091d`, then run:

```sh
firebase use sagatani-3091d
cd functions
npm install
cd ..
firebase deploy --only functions
```

Cloud Functions deployment may require the project to use the Blaze billing plan. Do not place service-account keys in the Flutter app.
