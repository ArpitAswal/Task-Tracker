import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/storage_service.dart';
import '../../core/utils/exception_handling/effect_bus.dart';
import '../models/user_model.dart';

class AuthRepository {
  final FirebaseAuth _firebaseAuth;
  final FirebaseFirestore _firestore;
  final StorageService _storageService;
  final EffectBus _effect;

  AuthRepository({
    FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    StorageService? storageService,
    EffectBus? effect,
  }) : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _storageService = storageService ?? StorageService(),
       _effect = effect ?? EffectBus.instance;

  // Get current user
  User? get currentUser => _firebaseAuth.currentUser;

  // Stream of auth state changes
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  /// Sign in user with email and password
  ///
  /// [email] - User's email address
  /// [password] - User's password
  /// [rememberMe] - Whether to save credentials
  /// [context] - Optional context for localized errors
  ///
  /// Returns: UserModel if successful
  /// Throws: Exception with localized message
  Future<UserModel?> signInWithEmailAndPassword({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    try {
      // Sign in with Firebase Auth
      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      if (userCredential.user == null) {
        throw 'login_failed_no_user';
      }

      await _storageService.openUserBoxes(userCredential.user?.uid ?? "");

      // Update last login time in Firestore
      unawaited(
        _effect.safeEffect(
          () => updateDocField(
            FirebaseCollections.users,
            userCredential.user!.uid,
            'lastLoginAt',
            null,
          ),
        ),
      );

      // Handle remember me
      if (rememberMe) {
        await _storageService.saveBool(StorageKeys.rememberMe, true);
        await _storageService.saveSecure(StorageKeys.savedEmail, email.trim());
        await _storageService.saveSecure(StorageKeys.savedPassword, password);
      } else {
        await _storageService.saveBool(StorageKeys.rememberMe, false);
        await _storageService.deleteSecure(StorageKeys.savedEmail);
        await _storageService.deleteSecure(StorageKeys.savedPassword);
      }

      // Save login state
      await _storageService.saveBool(StorageKeys.isLoggedIn, true);
      await _storageService.saveString(
        StorageKeys.userId,
        userCredential.user!.uid,
      );

      // Get user data from Firestore
      return await getUserData(userCredential.user!.uid);
    } on FirebaseAuthException catch (e) {
      debugPrint("firebase exception -> $e and code: ${e.code}");
      throw e.code;
    } catch (e) {
      debugPrint("catch exception -> ${e.toString()}");
      rethrow;
    }
  }

  // Register with email and password
  Future<UserModel?> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    // Create user with Firebase Auth
    final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: trimmedEmail,
      password: password,
    );

    if (userCredential.user == null) {
      throw 'registration_failed_no_user';
    }

