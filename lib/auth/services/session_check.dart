import 'package:firebase_auth/firebase_auth.dart';

/// Longest wait for the login check at app start before carrying on.
const Duration kSessionCheckTimeout = Duration(seconds: 8);

/// Returns true only when Firebase says this login is no longer valid.
/// A slow or missing connection must not sign the member out.
bool isSessionRejected(Object error) {
  const rejectedCodes = {
    'user-disabled',
    'user-not-found',
    'user-token-expired',
    'user-token-revoked',
    'invalid-user-token',
  };
  return error is FirebaseAuthException && rejectedCodes.contains(error.code);
}
