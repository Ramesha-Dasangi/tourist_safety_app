// lib/services/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _db = FirebaseDatabase.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ── Register

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      // Update display name
      await cred.user?.updateDisplayName(name.trim());

      // Save user profile to Realtime DB
      await _db.ref('users/${cred.user!.uid}').set({
        'uid': cred.user!.uid,
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });

      return AuthResult.success(cred.user!);
    } on FirebaseAuthException catch (e) {
      return AuthResult.error(_friendlyError(e.code));
    } catch (e) {
      return AuthResult.error('Something went wrong. Please try again.');
    }
  }

  // ── Login

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return AuthResult.success(cred.user!);
    } on FirebaseAuthException catch (e) {
      return AuthResult.error(_friendlyError(e.code));
    } catch (e) {
      return AuthResult.error('Something went wrong. Please try again.');
    }
  }

  // ── Forgot Password ─────────────────────────────────────────────────────────

  Future<AuthResult> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return AuthResult.success(null);
    } on FirebaseAuthException catch (e) {
      return AuthResult.error(_friendlyError(e.code));
    }
  }

  // ── Sign Out ────────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    await _auth.signOut();
  }

  // ── Get saved display name from DB ─────────────────────────────────────────

  Future<String> getUserName(String uid) async {
    try {
      final snap = await _db.ref('users/$uid/name').get();
      return snap.value as String? ?? currentUser?.displayName ?? 'User';
    } catch (_) {
      return currentUser?.displayName ?? 'User';
    }
  }

  // ── Human-readable Firebase error messages ──────────────────────────────────

  String _friendlyError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'This email is already registered. Try logging in.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'No internet connection. Check your network.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}

// ── Result wrapper ────────────────────────────────────────────────────────────

class AuthResult {
  final User? user;
  final String? error;
  bool get isSuccess => error == null;

  const AuthResult._({this.user, this.error});
  factory AuthResult.success(User? user) => AuthResult._(user: user);
  factory AuthResult.error(String msg) => AuthResult._(error: msg);
}
