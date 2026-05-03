# 📱 WhatsApp Clone (Socket.io + Node.js + Flutter)

A high-performance, real-time messaging application built with a custom backend. This project was migrated from Firebase to a custom Node.js and PostgreSQL architecture for better performance and flexibility.

## ✨ Core Features
- **Real-time Messaging:** Powered by Socket.io for instant delivery.
- **WhatsApp Experience:**
  - **Message Ticks:** Sent (✓) and Delivered (✓✓) indicators.
  - **Typing Status:** See when the other person is typing.
  - **Presence:** Real-time Online/Offline status.
  - **History Merging:** Intelligent message history deduplication.
- **Performance:** PostgreSQL Trigram indexing for fast searching across 16,000+ users.
- **Reactive UI:** Chat list automatically reorders and updates on new messages.
- **Group Chats:** Create and manage group conversations.

## 🛠️ Tech Stack
- **Frontend:** Flutter (State Management: Riverpod)
- **Backend:** Node.js, Express, Socket.io
- **Database:** PostgreSQL

## 🚀 How to Run
1. **Backend:**
   - Go to `backend/`
   - Run `npm install`
   - Configure `.env` with your PostgreSQL credentials.
   - Run `node server.js`
2. **Frontend:**
   - Run `flutter pub get`
   - Run `flutter run`

---
*Built with ❤️ as a custom WhatsApp Clone.*
