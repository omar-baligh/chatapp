import { getApps, initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { defineSecret } from "firebase-functions/params";
import { AccessToken } from "livekit-server-sdk";

if (getApps().length === 0) {
  initializeApp();
}

const firestore = getFirestore();
const liveKitApiKey = defineSecret("LIVEKIT_API_KEY");
const liveKitApiSecret = defineSecret("LIVEKIT_API_SECRET");
const liveKitServerUrl = defineSecret("LIVEKIT_URL");

// LiveKit Access Token Generation Function
export const generateLiveKitToken = onCall(
  { secrets: [liveKitApiKey, liveKitApiSecret, liveKitServerUrl] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "User must be authenticated to request a LiveKit token."
      );
    }

    const uid = request.auth.uid;
    const { callId, roomName } = request.data as {
      callId?: string;
      roomName?: string;
    };

    if (!callId || !roomName) {
      throw new HttpsError(
        "invalid-argument",
        "Both 'callId' and 'roomName' parameters are required."
      );
    }

    const callDoc = await firestore.collection("calls").doc(callId).get();
    if (!callDoc.exists) {
      throw new HttpsError("not-found", `Call record '${callId}' not found.`);
    }

    const callData = callDoc.data();
    const callerId = callData?.callerId;
    const receiverId = callData?.receiverId;
    const callRoomName = callData?.roomName;
    const callStatus = callData?.status;
    const participants: string[] = callData?.participants || [];

    if (callRoomName !== roomName) {
      throw new HttpsError(
        "permission-denied",
        "The requested room does not match this call record."
      );
    }

    if (callStatus !== "ringing" && callStatus !== "accepted") {
      throw new HttpsError(
        "failed-precondition",
        "This call is no longer active."
      );
    }

    const isAuthorized =
      uid === callerId ||
      uid === receiverId ||
      participants.includes(uid);

    if (!isAuthorized) {
      throw new HttpsError(
        "permission-denied",
        "You are not an authorized participant in this call."
      );
    }

    const apiKey = liveKitApiKey.value();
    const apiSecret = liveKitApiSecret.value();
    const livekitUrl = liveKitServerUrl.value();

    if (!apiKey || !apiSecret || !livekitUrl) {
      throw new HttpsError(
        "internal",
        "LiveKit server credentials are not configured on the backend."
      );
    }

    const userDoc = await firestore.collection("Users").doc(uid).get();
    const userData = userDoc.data();
    const participantName =
      userData?.displayName || userData?.email || uid;

    const at = new AccessToken(apiKey, apiSecret, {
      identity: uid,
      name: participantName,
      ttl: "1h",
    });
    at.addGrant({
      roomJoin: true,
      room: roomName,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    });

    const token = await at.toJwt();

    return {
      serverUrl: livekitUrl,
      token,
      roomName,
    };
  },
);

export const expireMissedCalls = onSchedule("every 1 minutes", async () => {
  const cutoff = FieldValue.serverTimestamp();
  const callsSnapshot = await firestore
    .collection("calls")
    .where("status", "==", "ringing")
    .get();

  const now = Date.now();
  const batch = firestore.batch();
  let changed = 0;

  callsSnapshot.forEach((callDoc) => {
    const data = callDoc.data();
    const createdAt = data.createdAt?.toMillis?.();
    const expiresAt = data.expiresAt?.toMillis?.();
    const isExpired = typeof expiresAt === "number"
      ? expiresAt <= now
      : typeof createdAt === "number" && createdAt + 45_000 <= now;

    if (isExpired) {
      changed++;
      batch.update(callDoc.ref, {
        status: "missed",
        endedAt: cutoff,
        updatedAt: cutoff,
      });
    }
  });

  if (changed > 0) {
    await batch.commit();
  }
});

