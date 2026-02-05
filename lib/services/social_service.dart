import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SocialService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid => _auth.currentUser!.uid;

  Stream<QuerySnapshot<Map<String, dynamic>>> incomingRequests() {
    return _firestore
        .collection('friend_requests')
        .where('toUid', isEqualTo: _uid)
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> outgoingRequests() {
    return _firestore
        .collection('friend_requests')
        .where('fromUid', isEqualTo: _uid)
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> friends() {
    return _firestore.collection('friends').doc(_uid).collection('list').snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> friendDoc(String friendUid) {
    return _firestore
        .collection('friends')
        .doc(_uid)
        .collection('list')
        .doc(friendUid)
        .snapshots();
  }

  Future<void> sendFriendRequest({
    required String toUid,
    required int level,
    String? fromName,
    String? fromWardrobeName,
  }) async {
    String? toName;
    String? toWardrobeName;
    try {
      final toSnap = await _firestore.collection('users').doc(toUid).get();
      if (!toSnap.exists) {
        throw Exception('找不到此帳號');
      }
      final data = toSnap.data() ?? {};
      toName = (data['displayName'] ?? '').toString();
      toWardrobeName = (data['wardrobeName'] ?? '').toString();
    } catch (e) {
      rethrow;
    }
    final request = {
      'fromUid': _uid,
      'toUid': toUid,
      'status': 'pending',
      'level': level,
      'fromName': (fromName ?? '').trim(),
      'fromWardrobeName': (fromWardrobeName ?? '').trim(),
      'toName': (toName ?? '').trim(),
      'toWardrobeName': (toWardrobeName ?? '').trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    await _firestore.collection('friend_requests').add(request);
  }

  Future<void> acceptFriendRequest({required String requestId}) async {
    final reqRef = _firestore.collection('friend_requests').doc(requestId);
    final snap = await reqRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final fromUid = (data['fromUid'] ?? '').toString();
    final toUid = (data['toUid'] ?? '').toString();
    final level = (data['level'] ?? 3) as int;
    final fromName = (data['fromName'] ?? '').toString();
    final fromWardrobeName = (data['fromWardrobeName'] ?? '').toString();
    final toName = (data['toName'] ?? '').toString();
    final toWardrobeName = (data['toWardrobeName'] ?? '').toString();

    final batch = _firestore.batch();
    batch.update(reqRef, {'status': 'accepted', 'updatedAt': FieldValue.serverTimestamp()});
    batch.set(
      _firestore.collection('friends').doc(fromUid).collection('list').doc(toUid),
      {
        'uid': toUid,
        'name': toName.isEmpty ? toUid : toName,
        'wardrobeName': toWardrobeName.isEmpty ? '$toUid 的衣櫃' : toWardrobeName,
        'since': FieldValue.serverTimestamp(),
        'shared': true,
        'level': level,
        'hiddenCategoryIds': <String>[],
        'hiddenItemIds': <String>[],
      },
      SetOptions(merge: true),
    );
    batch.set(
      _firestore.collection('friends').doc(toUid).collection('list').doc(fromUid),
      {
        'uid': fromUid,
        'name': fromName.isEmpty ? fromUid : fromName,
        'wardrobeName': fromWardrobeName.isEmpty ? '$fromUid 的衣櫃' : fromWardrobeName,
        'since': FieldValue.serverTimestamp(),
        'shared': true,
        'level': level,
        'hiddenCategoryIds': <String>[],
        'hiddenItemIds': <String>[],
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> rejectFriendRequest({required String requestId}) async {
    await _firestore.collection('friend_requests').doc(requestId).update({
      'status': 'rejected',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> cancelFriendRequest({required String requestId}) async {
    await _firestore.collection('friend_requests').doc(requestId).update({
      'status': 'cancelled',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeFriend({required String friendUid}) async {
    final batch = _firestore.batch();
    batch.delete(
      _firestore.collection('friends').doc(_uid).collection('list').doc(friendUid),
    );
    batch.delete(
      _firestore.collection('friends').doc(friendUid).collection('list').doc(_uid),
    );
    await batch.commit();
  }

  Future<void> updateShareSettings({
    required String friendUid,
    required bool shared,
    required int level,
    required List<String> hiddenCategoryIds,
    required List<String> hiddenItemIds,
  }) async {
    await _firestore.collection('friends').doc(_uid).collection('list').doc(friendUid).set({
      'shared': shared,
      'level': level,
      'hiddenCategoryIds': hiddenCategoryIds,
      'hiddenItemIds': hiddenItemIds,
    }, SetOptions(merge: true));
  }
}
