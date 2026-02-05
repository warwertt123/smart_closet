import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid => _auth.currentUser!.uid;

  String _conversationIdFor(String otherUid) {
    final pair = [_uid, otherUid]..sort();
    return '${pair[0]}_${pair[1]}';
  }

  Future<String> ensureConversation(String otherUid) async {
    final conversationId = _conversationIdFor(otherUid);
    final ref = _firestore.collection('conversations').doc(conversationId);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'members': [_uid, otherUid],
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessageAt': FieldValue.serverTimestamp(),
        'permissions': {
          _uid: 'readwrite',
          otherUid: 'readwrite',
        },
      });
    }
    return conversationId;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> myConversations() {
    return _firestore
        .collection('conversations')
        .where('members', arrayContains: _uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> messages(String conversationId) {
    return _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots();
  }

  Future<void> sendMessage({
    required String conversationId,
    required String text,
  }) async {
    final msgRef = _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .doc();
    final now = FieldValue.serverTimestamp();
    await _firestore.runTransaction((tx) async {
      tx.set(msgRef, {
        'senderUid': _uid,
        'text': text,
        'createdAt': now,
        'type': 'text',
      });
      tx.set(
        _firestore.collection('conversations').doc(conversationId),
        {'lastMessageAt': now},
        SetOptions(merge: true),
      );
    });
  }
}
