importScripts(
  'https://www.gstatic.com/firebasejs/11.0.1/firebase-app-compat.js',
);
importScripts(
  'https://www.gstatic.com/firebasejs/11.0.1/firebase-messaging-compat.js',
);

firebase.initializeApp({
  apiKey: 'AIzaSyCCqvoNWp_fQsoSPAhUCC6fbUe2yRTb3XU',
  appId: '1:856474029380:web:815bc32e09219016259b11',
  messagingSenderId: '856474029380',
  projectId: 'chatapp1-a4709',
  authDomain: 'chatapp1-a4709.firebaseapp.com',
  storageBucket: 'chatapp1-a4709.firebasestorage.app',
});

firebase.messaging();
