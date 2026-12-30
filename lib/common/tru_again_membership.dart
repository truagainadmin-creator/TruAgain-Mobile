import '../auth/model/User_model.dart';

/// Returns true when [user] has an active paid membership or free trial access.
bool hasActiveMembership(UserModel? user) {
  if (user == null) return false;
  return user.isSubscribed || user.hasFreeTrial == true;
}

/// Returns true when a raw Firestore `users/{uid}` map represents an active
/// paid membership (without requiring a non-empty `subscriptionId`) or trial.
bool hasActiveMembershipFromMap(Map<String, dynamic>? data) {
  if (data == null) return false;
  if (data['hasFreeTrial'] == true) return true;
  if (data['isSubscribed'] != true) return false;
  final status =
      (data['subscriptionStatus'] ?? '').toString().trim().toLowerCase();
  return status.isEmpty || status == 'active';
}
