import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/exception_handling/effect_bus.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/models/user_model.dart';
import '../../core/services/storage_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthRepository _authRepository;
  final StorageService _storageService;

  AuthProvider({
    AuthRepository? authRepository,
    StorageService? storageService,
    FirebaseAuth? firebaseAuth,
  }) : _authRepository = authRepository ?? AuthRepository(),
       _storageService = storageService ?? StorageService(),
       _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  // State variables
  UserModel? _userData;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isRememberMe = false;
  bool _isEmailVerify = false;
  bool _isLoggedIn = false;
  final FirebaseAuth? _firebaseAuth;
  Locale? _lan;

  // Getters
  UserModel? get userData => _userData;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isRememberMe => _isRememberMe;
  bool get isEmailVerify => _isEmailVerify;
  bool get isAuthenticated => _isLoggedIn;
  FirebaseAuth? get firebaseAuth => _firebaseAuth;
  Locale? get lan => _lan;

  // Initialize provider
  Future<void> initialize() async {
    _setLoading(true);

    try {
      // Check if user is logged in
      _isLoggedIn = await _authRepository.isLoggedIn();
      _lan = await getLanguage();

      // Load saved credentials if remember me is enabled
      final credentials = await _authRepository.getSavedCredentials();
      _isRememberMe =
          credentials['email'] != null && credentials['password'] != null;

      if (_isLoggedIn) {
        final user = _authRepository.currentUser;
        if (user != null) {
          try {
            await user.reload();
          } catch (_) {}
          _isEmailVerify = user.emailVerified;
          await _storageService.openUserBoxes(user.uid);
          _userData = await _authRepository.getUserData(user.uid);
          await checkStreakDecay();
        } else {
          _isLoggedIn = false;
          _isEmailVerify = false;
        }
      } else {
        _isEmailVerify = false;
      }
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
      notifyListeners();
    }
  }

  // Get saved credentials (for auto-fill)
  Future<Map<String, String?>> getSavedCredentials() async {
    return await _authRepository.getSavedCredentials();
  }

  Future<Locale?> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLocale = prefs.getString(StorageKeys.locale);

    if (savedLocale != null) {
      return Locale(savedLocale);
    }
    return null;
  }

  // Update the doc specific field

  Future<void> updateCollectionField(
    String col,
    String field,
    dynamic value,
  ) async {
    unawaited(
      EffectBus.instance.safeEffect(
        () => _authRepository.updateDocField(
          FirebaseCollections.users,
          _userData?.uid,
          field,
          value,
        ),
      ),
    );
  }

  // ============================================================================
  // LEADERBOARD METHODS
  // ============================================================================

  static const int _maxCachedImages = 50;
  final LinkedHashMap<String, MapEntry<String, Uint8List>> _decodedPhotoCache =
      LinkedHashMap();

  List<UserModel> _leaderboardUsers = [];
  StreamSubscription? _leaderboardSub;
  DocumentSnapshot<Map<String, dynamic>>? _lastLeaderboardDoc;
  bool _hasMoreLeaderboard = true;
  bool _isLeaderboardLoading = true;
  bool _isLoadingMoreLeaderboard = false;
  String? _leaderboardError;
  int _leaderboardSessionId = 0;

  bool _disposed = false;

  int get leaderboardItemsToShow => _leaderboardUsers.length;
  List<UserModel> get leaderboardUsers => _leaderboardUsers;
  bool get isLeaderboardLoading => _isLeaderboardLoading;
  bool get isLoadingMoreLeaderboard => _isLoadingMoreLeaderboard;
  bool get hasMoreLeaderboard => _hasMoreLeaderboard;
  String? get leaderboardError => _leaderboardError;

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  Future<void> initLeaderboardStream() async {
    await initLeaderboard();
  }

  Future<void> initLeaderboard() async {
    _leaderboardSub?.cancel();
    _leaderboardSub = null;

    final sessionId = ++_leaderboardSessionId;
    _isLeaderboardLoading = true;
    _isLoadingMoreLeaderboard = false;
    _leaderboardError = null;
    _lastLeaderboardDoc = null;
    _hasMoreLeaderboard = true;
    _leaderboardUsers = [];
    notifyListeners();

    try {
      final page = await _authRepository.getLeaderboardPage(
        startAfter: null,
        limit: 20,
      );
      if (_leaderboardSessionId != sessionId) return;

      _leaderboardUsers = page.users;
      _lastLeaderboardDoc = page.lastDocument;
      _hasMoreLeaderboard = page.hasMore;
    } catch (e) {
      if (_leaderboardSessionId != sessionId) return;
      _leaderboardError = e.toString();
      debugPrint("Error initializing leaderboard: $e");
    } finally {
      if (_leaderboardSessionId == sessionId) {
        _isLeaderboardLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreLeaderboardUsers() async {
    if (_isLeaderboardLoading ||
        _isLoadingMoreLeaderboard ||
        !_hasMoreLeaderboard) {
      return;
    }

    final sessionId = _leaderboardSessionId;
    _isLoadingMoreLeaderboard = true;
    _leaderboardError = null;
    notifyListeners();

    try {
      final page = await _authRepository.getLeaderboardPage(
        startAfter: _lastLeaderboardDoc,
        limit: 20,
      );
      if (_leaderboardSessionId != sessionId) return;

      _leaderboardUsers = [..._leaderboardUsers, ...page.users];
      _lastLeaderboardDoc = page.lastDocument;
      _hasMoreLeaderboard = page.hasMore;
    } catch (e) {
      if (_leaderboardSessionId != sessionId) return;
      _leaderboardError = e.toString();
      debugPrint("Error loading more leaderboard users: $e");
    } finally {
      if (_leaderboardSessionId == sessionId) {
        _isLoadingMoreLeaderboard = false;
        notifyListeners();
      }
    }
  }

  Uint8List? getDecodedPhoto(UserModel user) {
    if (user.photoUrl == null || user.photoUrl!.isEmpty) return null;

    // Check if the cache contains the uid
    if (_decodedPhotoCache.containsKey(user.uid)) {
      final cached = _decodedPhotoCache[user.uid]!;
      if (cached.key == user.photoUrl) {
        // Move to most recently used by re-inserting
        _decodedPhotoCache.remove(user.uid);
        _decodedPhotoCache[user.uid] = cached;
        return cached.value;
      } else {
        // URL changed, evict
        _decodedPhotoCache.remove(user.uid);
      }
    }

    // Otherwise, decode the new photoUrl and update the cache.
    try {
      final bytes = base64Decode(user.photoUrl!);
      if (_decodedPhotoCache.length >= _maxCachedImages) {
        // Evict LRU item
        _decodedPhotoCache.remove(_decodedPhotoCache.keys.first);
      }
      _decodedPhotoCache[user.uid] = MapEntry(user.photoUrl!, bytes);
      return bytes;
    } catch (e) {
      debugPrint("Error decoding photo for ${user.uid}: $e");
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _leaderboardSub?.cancel();
    _leaderboardSub = null;
    _decodedPhotoCache.clear();
    _leaderboardUsers.clear();
    super.dispose();
  }

  // Login
  Future<bool> login({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    _setLoading(true);
    _clearError();
    notifyListeners();

    try {
      _userData = await _authRepository.signInWithEmailAndPassword(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );
      await _firebaseAuth?.currentUser?.reload();
      if ((_firebaseAuth?.currentUser?.uid ?? '').isNotEmpty) {
        _isLoggedIn = true;
        _isRememberMe = rememberMe;
        _isEmailVerify = _firebaseAuth?.currentUser?.emailVerified ?? false;
      } else {
        return false;
      }
      if (_userData == null) {
        throw 'user-profile-error';
      }
      await checkStreakDecay();
      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
      notifyListeners();
    }
  }

  // Register
  Future<bool> register({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      _userData = await _authRepository.registerWithEmailAndPassword(
        email: email,
        password: password,
      );
      _isLoggedIn = true;
      _isEmailVerify = false;

      return true;
    } catch (e) {
      _setError(e.toString());
      return false;
    } finally {
      _setLoading(false);
      notifyListeners();
    }
  }

  // Send password reset email
  Future<bool> sendPasswordResetEmail(String email) async {
    _setLoading(true);
    _clearError();

    try {
      await _authRepository.sendPasswordResetEmail(email);
      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  Future<void> resendEmail() async {
    _setLoading(true);
    _clearError();

    try {
      await firebaseAuth?.currentUser?.sendEmailVerification();
      _setLoading(false);
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Logout
  Future<void> logout() async {
    _setLoading(true);

    try {
      _leaderboardSub?.cancel();
      _leaderboardSub = null;
      _decodedPhotoCache.clear();
      _leaderboardUsers.clear();
      _lastLeaderboardDoc = null;
      _hasMoreLeaderboard = true;
      _isLeaderboardLoading = false;
      _isLoadingMoreLeaderboard = false;
      await _authRepository.signOut();
      _userData = null;
      _isLoggedIn = false;
      _isEmailVerify = false;
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Save complete profile setup data to Firestore
  ///
  /// Updates the user document in TaskTrackerUsers with all provided fields.
  /// Used for both initial profile setup and profile editing.
  /// Handles recovery when `_userData` is null (missing Firestore doc) and
  /// supports clearing optional fields or removing the profile photo.
  Future<bool> saveProfileSetup({
    required String firstName,
    String? lastName,
    required String email,
    String? photoUrl,
    bool removePhoto = false,
    String? gender,
    int? age,
    String? location,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      // Resolve authenticated user UID even if local _userData failed to load earlier
      final authUser =
          _firebaseAuth?.currentUser ?? _authRepository.currentUser;
      final resolvedUid = (_userData?.uid.isNotEmpty ?? false)
          ? _userData!.uid
          : (authUser?.uid ?? '');
      if (resolvedUid.isEmpty) {
        throw 'user-profile-error';
      }

      final trimmedFirst = firstName.trim();
      final trimmedLast = lastName?.trim();
      final effectiveLast = (trimmedLast != null && trimmedLast.isNotEmpty)
          ? trimmedLast
          : null;
      final trimmedLocation = location?.trim();
      final effectiveLocation =
          (trimmedLocation != null && trimmedLocation.isNotEmpty)
          ? trimmedLocation
          : null;
      final effectiveEmail = email.trim().isNotEmpty
          ? email.trim()
          : (_userData?.email.isNotEmpty ?? false
                ? _userData!.email
                : (authUser?.email ?? ''));
      final displayName = effectiveLast != null
          ? '$trimmedFirst $effectiveLast'
          : trimmedFirst;
      final now = DateTime.now();

      if (_userData == null) {
        // Bootstrap a complete UserModel so missing Firestore docs receive all required fields
        final createdUser = UserModel(
          uid: resolvedUid,
          email: effectiveEmail,
          displayName: displayName,
          photoUrl: removePhoto ? null : photoUrl,
          createdAt: authUser?.metadata.creationTime ?? now,
          lastLoginAt: now,
          isEmailVerified: authUser?.emailVerified ?? false,
          firstName: trimmedFirst,
          lastName: effectiveLast,
          gender: gender,
          age: age,
          location: effectiveLocation,
          currentStreak: 0,
          longestStreak: 0,
          updatedAt: now,
          completedTasksCount: 0,
        );

        await _authRepository.updateUserProfileData(
          uid: resolvedUid,
          data: createdUser.toJson(),
        );
        _userData = createdUser;
      } else {
        final updates = <String, dynamic>{
          'firstName': trimmedFirst,
          'lastName': effectiveLast,
          'email': effectiveEmail,
          'displayName': displayName,
          'gender': gender,
          'age': age,
          'location': effectiveLocation,
          // Use canonical 'updatedAt' key matching UserModel.fromJson
          'updatedAt': Timestamp.fromDate(now),
        };

        // Either persist new photo data or explicitly clear photoUrl when removed
        if (removePhoto) {
          updates['photoUrl'] = null;
          _decodedPhotoCache.remove(resolvedUid);
        } else if (photoUrl != null) {
          updates['photoUrl'] = photoUrl;
        }

        await _authRepository.updateUserProfileData(
          uid: resolvedUid,
          data: updates,
        );

        // Update local user state including explicit clears of optional fields
        _userData = _userData!.copyWith(
          firstName: trimmedFirst,
          lastName: effectiveLast,
          clearLastName: effectiveLast == null,
          email: effectiveEmail,
          displayName: displayName,
          photoUrl: photoUrl,
          clearPhotoUrl: removePhoto,
          gender: gender,
          clearGender: gender == null,
          age: age,
          clearAge: age == null,
          location: effectiveLocation,
          clearLocation: effectiveLocation == null,
          updatedAt: now,
        );
      }

      _setLoading(false);
      notifyListeners();
      return true;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Update user streak when a task is completed.
  ///
  /// - If already active today → no-op
  /// - If last active yesterday → increment streak
  /// - If last active older → reset streak to 1
  /// Updates longestStreak if current exceeds it. Saves to Firestore.
  Future<void> updateStreak() async {
    if (_userData == null) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastActive = _userData!.lastActiveDate;

    int newStreak = _userData!.currentStreak;
    int newLongest = _userData!.longestStreak;

    if (lastActive != null) {
      final lastDate = DateTime(
        lastActive.year,
        lastActive.month,
        lastActive.day,
      );

      final todayUtc = DateTime.utc(today.year, today.month, today.day);
      final lastActiveUtc = DateTime.utc(
        lastDate.year,
        lastDate.month,
        lastDate.day,
      );
      final diff = todayUtc.difference(lastActiveUtc).inDays;

      if (diff == 0) {
        // Already counted today — no-op
        return;
      } else if (diff == 1) {
        // Consecutive day — increment
        newStreak += 1;
      } else {
        // Streak broken — reset
        newStreak = 1;
      }
    } else {
      // First ever task completion
      newStreak = 1;
    }

    if (newStreak > newLongest) {
      newLongest = newStreak;
    }

    try {
      await _authRepository.updateUserProfileData(
        uid: _userData!.uid,
        data: {
          'currentStreak': newStreak,
          'longestStreak': newLongest,
          'lastActiveDate': today,
        },
      );

      _userData = _userData!.copyWith(
        currentStreak: newStreak,
        longestStreak: newLongest,
        lastActiveDate: today,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to update streak: $e');
    }
  }

  /// Reset streak to 0 (called when user deletes all tasks)
  Future<void> resetStreak() async {
    if (_userData == null) return;

    try {
      await _authRepository.updateUserProfileData(
        uid: _userData!.uid,
        data: {'currentStreak': 0, 'lastActiveDate': null},
      );

      _userData = _userData!.copyWith(currentStreak: 0, lastActiveDate: null);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to reset streak: $e');
    }
  }

  /// Decrement streak by 1 if the very last active task for today is marked incomplete
  Future<void> decrementStreakIfNoOtherTasksToday(
    bool hasOtherCompletedTasksToday,
  ) async {
    if (_userData == null) return;

    // If the user still has other tasks completed today, their streak for today remains active.
    if (hasOtherCompletedTasksToday) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (_userData!.lastActiveDate != null &&
        _userData!.lastActiveDate!.year == today.year &&
        _userData!.lastActiveDate!.month == today.month &&
        _userData!.lastActiveDate!.day == today.day) {
      // They just reversed the only task completed today. We decrement currentStreak by 1
      // and set lastActiveDate to yesterday (meaning they maintained it until yesterday).
      int newStreak = _userData!.currentStreak > 0
          ? _userData!.currentStreak - 1
          : 0;
      DateTime? newLastActiveDate = newStreak > 0
          ? DateTime(today.year, today.month, today.day - 1)
          : null;

      try {
        await _authRepository.updateUserProfileData(
          uid: _userData!.uid,
          data: {
            'currentStreak': newStreak,
            'lastActiveDate': newLastActiveDate,
          },
        );

        _userData = _userData!.copyWith(
          currentStreak: newStreak,
          lastActiveDate: newLastActiveDate,
        );
        notifyListeners();
      } catch (e) {
        debugPrint('Failed to decrement streak: $e');
      }
    }
  }

  /// Checks if the user's streak has expired (more than 1 day of inactivity)
  /// and updates both Firestore and local state to 0 if so.
  Future<void> checkStreakDecay() async {
    if (_userData == null ||
        _userData!.lastActiveDate == null ||
        _userData!.currentStreak == 0) {
      return;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastActive = _userData!.lastActiveDate!;
    final lastActiveDate = DateTime(
      lastActive.year,
      lastActive.month,
      lastActive.day,
    );

    final todayUtc = DateTime.utc(today.year, today.month, today.day);
    final lastActiveUtc = DateTime.utc(
      lastActiveDate.year,
      lastActiveDate.month,
      lastActiveDate.day,
    );

    final diff = todayUtc.difference(lastActiveUtc).inDays;

    if (diff > 1) {
      try {
        await _authRepository.updateUserProfileData(
          uid: _userData!.uid,
          data: {'currentStreak': 0},
        );

        _userData = _userData!.copyWith(currentStreak: 0);
        notifyListeners();
        debugPrint(
          'Streak decayed to 0: lastActive = $lastActiveDate, today = $today',
        );
      } catch (e) {
        debugPrint('Failed to decay streak: $e');
      }
    }
  }

  // Toggle remember me
  void toggleRememberMe() {
    _isRememberMe = !_isRememberMe;
    notifyListeners();
  }

  // Helper methods
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void getEmailVerify() {
    _isEmailVerify = _firebaseAuth?.currentUser?.emailVerified ?? false;
    notifyListeners();
  }

  Future<void> setEmailVerify(bool value) async {
    _isEmailVerify = value;
    notifyListeners();
  }

  void _setError(String error) {
    _errorMessage = error;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  // Clear error manually
  void clearError() {
    _clearError();
    notifyListeners();
  }
}
