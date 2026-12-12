const { initializeApp } = require("firebase-admin/app");
const { getDatabase } = require("firebase-admin/database");
const { getMessaging } = require("firebase-admin/messaging");
const { onValueCreated } = require("firebase-functions/v2/database");
const { logger } = require("firebase-functions");

initializeApp({
  databaseURL:
    "https://sagatani-3091d-default-rtdb.asia-southeast1.firebasedatabase.app",
});

const db = getDatabase();

exports.notifyDeviceActivity = onValueCreated(
  {
    ref: "/logs/{deviceId}/{logId}",
    instance: "sagatani-3091d-default-rtdb",
    region: "asia-southeast1",
  },
  async (event) => {
    const { deviceId, logId } = event.params;
    const log = event.data.val() || {};
    const deviceSnapshot = await db.ref(`devices/${deviceId}`).get();
    const device = deviceSnapshot.val() || {};
    const info = device.info || {};
    const userIds = new Set();

    if (typeof info.ownerUid === "string" && info.ownerUid) userIds.add(info.ownerUid);
    for (const [uid, memberDeviceId] of Object.entries(device.members || {})) {
      if (memberDeviceId === deviceId) userIds.add(uid);
    }
    if (userIds.size === 0) {
      logger.info("Tidak ada akun yang terhubung ke perangkat", { deviceId, logId });
      return;
    }

    const recipients = [];
    for (const uid of userIds) {
      const userSnapshot = await db.ref(`users/${uid}`).get();
      const user = userSnapshot.val() || {};
      if (user.pengaturan?.notifikasi === false) continue;
      const tokenSnapshot = await db.ref(`users/${uid}/fcmTokens`).get();
      for (const [tokenKey, tokenData] of Object.entries(tokenSnapshot.val() || {})) {
        const token = typeof tokenData === "string" ? tokenData : tokenData?.token;
        if (typeof token === "string" && token) recipients.push({ uid, tokenKey, token });
      }
    }
    if (recipients.length === 0) {
      logger.info("Tidak ada token push aktif", { deviceId, logId });
      return;
    }

    const sound = String(log.suaraKeluar || "").trim();
    const location = String(log.lokasi || info.lokasi || "Perangkat Saga Tani").trim();
    const title = `Aktivitas baru • ${deviceId}`;
    const body = sound ? `${location} — suara: ${sound}` : `Aktivitas terdeteksi di ${location}`;

    for (let start = 0; start < recipients.length; start += 500) {
      const batch = recipients.slice(start, start + 500);
      const response = await getMessaging().sendEachForMulticast({
        tokens: batch.map((entry) => entry.token),
        notification: { title, body },
        data: { type: "device_activity", deviceId: String(deviceId), logId: String(logId) },
        android: { priority: "high" },
      });
      const cleanup = [];
      response.responses.forEach((result, index) => {
        if (!result.success && [
          "messaging/invalid-registration-token",
          "messaging/registration-token-not-registered",
        ].includes(result.error?.code)) {
          const entry = batch[index];
          cleanup.push(db.ref(`users/${entry.uid}/fcmTokens/${entry.tokenKey}`).remove());
        }
      });
      await Promise.all(cleanup);
      logger.info("Push aktivitas diproses", {
        deviceId,
        successCount: response.successCount,
        failureCount: response.failureCount,
      });
    }
  },
);
