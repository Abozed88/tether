const functions = require("firebase-functions");
const admin = require("firebase-admin");
admin.initializeApp();

/**
 * Triggers when a new message is created in a chat.
 * Sends a notification to the recipient.
 */
exports.onMessageCreated = functions.firestore
    .document("chats/{chatId}/messages/{messageId}")
    .onCreate(async (snapshot, context) => {
      const messageData = snapshot.data();
      const chatId = context.params.chatId;

      const senderId = messageData.user.id;
      const text = messageData.text;

      // Identify the recipient ID from the chatId (uid1_uid2)
      const participants = chatId.split("_");
      const recipientId = participants.find((id) => id !== senderId);

      if (!recipientId) {
        console.log("No recipient found for chatId:", chatId);
        return null;
      }

      try {
        // Fetch recipient's FCM token and details
        const recipientDoc = await admin.firestore().collection("users").doc(recipientId).get();
        const fcmToken = recipientDoc.data()?.fcmToken;

        if (!fcmToken) {
          console.log("No FCM token found for recipient:", recipientId);
          return null;
        }

        // Fetch sender's profile for the notification title
        const senderDoc = await admin.firestore().collection("users").doc(senderId).get();
        const senderName = senderDoc.data()?.displayName || "Tether User";

        // Build the notification payload
        const payload = {
          notification: {
            title: senderName,
            body: text,
            clickAction: "FLUTTER_NOTIFICATION_CLICK",
          },
          data: {
            chatId: chatId,
            senderId: senderId,
          },
          token: fcmToken,
        };

        // Send the notification via FCM
        const response = await admin.messaging().send(payload);
        console.log("Notification sent successfully:", response);
        return response;
      } catch (error) {
        console.error("Error sending notification:", error);
        return null;
      }
    });
