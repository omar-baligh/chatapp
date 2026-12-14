import { createRemoteJWKSet, type JWTPayload, jwtVerify } from "npm:jose@5.9.6";

const firebaseProjectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "";
const firebaseJwks = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);

export class FirebaseAuthError extends Error {}

export async function verifyFirebaseRequest(
  request: Request,
): Promise<{ uid: string }> {
  if (!firebaseProjectId) {
    throw new Error("FIREBASE_PROJECT_ID is not configured.");
  }

  const authorization = request.headers.get("authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(authorization);
  if (!match) {
    throw new FirebaseAuthError("A Firebase ID token is required.");
  }

  let payload: JWTPayload;
  try {
    ({ payload } = await jwtVerify(match[1], firebaseJwks, {
      issuer: `https://securetoken.google.com/${firebaseProjectId}`,
      audience: firebaseProjectId,
    }));
  } catch (error) {
    console.error("Firebase ID token verification failed:", error);
    throw new FirebaseAuthError("Firebase ID token is invalid or expired.");
  }
  if (typeof payload.sub !== "string" || payload.sub.length === 0) {
    throw new FirebaseAuthError("The Firebase ID token has no user subject.");
  }

  return { uid: payload.sub };
}

export function corsHeaders(): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Content-Type": "application/json",
  };
}

export function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders(),
  });
}
