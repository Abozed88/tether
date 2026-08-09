importScripts('https://www.gstatic.com/firebasejs/9.22.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/9.22.0/firebase-messaging-compat.js');

firebase.initializeApp({
    apiKey: "AIzaSyDUpLB0ZQikMUCYsDlRiM4UN_6shwG9JjA",
    autoDomain: "fire-course-2da42.firebaseapp.com",
    projectId: "fire-course-2da42",
    storageBucket: "fire-course-2da42.firebasestorage.app",
    messagingSenderId: "914968376513",
    appId: "1:914968376513:web:c453644211f353dd049040",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
    console.log('[firebase-messaging-sw.js] Received background message ', payload);
    const notificationTitle = payload.notification.title;
    const notificationOptions = {
        body: payload.notification.body,
        icon: '/firebase-logo.png'
    };
    self.registration.showNotification(notificationTitle, notificationOptions);
})