export const notifyOnIncomingCall = onDocumentCreated(
  "calls/{callId}",
  async (event) => {
    const call = event.data?.data();
    if (!call || call.status !== "ringing") return;

    const callerId =
      typeof call.callerId === "string" ? call.callerId : "";
    const receiverIds: string[] = call.isGroupCall === true
      ? Array.isArray(call.receiverIds)
        ? [...new Set(
            call.receiverIds.filter(
              (uid): uid is string =>
                typeof uid === "string" && uid.length > 0 && uid !== callerId,
            ),
          )]
        : []
      : typeof call.receiverId === "string" && call.receiverId.length > 0
        ? [call.receiverId]
        : [];
    if (receiverIds.length === 0) return;

    const callerName =
      typeof call.callerName === "string" && call.callerName.trim()
        ? call.callerName.trim()
        : "Someone";
    const callType =
      call.callType === "video" ? "video" : "audio";
    const groupName =
      typeof call.receiverName === "string" && call.receiverName.trim()
        ? call.receiverName.trim()
        : "Group";
    const notificationTitle = call.isGroupCall === true
      ? `Incoming ${callType} group call`
      : `Incoming ${callType} call`;
    const notificationBody = call.isGroupCall === true
      ? `${callerName} · ${groupName}`
      : callerName;

    for (const receiverId of receiverIds) {
      const userSnapshot = await firestore.collection("Users").doc(receiverId).get();
      const tokenValue: unknown = userSnapshot.data()?.fcmTokens;
      if (!Array.isArray(tokenValue)) continue;

      const tokens = [...new Set(
        tokenValue.filter(
          (token): token is string =>
            typeof token === "string" && token.length > 0,
        ),
      )];
      if (tokens.length === 0) continue;

      for (let offset = 0; offset < tokens.length; offset += 500) {
        const tokenBatch = tokens.slice(offset, offset + 500);
        const response = await getMessaging().sendEachForMulticast({
          tokens: tokenBatch,
          notification: {
            title: notificationTitle,
            body: notificationBody,
          },
          data: {
            type: "incoming_call",
            callId: event.params.callId,
            callerId,
            callType,
            conversationId:
              typeof call.conversationId === "string"
                ? call.conversationId
                : "",
          },
          android: {
            priority: "high",
            notification: {
              channelId: "fcm_default_channel",
            },
          },
          apns: {
            headers: { "apns-priority": "10" },
            payload: {
              aps: {
                alert: {
                  title: notificationTitle,
                  body: notificationBody,
                },
                sound: "default",
              },
            },
          },
        });

        const expiredTokens: string[] = [];
        response.responses.forEach((result, index) => {
          if (result.success) return;
          if (
            result.error?.code ===
            "messaging/registration-token-not-registered"
          ) {
            expiredTokens.push(tokenBatch[index]);
          } else {
            console.error(
              `Unable to send call notification to ${receiverId}:`,
              result.error,
            );
          }
        });

        if (expiredTokens.length > 0) {
          await userSnapshot.ref.update({
            fcmTokens: FieldValue.arrayRemove(...expiredTokens),
          });
        }
      }
    }
  },
);

export const notifyOnNewMessage = onDocumentCreated(
  "chat_rooms/{chatRoomId}/messages/{messageId}",
  async (event) => {
    const message = event.data?.data();
    if (!message) return;

    const senderId = message.senderID;
    const chatRoomId = event.params.chatRoomId;
    const roomSnapshot = await firestore
      .collection("chat_rooms")
      .doc(chatRoomId)
      .get();
    const room = roomSnapshot.data();
    const isGroupChat = room?.type === "group";

    const recipientIds = new Set<string>();
    if (isGroupChat) {
      const participants: unknown = room?.participants;
      if (Array.isArray(participants)) {
        for (const participant of participants) {
          if (typeof participant === "string" && participant !== senderId) {
            recipientIds.add(participant);
          }
        }
      }
    } else if (
      typeof message.receiverID === "string" &&
      message.receiverID !== senderId
    ) {
      recipientIds.add(message.receiverID);
    }

    const senderName =
      typeof message.senderName === "string" && message.senderName.trim()
        ? message.senderName.trim()
        : typeof message.senderEmail === "string"
          ? message.senderEmail.split("@")[0]
          : "Someone";
    const title = isGroupChat
      ? `${typeof room?.groupName === "string" ? room.groupName : "Group"} - ${senderName}`
      : senderName;
    const body =
      typeof message.message === "string" ? message.message.slice(0, 160) : "";

    for (const recipientId of recipientIds) {
      const userRef = firestore.collection("Users").doc(recipientId);
      const userSnapshot = await userRef.get();
      const tokenValue: unknown = userSnapshot.data()?.fcmTokens;
      if (!Array.isArray(tokenValue)) continue;

      const tokens = [...new Set(
        tokenValue.filter(
          (token): token is string =>
            typeof token === "string" && token.length > 0,
        ),
      )];
      for (let offset = 0; offset < tokens.length; offset += 500) {
        const tokenBatch = tokens.slice(offset, offset + 500);
        const response = await getMessaging().sendEachForMulticast({
          tokens: tokenBatch,
          notification: { title, body },
          data: {
            chatRoomId,
            messageId: event.params.messageId,
            isGroupChat: String(isGroupChat),
          },
          android: { priority: "high" },
          apns: { payload: { aps: { sound: "default" } } },
        });

        const expiredTokens: string[] = [];
        response.responses.forEach((result, index) => {
          if (result.success) return;
          if (
            result.error?.code ===
            "messaging/registration-token-not-registered"
          ) {
            expiredTokens.push(tokenBatch[index]);
          } else {
            console.error(
              `Unable to send message notification to ${recipientId}:`,
              result.error,
            );
          }
        });

        if (expiredTokens.length > 0) {
          await userRef.update({
            fcmTokens: FieldValue.arrayRemove(...expiredTokens),
          });
        }
      }
    }
  },
);
