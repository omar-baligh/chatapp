import { AccessToken } from "npm:livekit-server-sdk@2.9.0";
import { createClient } from "npm:@supabase/supabase-js@2";
import {
  corsHeaders,
  FirebaseAuthError,
  jsonResponse,
  verifyFirebaseRequest,
} from "../_shared/firebase_auth.ts";

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders() });
  }
  if (request.method !== "POST") {
    return jsonResponse({ error: "POST is required." }, 405);
  }

  try {
    const { uid } = await verifyFirebaseRequest(request);
    const parsed = await request.json();
    if (
      typeof parsed !== "object" || parsed === null || Array.isArray(parsed)
    ) {
      return jsonResponse({ error: "JSON object body is required." }, 400);
    }
    const body = parsed as Record<string, unknown>;
    const callId = typeof body.callId === "string" ? body.callId : "";
    const requestedRoomName = typeof body.roomName === "string"
      ? body.roomName
      : "";
    if (!callId || !requestedRoomName) {
      return jsonResponse(
        { error: "callId and roomName are required." },
        400,
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const apiKey = Deno.env.get("LIVEKIT_API_KEY");
    const apiSecret = Deno.env.get("LIVEKIT_API_SECRET");
    const serverUrl = Deno.env.get("LIVEKIT_URL");
    if (
      !supabaseUrl || !serviceRoleKey || !apiKey || !apiSecret || !serverUrl
    ) {
      throw new Error("Supabase or LiveKit server secrets are not configured.");
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: call, error } = await supabase
      .from("calls")
      .select(
        "caller_id, receiver_ids, participants, room_name, status, caller_name, receiver_name",
      )
      .eq("id", callId)
      .maybeSingle();
    if (error) throw error;
    if (!call) return jsonResponse({ error: "Call not found." }, 404);
    if (
      call.room_name !== requestedRoomName ||
      !call.participants.includes(uid)
    ) {
      return jsonResponse(
        { error: "Not an authorized call participant." },
        403,
      );
    }
    if (!["ringing", "accepted"].includes(call.status)) {
      return jsonResponse({ error: "Call is no longer active." }, 409);
    }

    const token = new AccessToken(apiKey, apiSecret, {
      identity: uid,
      name: uid === call.caller_id ? call.caller_name : call.receiver_name,
      ttl: "1h",
    });
    token.addGrant({
      roomJoin: true,
      room: call.room_name,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    });
    return jsonResponse({
      serverUrl,
      token: await token.toJwt(),
      roomName: call.room_name,
    });
  } catch (error) {
    if (!(error instanceof FirebaseAuthError)) {
      console.error("LiveKit token request failed:", error);
    }
    return jsonResponse(
      {
        error: error instanceof Error ? error.message : "Token request failed.",
      },
      error instanceof FirebaseAuthError ? 401 : 500,
    );
  }
});
