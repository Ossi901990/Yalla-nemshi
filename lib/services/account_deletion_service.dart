// lib/services/account_deletion_service.dart
//
// "Delete my account" (required by Google Play / App Store). Runs on the
// device because the Spark plan has no Cloud Functions; firestore.rules allow
// each step for the account owner only.
//
// Owner's decisions (2026-11-29):
// - Things others can see are REMOVED: walk-chat and DM messages are wiped
//   (shown as "Message deleted"), reviews are deleted (host ratings update).
// - Upcoming walks the user hosts are CANCELLED (walkers are notified);
//   upcoming walks they joined, they leave.
//
// Order matters: re-authenticate first (Firebase refuses to delete an
// account without a recent sign-in), then remove data while the user can
// still read it, and delete the login last.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'crash_service.dart';
import 'dm_thread_service.dart';
import 'notification_sender.dart';
import 'profile_cache_service.dart';

/// How the signed-in user proves it's them before deleting.
enum ReauthMethod { password, google }

class AccountDeletionService {
  AccountDeletionService._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Password if the account has one, otherwise Google.
  static ReauthMethod methodFor(User user) =>
      user.providerData.any((p) => p.providerId == 'password')
      ? ReauthMethod.password
      : ReauthMethod.google;

  /// Signs in again. Returns false if the user cancelled the Google prompt.
  /// Throws [FirebaseAuthException] (e.g. wrong-password) on failure.
  static Future<bool> reauthenticate({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Not signed in');

    if (methodFor(user) == ReauthMethod.password) {
      final email = user.email;
      if (email == null || password == null || password.isEmpty) {
        throw FirebaseAuthException(
          code: 'missing-password',
          message: 'Please enter your password.',
        );
      }
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
      return true;
    }

    if (kIsWeb) {
      await user.reauthenticateWithPopup(GoogleAuthProvider());
      return true;
    }
    final googleUser = await GoogleSignIn(scopes: ['email']).signIn();
    if (googleUser == null) return false;
    final auth = await googleUser.authentication;
    await user.reauthenticateWithCredential(
      GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      ),
    );
    return true;
  }

