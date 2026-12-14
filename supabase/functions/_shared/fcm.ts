import {
  decodeFirestoreFields,
  getFirestoreDocument,
  getGoogleAccessToken,
  removeFcmToken,
} from "./firebase_rest.ts";

interface NotificationPayload {
  title: string;
  body: string;
}

export async function sendFcmToUsers(
  userIds: string[],
  notification: NotificationPayload,
  data: Record<string, string>,
): Promise<{ sent: number; failed: number }> {
  const projectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "";
  if (!projectId) throw new Error("FIREBASE_PROJECT_ID is not configured.");

  let sent = 0;
  let failed = 0;
  for (const userId of [...new Set(userIds)]) {
    const userDocument = await getFirestoreDocument(`Users/${userId}`);
    const user = decodeFirestoreFields(
      userDocument?.fields as Record<string, unknown> | undefined,
    );
    const tokens = Array.isArray(user.fcmTokens)
      ? [
        ...new Set(user.fcmTokens.filter(
          (token): token is string =>
            typeof token === "string" && token.length > 0,
        )),
      ]
      : [];

    for (const token of tokens) {
      try {
        await sendFcm(projectId, token, notification, data);
        sent++;
      } catch (error) {
        failed++;
        console.error(`FCM delivery failed for user ${userId}:`, error);
        if (error instanceof FcmDeliveryError && error.unregistered) {
          try {
            await removeFcmToken(userId, token);
          } catch (removeError) {
            console.error(
              `Could not remove expired FCM token for ${userId}:`,
              removeError,
            );
          }
        }
      }
    }
  }
  return { sent, failed };
}

async function sendFcm(
  projectId: string,
  token: string,
  notification: NotificationPayload,
  data: Record<string, string>,
): Promise<void> {
  const accessToken = await getGoogleAccessToken();
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification,
          data,
          android: {
            priority: "high",
            notification: {
              channel_id: data.type === "incoming_call"
                ? "incoming_calls"
                : "fcm_default_channel",
            },
          },
          apns: {
            headers: { "apns-priority": "10" },
            payload: { aps: { alert: notification, sound: "default" } },
          },
        },
      }),
    },
  );
  if (!response.ok) {
    const details = await response.text();
    throw new FcmDeliveryError(
      `FCM API returned ${response.status}: ${details}`,
      /UNREGISTERED|registration-token-not-registered/.test(details),
    );
  }
}

class FcmDeliveryError extends Error {
  constructor(
    message: string,
    readonly unregistered: boolean,
  ) {
    super(message);
  }
}
