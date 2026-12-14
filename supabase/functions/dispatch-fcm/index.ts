import { createClient } from "npm:@supabase/supabase-js@2";
import {
  corsHeaders,
  FirebaseAuthError,
  jsonResponse,
  verifyFirebaseRequest,
} from "../_shared/firebase_auth.ts";
import {
  decodeFirestoreFields,
  getFirestoreDocument,
} from "../_shared/firebase_rest.ts";
import { sendFcmToUsers } from "../_shared/fcm.ts";

class RequestError extends Error {
  constructor(
    message: string,
    readonly status: number,
  ) {
    super(message);
  }
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders() });
  }
  if (request.method !== "POST") {
    return jsonResponse({ error: "POST is required." }, 405);
  }

  try {
    const { uid } = await verifyFirebaseRequest(request);
    let body: Record<string, unknown>;
    try {
      const parsed = await request.json();
      if (
        typeof parsed !== "object" || parsed === null || Array.isArray(parsed)
      ) {
        throw new RequestError("JSON object body is required.", 400);
      }
      body = parsed as Record<string, unknown>;
    } catch (error) {
      if (error instanceof RequestError) throw error;
      throw new RequestError("Request body must be valid JSON.", 400);
    }
    const type = body.type;
    let recipientIds: string[] = [];
    let title = "";
    let message = "";
    let data: Record<string, string>;

    if (type === "incoming_call") {
      const callId = typeof body.callId === "string" ? body.callId : "";
      if (!callId) throw new RequestError("callId is required.", 400);

      const supabaseUrl = Deno.env.get("SUPABASE_URL");
      const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
      if (!supabaseUrl || !serviceRoleKey) {
        throw new Error("Supabase server credentials are not configured.");
      }
      const supabase = createClient(supabaseUrl, serviceRoleKey, {
        auth: { autoRefreshToken: false, persistSession: false },
      });
      const { data: call, error } = await supabase
        .from("calls")
        .select(
          "caller_id, receiver_ids, conversation_id, caller_name, receiver_name, call_type, is_group_call, status, expires_at",
        )
        .eq("id", callId)
        .maybeSingle();
      if (error) throw error;
      if (!call) throw new RequestError("Call not found.", 404);
      if (call.caller_id !== uid) {
        throw new RequestError("Only the caller can send the ring push.", 403);
      }
      if (
        call.status !== "ringing" ||
        new Date(call.expires_at).getTime() <= Date.now()
      ) {
        throw new RequestError("Call is no longer ringing.", 409);
      }

      recipientIds = call.receiver_ids.filter(
        (receiverId: string) => receiverId !== uid,
      );
      title = call.is_group_call
        ? `Incoming ${call.call_type} group call`
        : `Incoming ${call.call_type} call`;
      const callerName = call.caller_name || "Someone";
      message = call.is_group_call
        ? `${callerName} · ${call.receiver_name || "Group"}`
        : callerName;
      data = {
        type: "incoming_call",
        callId,
        callerId: uid,
        callType: call.call_type,
        conversationId: call.conversation_id,
      };
    } else if (type === "new_message") {
      const chatRoomId = typeof body.chatRoomId === "string"
        ? body.chatRoomId
        : "";
      const messageId = typeof body.messageId === "string"
        ? body.messageId
        : "";
      if (!chatRoomId || !messageId) {
        throw new RequestError("chatRoomId and messageId are required.", 400);
      }

      const [roomDocument, messageDocument] = await Promise.all([
        getFirestoreDocument(`chat_rooms/${chatRoomId}`),
        getFirestoreDocument(`chat_rooms/${chatRoomId}/messages/${messageId}`),
      ]);
      if (!roomDocument || !messageDocument) {
        throw new RequestError("Chat room or message was not found.", 404);
      }
      const room = decodeFirestoreFields(
        roomDocument.fields as Record<string, unknown> | undefined,
      );
      const chatMessage = decodeFirestoreFields(
        messageDocument.fields as Record<string, unknown> | undefined,
      );
      const members = Array.isArray(room.participants)
        ? room.participants.filter(
          (member): member is string => typeof member === "string",
        )
        : [];
      if (
        !members.includes(uid) ||
        chatMessage.senderID !== uid
      ) {
        throw new RequestError("Not authorized to notify this chat.", 403);
      }

      recipientIds = members.filter((member) => member !== uid);
      const senderName = typeof chatMessage.senderName === "string" &&
          chatMessage.senderName.trim()
        ? chatMessage.senderName.trim()
        : typeof chatMessage.senderEmail === "string"
        ? chatMessage.senderEmail.split("@")[0]
        : "New message";
      title = senderName;
      message = (
        typeof chatMessage.message === "string" && chatMessage.message
          ? chatMessage.message
          : "Sent you a message"
      ).slice(0, 500);
      data = {
        type: "new_message",
        chatRoomId,
        senderId: uid,
        message,
      };
    } else {
      throw new RequestError("Unsupported notification type.", 400);
    }

    const result = await sendFcmToUsers(
      recipientIds,
      { title, body: message },
      data,
    );
    return jsonResponse(result);
  } catch (error) {
    const status = error instanceof RequestError
      ? error.status
      : error instanceof FirebaseAuthError
      ? 401
      : 500;
    if (
      !(error instanceof RequestError) && !(error instanceof FirebaseAuthError)
    ) {
      console.error("FCM dispatch failed:", error);
    }
    return jsonResponse(
      {
        error: error instanceof Error ? error.message : "FCM dispatch failed.",
      },
      status,
    );
  }
});