  /// Removes the user's data, then the login itself. Call [reauthenticate]
  /// first. [onStep] reports progress ("Removing messages…").
  ///
  /// Returns the names of steps that failed but didn't stop the deletion
  /// (logged to Crashlytics). Throws only if the login can't be deleted.
  static Future<List<String>> deleteAccount({
    void Function(String step)? onStep,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Not signed in');
    final uid = user.uid;
    final failed = <String>[];

    Future<void> step(String label, Future<void> Function() run) async {
      onStep?.call(label);
      try {
        await run();
      } catch (e, st) {
        failed.add(label);
        CrashService.recordError(
          e,
          st,
          reason: 'AccountDeletionService: $label',
        );
      }
    }

    // ---- Find everything first, while the user can still read it.
    final hosted = <String, Map<String, dynamic>>{};
    final joined = <String, Map<String, dynamic>>{};
    final peers = <String>{};

    await step('Finding your walks', () async {
      final h = await _db
          .collection('walks')
          .where('hostUid', isEqualTo: uid)
          .get();
      for (final d in h.docs) {
        hosted[d.id] = d.data();
      }
      final j = await _db
          .collection('walks')
          .where('joinedUserUids', arrayContains: uid)
          .get();
      for (final d in j.docs) {
        if (!hosted.containsKey(d.id)) joined[d.id] = d.data();
      }
    });

    await step('Finding your friends', () async {
      Future<void> addFrom(Query<Map<String, dynamic>> q, String field) async {
        final snap = await q.get();
        for (final d in snap.docs) {
          final v = d.data()[field] ?? d.id;
          if (v is String && v.isNotEmpty && v != uid) peers.add(v);
        }
      }

      await addFrom(
        _db.collection('friends').doc(uid).collection('friendsList'),
        'friendId',
      );
      await addFrom(
        _db.collection('friend_requests').doc(uid).collection('received'),
        'fromUserId',
      );
      await addFrom(
        _db.collection('friend_requests').doc(uid).collection('sent'),
        'toUserId',
      );
      await addFrom(
        _db.collection('blocks').doc(uid).collection('blocked'),
        'targetUserId',
      );
    });

    final allWalkIds = {...hosted.keys, ...joined.keys};

    // ---- Things other people can see.
    await step('Removing your walk chat messages', () async {
      for (final walkId in allWalkIds) {
        final msgs = await _db
            .collection('walk_chats')
            .doc(walkId)
            .collection('messages')
            .where('senderId', isEqualTo: uid)
            .get();
        await _commitInBatches(
          msgs.docs.map(
            (d) =>
                (WriteBatch b) => b.update(d.reference, {
                  'deleted': true,
                  'deletedAt': FieldValue.serverTimestamp(),
                  'text': '',
                  'imageUrl': FieldValue.delete(),
                  'senderName': FieldValue.delete(),
                }),
          ),
        );
      }
    });

    await step('Removing your direct messages', () async {
      for (final peer in peers) {
        final threadId = DmThreadService.buildThreadId(uid, peer);
        final thread = await _db.collection('dm_threads').doc(threadId).get();
        if (!thread.exists) continue;
        final msgs = await thread.reference
            .collection('messages')
            .where('senderId', isEqualTo: uid)
            .get();
        await _commitInBatches(
          msgs.docs.map(
            (d) =>
                (WriteBatch b) => b.update(d.reference, {
                  'deleted': true,
                  'text': '',
                  'mediaUrl': FieldValue.delete(),
                }),
          ),
        );
      }
    });

    await step('Removing your reviews', () async {
      // A review's id is the reviewer's uid, so no search is needed.
      await _commitInBatches(
        allWalkIds.map(
          (w) =>
              (WriteBatch b) => b.delete(
                _db.collection('walks').doc(w).collection('reviews').doc(uid),
              ),
        ),
      );
    });

    await step('Removing your recorded routes', () async {
      for (final walkId in allWalkIds) {
        final route = _db
            .collection('walks')
            .doc(walkId)
            .collection('routes')
            .doc(uid);
        final chunks = await route.collection('chunks').get();
        await _commitInBatches([
          for (final c in chunks.docs) (WriteBatch b) => b.delete(c.reference),
          (WriteBatch b) => b.delete(route),
        ]);
      }
    });

    // ---- Walks.
    await step('Cancelling walks you host', () async {
      final now = DateTime.now();
      for (final MapEntry(key: walkId, value: w) in hosted.entries) {
        final when = (w['dateTime'] as Timestamp?)?.toDate();
        final status = '${w['status'] ?? 'scheduled'}';
        final upcoming =
            w['cancelled'] != true &&
            status != 'ended' &&
            status != 'completed' &&
            (status == 'active' || when == null || when.isAfter(now));
        await _db.collection('walks').doc(walkId).update({
          if (upcoming) 'cancelled': true,
          if (upcoming) 'cancelledAt': FieldValue.serverTimestamp(),
          if (upcoming) 'cancellationReason': 'Host deleted their account',
          // Past walks stay in other walkers' history without the name.
          'hostName': 'Deleted user',
          'hostPhotoUrl': FieldValue.delete(),
        });
        if (upcoming) {
          final walkers = List<String>.from(
            w['joinedUserUids'] ?? const [],
          ).where((u) => u != uid);
          await NotificationSender.walkCancelled(
            walkId: walkId,
            walkTitle: '${w['title'] ?? 'Walk'}',
            participantUids: walkers,
          );
        }
      }
    });

    await step('Leaving walks you joined', () async {
      final now = DateTime.now();
      final name = (user.displayName ?? '').trim();
      final photo = user.photoURL;
      for (final MapEntry(key: walkId, value: w) in joined.entries) {
        final when = (w['dateTime'] as Timestamp?)?.toDate();
        final status = '${w['status'] ?? 'scheduled'}';
        final upcoming =
            w['cancelled'] != true &&
            status != 'ended' &&
            status != 'completed' &&
            (when == null || when.isAfter(now));
        if (!upcoming) continue;
        await _db.collection('walks').doc(walkId).update({
          'joinedUids': FieldValue.arrayRemove([uid]),
          'joinedUserUids': FieldValue.arrayRemove([uid]),
          if (name.isNotEmpty)
            'joinedUserNames': FieldValue.arrayRemove([name]),
          if (photo != null)
            'joinedUserPhotoUrls': FieldValue.arrayRemove([photo]),
          'joinedCount': FieldValue.increment(-1),
          'participantStates.$uid': 'left',
        });
      }
    });

    // ---- Friends, requests, blocks.
    await step('Removing friends and requests', () async {
      final ops = <void Function(WriteBatch)>[];
      for (final peer in peers) {
        ops
          ..add((b) => b.delete(_friendEdge(uid, peer)))
          ..add((b) => b.delete(_friendEdge(peer, uid)));
      }
      final received = await _db
          .collection('friend_requests')
          .doc(uid)
          .collection('received')
          .get();
      for (final d in received.docs) {
        ops.add((b) => b.delete(d.reference));
        final from = d.data()['fromUserId'];
        if (from is String) {
          ops.add(
            (b) => b.delete(
              _db
                  .collection('friend_requests')
                  .doc(from)
                  .collection('sent')
                  .doc(d.id),
            ),
          );
        }
      }
      final sent = await _db
          .collection('friend_requests')
          .doc(uid)
          .collection('sent')
          .get();
      for (final d in sent.docs) {
        ops.add((b) => b.delete(d.reference));
        final to = d.data()['toUserId'];
        if (to is String) {
          ops.add(
            (b) => b.delete(
              _db
                  .collection('friend_requests')
                  .doc(to)
                  .collection('received')
                  .doc(d.id),
            ),
          );
        }
      }
      final blocked = await _db
          .collection('blocks')
          .doc(uid)
          .collection('blocked')
          .get();
      for (final d in blocked.docs) {
        ops.add((b) => b.delete(d.reference));
      }
      // Requests and edges may already be gone; deleting a missing doc is
      // fine, but one denied delete fails its whole batch, so go one by one.
      for (final op in ops) {
        try {
          await _commitInBatches([op]);
        } catch (_) {}
      }
    });

    // ---- The profile and everything under it.
    await step('Removing your profile', () async {
      final userRef = _db.collection('users').doc(uid);
      for (final sub in const [
        'stats',
        'walks',
        'badges',
        'interested',
        'fcmTokens',
        'notifications',
      ]) {
        final docs = await userRef.collection(sub).get();
        await _commitInBatches(
          docs.docs.map(
            (d) =>
                (WriteBatch b) => b.delete(d.reference),
          ),
        );
      }
      await userRef.delete();
    });

    await step('Clearing this device', () async {
      await ProfileCacheService.instance.clearCache();
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    });

    // ---- Finally, the login. This one must succeed.
    onStep?.call('Deleting your login');
    await user.delete();
    if (!kIsWeb) {
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
    }
    return failed;
  }

  static DocumentReference<Map<String, dynamic>> _friendEdge(
    String owner,
    String friend,
  ) => _db
      .collection('friends')
      .doc(owner)
      .collection('friendsList')
      .doc(friend);

  /// Firestore batches hold at most 500 writes.
  static Future<void> _commitInBatches(
    Iterable<void Function(WriteBatch)> ops,
  ) async {
    var batch = _db.batch();
    var count = 0;
    for (final op in ops) {
      op(batch);
      count++;
      if (count == 450) {
        await batch.commit();
        batch = _db.batch();
        count = 0;
      }
    }
    if (count > 0) await batch.commit();
  }
}
