import { createClient } from "npm:@supabase/supabase-js@2";
import {
  decodeFirestoreFields,
  getFirestoreDocument,
} from "../_shared/firebase_rest.ts";
import {
  corsHeaders,
  FirebaseAuthError,
  jsonResponse,
  verifyFirebaseRequest,
} from "../_shared/firebase_auth.ts";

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
    const receiverIds = Array.isArray(body.receiver_ids)
      ? [
        ...new Set(body.receiver_ids.filter(
          (value: unknown): value is string =>
            typeof value === "string" && value.length > 0 && value !== uid,
        )),
      ]
      : [];
    const isGroupCall = body.is_group_call === true;
    const groupId = typeof body.group_id === "string" ? body.group_id : null;
    const conversationId = typeof body.conversation_id === "string"
      ? body.conversation_id
      : "";
    const callType = typeof body.call_type === "string" ? body.call_type : "";

    if (
      receiverIds.length === 0 ||
      !conversationId ||
      !["audio", "video"].includes(callType)
    ) {
      throw new RequestError("Invalid call invitation.", 400);
    }
    if (isGroupCall !== (groupId !== null)) {
      throw new RequestError("Group call metadata is inconsistent.", 400);
    }
    if (groupId?.includes("/")) {
      throw new RequestError("Invalid group ID.", 400);
    }
    if (!isGroupCall && receiverIds.length !== 1) {
      throw new RequestError("A direct call must have one recipient.", 400);
    }

    const googleUserDocument = await getFirestoreDocument(`Users/${uid}`);
    if (!googleUserDocument) {
      throw new RequestError("Firebase user profile was not found.", 404);
    }
    const caller = decodeFirestoreFields(
      googleUserDocument.fields as Record<string, unknown> | undefined,
    );

    let receiverName = String(body.receiver_name ?? "Receiver");
    let receiverPhoto = typeof body.receiver_photo === "string"
      ? body.receiver_photo
      : null;
    if (isGroupCall) {
      const groupDocument = await getFirestoreDocument(
        `chat_rooms/${groupId}`,
      );
      if (!groupDocument) {
        throw new RequestError("Group chat was not found.", 404);
      }
      const group = decodeFirestoreFields(
        groupDocument.fields as Record<string, unknown> | undefined,
      );
      const members = Array.isArray(group.participants)
        ? group.participants.filter(
          (member): member is string => typeof member === "string",
        )
        : [];
      if (
        group.type !== "group" ||
        !members.includes(uid) ||
        receiverIds.some((receiverId) => !members.includes(receiverId))
      ) {
        throw new RequestError(
          "Caller and invitees must be members of the group.",
          403,
        );
      }
      receiverName = typeof group.groupName === "string"
        ? group.groupName
        : "Group";
      receiverPhoto = null;
    } else {
      const receiverDocument = await getFirestoreDocument(
        `Users/${receiverIds[0]}`,
      );
      if (!receiverDocument) {
        throw new RequestError("Call recipient was not found.", 404);
      }
      const receiver = decodeFirestoreFields(
        receiverDocument.fields as Record<string, unknown> | undefined,
      );
      receiverName = typeof receiver.displayName === "string"
        ? receiver.displayName
        : receiverName;
      receiverPhoto = typeof receiver.photoURL === "string"
        ? receiver.photoURL
        : receiverPhoto;
    }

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
      .insert({
        caller_id: uid,
        receiver_id: isGroupCall ? "" : receiverIds[0],
        receiver_ids: receiverIds,
        conversation_id: conversationId,
        group_id: groupId,
        is_group_call: isGroupCall,
        call_type: callType,
        status: "ringing",
        expires_at: new Date(Date.now() + 45_000).toISOString(),
        caller_name:
          (typeof caller.displayName === "string" && caller.displayName) ||
          (typeof caller.email === "string" && caller.email) ||
          uid,
        caller_photo: typeof caller.photoURL === "string"
          ? caller.photoURL
          : null,
        receiver_name: receiverName,
        receiver_photo: receiverPhoto,
        participants: [uid, ...receiverIds],
      })
      .select()
      .single();
    if (error) {
      console.error("Supabase call insert failed:", error);
      throw new Error("Could not create the call record.");
    }
    return jsonResponse(call);
  } catch (error) {
    const status = error instanceof RequestError
      ? error.status
      : error instanceof FirebaseAuthError
      ? 401
      : 500;
    if (
      !(error instanceof RequestError) && !(error instanceof FirebaseAuthError)
    ) {
      console.error("Call creation failed:", error);
    }
    return jsonResponse(
      {
        error: error instanceof Error ? error.message : "Call creation failed.",
      },
      status,
    );
  }
});
