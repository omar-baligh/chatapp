import { importPKCS8, SignJWT } from "npm:jose@5.9.6";

const firebaseProjectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "";
let cachedAccessToken: string | null = null;
let cachedAccessTokenExpiresAt = 0;

interface FirebaseServiceAccount {
  client_email: string;
  private_key: string;
  project_id: string;
}

export async function getGoogleAccessToken(): Promise<string> {
  const currentAccessToken = cachedAccessToken;
  if (
    currentAccessToken &&
    Date.now() < cachedAccessTokenExpiresAt - 60_000
  ) {
    return currentAccessToken;
  }

  const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!serviceAccountJson) {
    throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON is not configured.");
  }

  let serviceAccount: FirebaseServiceAccount;
  try {
    serviceAccount = JSON.parse(serviceAccountJson) as FirebaseServiceAccount;
  } catch {
    throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON is not valid JSON.");
  }
  if (
    !serviceAccount.client_email ||
    !serviceAccount.private_key ||
    serviceAccount.project_id !== firebaseProjectId
  ) {
    throw new Error(
      "The Firebase service account does not match FIREBASE_PROJECT_ID.",
    );
  }

  const issuedAt = Math.floor(Date.now() / 1000);
  const privateKey = await importPKCS8(
    serviceAccount.private_key.replace(/\\n/g, "\n"),
    "RS256",
  );
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/datastore " +
      "https://www.googleapis.com/auth/firebase.messaging",
  })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(serviceAccount.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(issuedAt)
    .setExpirationTime(issuedAt + 3600)
    .sign(privateKey);

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || typeof result.access_token !== "string") {
    console.error("Google OAuth token request failed:", result);
    throw new Error("Could not obtain a Google API access token.");
  }

  const accessToken = result.access_token as string;
  cachedAccessToken = accessToken;
  cachedAccessTokenExpiresAt = Date.now() +
    Number(result.expires_in ?? 3600) * 1000;
  return accessToken;
}

export async function getFirestoreDocument(
  documentPath: string,
): Promise<Record<string, unknown> | null> {
  const token = await getGoogleAccessToken();
  const encodedPath = documentPath
    .split("/")
    .map((segment) => encodeURIComponent(segment))
    .join("/");
  const response = await fetch(
    `https://firestore.googleapis.com/v1/projects/${firebaseProjectId}/databases/(default)/documents/${encodedPath}`,
    { headers: { Authorization: `Bearer ${token}` } },
  );
  if (response.status === 404) return null;
  if (!response.ok) {
    const body = await response.text();
    console.error("Firestore REST request failed:", response.status, body);
    throw new Error(`Firestore REST request failed (${response.status}).`);
  }
  return await response.json();
}

export async function removeFcmToken(
  userId: string,
  token: string,
): Promise<void> {
  const projectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "";
  const accessToken = await getGoogleAccessToken();
  const document =
    `projects/${projectId}/databases/(default)/documents/Users/` +
    encodeURIComponent(userId);
  const response = await fetch(
    `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents:commit`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        writes: [
          {
            transform: {
              document,
              fieldTransforms: [
                {
                  fieldPath: "fcmTokens",
                  removeAllFromArray: {
                    values: [{ stringValue: token }],
                  },
                },
              ],
            },
          },
        ],
      }),
    },
  );
  if (!response.ok) {
    const body = await response.text();
    console.error("Could not remove expired FCM token:", body);
    throw new Error("Could not remove an expired FCM token from Firestore.");
  }
}

export function decodeFirestoreValue(value: unknown): unknown {
  if (typeof value !== "object" || value === null) return undefined;
  const fields = value as Record<string, unknown>;
  if ("stringValue" in fields) return fields.stringValue;
  if ("booleanValue" in fields) return fields.booleanValue;
  if ("integerValue" in fields) return Number(fields.integerValue);
  if ("doubleValue" in fields) return Number(fields.doubleValue);
  if ("timestampValue" in fields) return fields.timestampValue;
  if ("nullValue" in fields) return null;
  if ("arrayValue" in fields) {
    const arrayValue = fields.arrayValue as { values?: unknown[] };
    return (arrayValue.values ?? []).map(decodeFirestoreValue);
  }
  if ("mapValue" in fields) {
    const mapValue = fields.mapValue as {
      fields?: Record<string, unknown>;
    };
    return decodeFirestoreFields(mapValue.fields ?? {});
  }
  return undefined;
}

export function decodeFirestoreFields(
  fields: Record<string, unknown> | undefined,
): Record<string, unknown> {
  return Object.fromEntries(
    Object.entries(fields ?? {}).map(([key, value]) => [
      key,
      decodeFirestoreValue(value),
    ]),
  );
}