    try {
      await _storageService.openUserBoxes(userCredential.user?.uid ?? "");

      // Create user model
      final userModel = UserModel(
        uid: userCredential.user!.uid,
        email: trimmedEmail,
        createdAt: DateTime.now(),
        lastLoginAt: DateTime.now(),
        updatedAt: DateTime.now(),
        isEmailVerified: false,
      );

      // Save user data to Firestore
      await _firestore
          .collection(FirebaseCollections.users)
          .doc(userCredential.user!.uid)
          .set(userModel.toJson());

      // Save login state
      await _storageService.saveBool(StorageKeys.isLoggedIn, true);
      await _storageService.saveString(
        StorageKeys.userId,
        userCredential.user!.uid,
      );

      // Send email verification
      await userCredential.user!.sendEmailVerification();

      return userModel;
    } on FirebaseAuthException catch (e) {
      try {
        await userCredential.user?.delete();
      } catch (_) {}
      throw e.code;
    } catch (e) {
      try {
        await userCredential.user?.delete();
      } catch (_) {}
      if (e is FirebaseException) {
        throw e.code;
      }
      rethrow;
    }
  }

  // Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw e.code;
    } catch (e) {
      throw 'unexpected_error';
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
      await _storageService.saveBool(StorageKeys.isLoggedIn, false);
      await _storageService.remove(StorageKeys.userId);

      // Keep remember me credentials if enabled
      final rememberMe =
          _storageService.readBool(StorageKeys.rememberMe) ?? false;
      if (!rememberMe) {
        await _storageService.deleteSecure(StorageKeys.savedEmail);
        await _storageService.deleteSecure(StorageKeys.savedPassword);
      }
    } catch (e) {
      throw 'unexpected_error';
    }
  }

  // Get user data from Firestore
  Future<UserModel?> getUserData(String uid) async {
    try {
      final doc = await _firestore
          .collection(FirebaseCollections.users)
          .doc(uid)
          .get();

      if (!doc.exists) {
        throw 'user-profile-error';
      }

      return UserModel.fromFirestore(doc);
    } catch (e) {
      rethrow;
    }
  }

  /// Update user profile data with arbitrary fields
  ///
  /// Used for profile setup - writes all provided fields to the user doc
  Future<void> updateUserProfileData({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    if (uid.trim().isEmpty) {
      throw 'user-profile-error';
    }
    try {
      await _firestore
          .collection(FirebaseCollections.users)
          .doc(uid)
          .update(data);
    } on FirebaseException catch (e) {
      debugPrint('updateUserProfileData FirebaseException: ${e.code} - $e');
      if (e.code == 'not-found') {
        // Fallback merge-set when the Firestore user document does not exist yet
        await _firestore
            .collection(FirebaseCollections.users)
            .doc(uid)
            .set(data, SetOptions(merge: true));
      } else {
        rethrow;
      }
    } catch (e) {
      debugPrint('updateDocField failed: $e');
      if (e.toString().contains('Some requested document was not found')) {
        // Save user data to Firestore with merge to avoid clobbering existing fields
        await _firestore
            .collection(FirebaseCollections.users)
            .doc(uid)
            .set(data, SetOptions(merge: true));
      } else {
        rethrow;
      }
    }
  }

  // Update last login time
  Future<void> updateDocField(
    String col,
    String? uid,
    String field,
    dynamic value,
  ) async {
    try {
      await _firestore.collection(col).doc(uid).update({
        field:
            value ??
            FieldValue.serverTimestamp(), // it tells Firebase's servers to use their own internal clock to record the exact time the update happened.
      });
    } on FirebaseAuthException catch (e) {
      throw e.code;
    } catch (e) {
      // Silent fail - not critical
      throw 'not-found';
    }
  }

  // Get saved credentials (for remember me)
  Future<Map<String, String?>> getSavedCredentials() async {
    try {
      final rememberMe =
          _storageService.readBool(StorageKeys.rememberMe) ?? false;
      debugPrint("does credentials save  -->  $rememberMe");

      if (!rememberMe) {
        return {'email': null, 'password': null};
      }

      final email = await _storageService.readSecure(StorageKeys.savedEmail);
      final password = await _storageService.readSecure(
        StorageKeys.savedPassword,
      );

      return {'email': email, 'password': password};
    } catch (e) {
      throw 'remember_me_failed';
    }
  }

  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    return _storageService.readBool(StorageKeys.isLoggedIn) ?? false;
  }

  /// Get a paginated list of users ordered by completedTasksCount (descending)
  /// with documentId as deterministic secondary key for ties.
  Future<LeaderboardPage> getLeaderboardPage({
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = 20,
  }) async {
    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection(FirebaseCollections.users)
          .orderBy('completedTasksCount', descending: true)
          .orderBy(FieldPath.documentId, descending: false);

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      final snapshot = await query.limit(limit).get();
      final users = snapshot.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
      final lastDoc = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      final hasMore = snapshot.docs.length == limit;

      return LeaderboardPage(
        users: users,
        lastDocument: lastDoc,
        hasMore: hasMore,
      );
    } catch (e) {
      debugPrint('Error getting leaderboard page: $e');
      rethrow;
    }
  }

  /// Get a stream of all users ordered by completedTasksCount (descending)
  Stream<List<UserModel>> getAllUsersStream() {
    return _firestore
        .collection(FirebaseCollections.users)
        .orderBy('completedTasksCount', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => UserModel.fromFirestore(doc))
              .toList();
        });
  }
}

/// Paginated leaderboard result
class LeaderboardPage {
  final List<UserModel> users;
  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;

  const LeaderboardPage({
    required this.users,
    this.lastDocument,
    required this.hasMore,
  });
}
