const { applicationDefault, initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");

const projectId = process.env.FIREBASE_PROJECT_ID;
if (projectId !== "chatapp1-a4709") {
  throw new Error(
    "Set FIREBASE_PROJECT_ID to chatapp1-a4709 before running this script.",
  );
}

initializeApp({
  credential: applicationDefault(),
  projectId,
});

async function assignSupabaseRole() {
  const auth = getAuth();
  let pageToken;
  let updated = 0;
  let unchanged = 0;
  let failures = 0;

  do {
    const page = await auth.listUsers(1000, pageToken);
    pageToken = page.pageToken;

    for (let start = 0; start < page.users.length; start += 25) {
      const batch = page.users.slice(start, start + 25);
      await Promise.all(
        batch.map(async (user) => {
          const claims = user.customClaims ?? {};
          if (claims.role === "authenticated") {
            unchanged++;
            return;
          }

          try {
            await auth.setCustomUserClaims(user.uid, {
              ...claims,
              role: "authenticated",
            });
            updated++;
          } catch (error) {
            failures++;
            console.error(
              `Failed to update user ${user.uid}: ${error.message}`,
            );
          }
        }),
      );
    }
  } while (pageToken);

  console.log(
    `Firebase role claims complete: ${updated} updated, ${unchanged} already set, ${failures} failed.`,
  );
  if (failures > 0) {
    throw new Error("Some Firebase users could not be updated.");
  }
}

assignSupabaseRole().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
