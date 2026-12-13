const express = require('express');
const cors = require('cors');
const admin = require('firebase-admin');
const { AccessToken } = require('livekit-server-sdk');
require('dotenv').config();

const app = express();
app.use(cors({ origin: true }));
app.use(express.json());

// Initialize Firebase Admin SDK
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.applicationDefault(),
  });
}
const db = admin.firestore();

const LIVEKIT_API_KEY = process.env.LIVEKIT_API_KEY;
const LIVEKIT_API_SECRET = process.env.LIVEKIT_API_SECRET;
const LIVEKIT_URL = process.env.LIVEKIT_URL;

app.post('/generate-livekit-token', async (req, res) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'Unauthorized. Missing Firebase ID token.' });
    }

    const idToken = authHeader.split('Bearer ')[1];
    const decodedToken = await admin.auth().verifyIdToken(idToken);
    const uid = decodedToken.uid;

    const { callId, roomName } = req.body;
    if (!callId || !roomName) {
      return res.status(400).json({ error: "Parameters 'callId' and 'roomName' are required." });
    }

    // Verify participant in Firestore call record
    const callDoc = await db.collection('calls').doc(callId).get();
    if (!callDoc.exists) {
      return res.status(404).json({ error: `Call record '${callId}' not found.` });
    }

    const callData = callDoc.data();
    const isAuthorized =
      uid === callData.callerId ||
      uid === callData.receiverId ||
      (Array.isArray(callData.participants) && callData.participants.includes(uid));

    if (!isAuthorized) {
      return res.status(403).json({ error: 'Permission denied. You are not a participant in this call.' });
    }

    // Fetch user name
    const userDoc = await db.collection('Users').doc(uid).get();
    const userData = userDoc.data();
    const participantName = userData?.displayName || userData?.email || uid;

    // Create LiveKit Token
    const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
      identity: uid,
      name: participantName,
      ttl: '1h',
    });

    at.addGrant({
      roomJoin: true,
      room: roomName,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    });

    const token = await at.toJwt();

    return res.json({
      serverUrl: LIVEKIT_URL,
      token: token,
      roomName: roomName,
    });
  } catch (error) {
    console.error('Token Generation Error:', error);
    return res.status(500).json({ error: error.message || 'Internal Server Error' });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`LiveKit Token Server listening on port ${PORT}`);
});
