import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/env.dart';
import '../models/memo.dart';

/// Google sign-in and backup of memos in Firestore.
/// Each user only reaches users/{uid}/memos (see firebase/firestore.rules).
class Account {
  bool _ready = false;
  bool get configured => Env.hasFirebase;
  bool get ready => _ready;

  User? get user => _ready ? FirebaseAuth.instance.currentUser : null;
  bool get signedIn => user != null;
  String? get email => user?.email;

  Future<void> init() async {
    if (!configured) return;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: Env.firebaseApiKey,
          appId: kIsWeb ? Env.firebaseAppIdWeb : Env.firebaseAppIdAndroid,
          messagingSenderId: Env.firebaseSenderId,
          projectId: Env.firebaseProjectId,
          authDomain: Env.firebaseAuthDomain.isEmpty ? null : Env.firebaseAuthDomain,
        ),
      );
      _ready = true;
      if (kIsWeb) {
        // Finishes a sign-in started with a redirect (iPhone home-screen apps).
        await FirebaseAuth.instance.getRedirectResult();
      }
    } catch (e) {
      debugPrint('Firebase init failed: $e');
      _ready = false;
    }
  }

  Stream<User?> changes() =>
      _ready ? FirebaseAuth.instance.authStateChanges() : const Stream.empty();

  Future<void> signIn() async {
    if (!_ready) throw StateError('not configured');
    final auth = FirebaseAuth.instance;
    if (kIsWeb) {
      await auth.signInWithRedirect(GoogleAuthProvider());
      return;
    }
    final google = GoogleSignIn(
      serverClientId: Env.googleWebClientId.isEmpty ? null : Env.googleWebClientId,
      scopes: const ['email'],
    );
    final account = await google.signIn();
    if (account == null) return; // cancelled
    final tokens = await account.authentication;
    await auth.signInWithCredential(GoogleAuthProvider.credential(
      idToken: tokens.idToken,
      accessToken: tokens.accessToken,
    ));
  }

  Future<void> signOut() async {
    if (!_ready) return;
    if (!kIsWeb) {
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
    }
    await FirebaseAuth.instance.signOut();
  }

  CollectionReference<Map<String, dynamic>>? get _memos {
    final u = user;
    if (u == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).collection('memos');
  }

  Map<String, dynamic> _toRemote(Memo m) {
    final map = m.toMap();
    if (m.photo != null) map['photo'] = Blob(m.photo!);
    return map;
  }

  Memo _fromRemote(Map<String, dynamic> d) {
    final photo = d['photo'];
    final copy = Map<String, dynamic>.from(d)..remove('photo');
    final m = Memo.fromMap(copy);
    if (photo is Blob) m.photo = Uint8List.fromList(photo.bytes);
    return m;
  }

  /// Sends one memo. Firestore queues the write while offline.
  Future<void> push(Memo m) async {
    final col = _memos;
    if (col == null) return;
    await col.doc(m.id).set(_toRemote(m));
  }

  Future<List<Memo>> pullAll() async {
    final col = _memos;
    if (col == null) return [];
    final snap = await col.get();
    return snap.docs.map((d) => _fromRemote(d.data())).toList();
  }

  /// Deletes every online memo of this user, then the account.
  Future<void> deleteEverything() async {
    final col = _memos;
    final u = user;
    if (col == null || u == null) return;
    final snap = await col.get();
    for (final d in snap.docs) {
      await d.reference.delete();
    }
    await FirebaseFirestore.instance.collection('users').doc(u.uid).delete();
    await u.delete();
  }
}
