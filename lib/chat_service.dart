import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get currentUserId {
    return _auth.currentUser!.uid;
  }

  // Create a chat or get an existing chat
  Future<String> startOrGetChat({
    required String otherUserId,
    required String otherUserName,
    required String listingId,
    required String listingTitle,
  }) async {
    if (currentUserId == otherUserId) {
      throw Exception("You cannot chat with yourself.");
    }

    final ids = [currentUserId, otherUserId]..sort();
    final chatId = '${ids[0]}_${ids[1]}_$listingId';

    final chatRef = _firestore.collection('chats').doc(chatId);
    final chatDoc = await chatRef.get();

    if (!chatDoc.exists) {
      final currentUser = _auth.currentUser!;

      await chatRef.set({
        'participants': ids,
        'participantNames': {
          currentUserId: currentUser.displayName ?? 'Student',
          otherUserId: otherUserName,
        },
        'listingId': listingId,
        'listingTitle': listingTitle,
        'lastMessage': '',
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    return chatId;
  }

  // Send a message
  Future<void> sendMessage({
    required String chatId,
    required String message,
  }) async {
    final text = message.trim();

    if (text.isEmpty) return;

    final chatRef = _firestore.collection('chats').doc(chatId);

    await chatRef.collection('messages').add({
      'senderId': currentUserId,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await chatRef.update({
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Listen to messages
  Stream<QuerySnapshot<Map<String, dynamic>>> getMessages(
    String chatId,
  ) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots();
  }

  // Listen to user's chats
  Stream<QuerySnapshot<Map<String, dynamic>>> getMyChats() {
    return _firestore
        .collection('chats')
        .where('participants', arrayContains: currentUserId)
        .snapshots();
  }
}