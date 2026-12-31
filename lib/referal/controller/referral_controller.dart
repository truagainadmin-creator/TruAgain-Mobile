import 'dart:developer';
import 'package:truagain/common/app_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

import '../../auth/model/subscription_type.dart';
import '../model/referral_models.dart';

class ReferralController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  var isLoading = false.obs;
  var referralUsers = <ReferralUser>[].obs;
  var currentUserReferrals = <String>[].obs;
  var eligibilityStatus = EligibilityStatus().obs;
  var existingPayout = Rxn<Payout>();
  var isPayoutPending = false.obs;
  var userPayouts = <Map<String, dynamic>>[].obs;

  // Constants
  static const double payoutAmount = 20.0;

  @override
  void onInit() {
    super.onInit();
    // Listen to authentication state changes
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        clearAllData();
        // User logged in, fetch their data
        log('User logged in: ${user.uid}, fetching referral data');
        fetchCurrentUserReferrals();
        fetchUserPayouts();
      } else {
        // User logged out, clear all data
        log('User logged out, clearing referral data');
        clearAllData();
      }
    });
  }

  /// Clear all data when user logs out
  void clearAllData() {
    log('Clearing all referral data - user logged out or data invalid');
    referralUsers.clear();
    currentUserReferrals.clear();
    userPayouts.clear();
    eligibilityStatus.value = EligibilityStatus();
    existingPayout.value = null;
    isLoading.value = false;
  }

  /// Manually refresh all data for the current user
  Future<void> refreshData() async {
    await fetchCurrentUserReferrals();
    await fetchUserPayouts();
  }

  /// Fetch current user's referral list
  Future<void> fetchCurrentUserReferrals() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        clearAllData();
        return;
      }

      final userDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();
      if (userDoc.exists) {
        final userData = userDoc.data();
        final referrals = List<String>.from(userData?['referrals'] ?? []);
        currentUserReferrals.value = referrals;
        log('Found ${referrals.length} referrals for user: ${currentUser.uid}');

        // Fetch detailed user information for each referral
        await fetchReferralUsersDetails();
      } else {
        // User document doesn't exist, clear data
        log('User document not found in Firestore, clearing data');
        clearAllData();
      }
    } catch (e) {
      log('Error fetching user referrals: $e');
      clearAllData();
      showAppMessage('Error', 'Failed to fetch referrals', isError: true);
    }
  }

  /// Fetch detailed information for all referred users
  Future<void> fetchReferralUsersDetails() async {
    try {
      isLoading.value = true;
      final uniqueIds = currentUserReferrals
          .where((id) => id.trim().isNotEmpty)
          .toSet()
          .toList();
      if (uniqueIds.isEmpty) {
        referralUsers.clear();
        return;
      }

      final docs = await Future.wait(
        uniqueIds.map(_getReferredMember),
      );
      final users = docs
          .nonNulls
          .where((doc) => doc.data() != null)
          .map((doc) => ReferralUser.fromMap(doc.data()!, doc.id))
          .toList();

      referralUsers.value = users;
      log('Fetched ${users.length} referral user details');
    } catch (e) {
      log('Error fetching referral users details: $e');
      showAppMessage('Error', 'Failed to fetch user details', isError: true);
    } finally {
      isLoading.value = false;
    }
  }

  /// The full profile of a member this user referred, or null when it can no
  /// longer be read, for example after that member deleted the account.
  Future<DocumentSnapshot<Map<String, dynamic>>?> _getReferredMember(
      String userId) async {
    try {
      return await _firestore.collection('users').doc(userId).get();
    } catch (e) {
      log('Referred member could not be read: $e');
      return null;
    }
  }

  /// Check eligibility status for a specific user
  Future<EligibilityStatus> checkEligibility(ReferralUser user) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return EligibilityStatus();

      bool isPayoutEligible = false;
      bool isCurrentMonthPaid = false;
      bool canGetCashPayouts = currentUserReferrals.length >= 1;

      // Check payout eligibility based on subscription type
      if (user.subscriptionType == SubscriptionType.months.value) {
        if (user.activeDays >= 90 && user.onTimePayments >= 3) {
          isPayoutEligible = true;
        }
      } else if (user.subscriptionType == SubscriptionType.years.value) {
        if (user.activeDays >= 90) {
          isPayoutEligible = true;
        }
      }

      // Check if payout already exists for current month
      final now = DateTime.now();
      final payoutQuery = await _firestore
          .collection('payouts')
          .where('referrer', isEqualTo: currentUser.uid)
          .where('referee', isEqualTo: user.id)
          .where('month', isEqualTo: now.month)
          .where('year', isEqualTo: now.year)
          .get();

      if (payoutQuery.docs.isNotEmpty) {
        isCurrentMonthPaid = true;
        final payoutData = payoutQuery.docs.first.data();
        existingPayout.value =
            Payout.fromMap(payoutData, payoutQuery.docs.first.id);
      }

      return EligibilityStatus(
        isPayoutEligible: isPayoutEligible,
        isCurrentMonthPaid: isCurrentMonthPaid,
        canGetCashPayouts: canGetCashPayouts,
      );
    } catch (e) {
      log('Error checking eligibility: $e');
      return EligibilityStatus();
    }
  }

  /// Apply for payout
  Future<bool> applyForPayout(ReferralUser user, PayoutType payoutType) async {
    try {
      isPayoutPending.value = true;
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      // Get current user data
      final currentUserDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();
      if (!currentUserDoc.exists) return false;

      final currentUserData = currentUserDoc.data()!;
      final eligibility = await checkEligibility(user);

      if (!eligibility.isPayoutEligible) {
        showAppMessage('Error', 'Payout not eligible', isError: true);
        return false;
      }

      if (eligibility.isCurrentMonthPaid) {
        showAppMessage('Error', 'Payout already applied for current month', isError: true);
        return false;
      }

      if (payoutType == PayoutType.cashPayout &&
          !eligibility.canGetCashPayouts) {
        showAppMessage('Error', 'You do not qualify for cash payouts', isError: true);
        return false;
      }

      final now = DateTime.now();
      final payoutData = Payout(
        referrer: currentUser.uid,
        referee: user.id,
        referrerName: currentUserData['name'] ?? '',
        refereeName: user.name,
        RefereeEmail: user.email,
        month: now.month,
        year: now.year,
        amount: payoutAmount,
        type: payoutType,
        status: PayoutStatus.pending,
        createdAt: now,
      );

      await _firestore.collection('payouts').add(payoutData.toMap());

      showAppMessage('Success', 'Payout applied successfully');

      // Refresh eligibility status
      eligibilityStatus.value = await checkEligibility(user);

      return true;
    } catch (e) {
      log('Error applying for payout: $e');
      showAppMessage('Error', 'Failed to apply for payout', isError: true);
      return false;
    } finally {
      isPayoutPending.value = false;
    }
  }

  /// Fetch payouts for current user
  Future<void> fetchUserPayouts() async {
    try {
      isLoading.value = true;
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        userPayouts.clear();
        return;
      }

      // Get payouts where current user is the referrer
      final payoutsSnapshot = await _firestore
          .collection('payouts')
          .where('referrer', isEqualTo: currentUser.uid)
          .get();

      // Deduplicate referee IDs before fetching user docs in parallel
      final refereeIds = payoutsSnapshot.docs
          .map((doc) => (doc.data()['referee'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final refereeDocs = await Future.wait(
        refereeIds.map(_getReferredMember),
      );
      final Map<String, Map<String, dynamic>> refereesById = {
        for (final doc in refereeDocs.nonNulls) doc.id: doc.data() ?? {},
      };

      final payouts = payoutsSnapshot.docs.map((doc) {
        final data = doc.data();
        final refereeId = (data['referee'] ?? '').toString();
        final refereeData = refereesById[refereeId] ?? const {};

        // Standardize status value to match dropdown options
        String status = (data['status'] ?? 'PENDING').toString().toUpperCase();
        if (!['PENDING', 'PAID', 'REJECTED'].contains(status)) {
          status = 'PENDING';
        }

        return {
          'id': doc.id,
          'name': refereeData['name'] ?? 'Unknown',
          'email': refereeData['email'] ?? 'No email',
          'amount': data['amount'] ?? 0.0,
          'status': status,
          'selected': false,
        };
      }).toList();

      userPayouts.value = payouts;
      log('Fetched ${payouts.length} payouts for user');
    } catch (e) {
      log('Error fetching user payouts: $e');
      userPayouts.clear();
      showAppMessage('Error', 'Failed to fetch payout data', isError: true);
    } finally {
      isLoading.value = false;
    }
  }

  /// Update payout status
  Future<void> updatePayoutStatus(String payoutId, String newStatus) async {
    try {
      final status = PayoutStatus.fromString(newStatus).value;
      await _firestore.collection('payouts').doc(payoutId).update({
        'status': status,
      });

      // Refresh payouts after update
      await fetchUserPayouts();

      showAppMessage('Success', 'Payout status updated');
    } catch (e) {
      log('Error updating payout status: $e');
      showAppMessage('Error', 'Failed to update payout status', isError: true);
    }
  }

  /// Get formatted date string for payout
  String getPayoutDateString(int month, int year) {
    final date = DateTime(year, month);
    final monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return '${monthNames[month - 1]}, $year';
  }

  /// Get progress percentage for payments
  double getPaymentProgress(int onTimePayments) {
    return (onTimePayments / 3.0).clamp(0.0, 1.0);
  }

  /// Get progress percentage for active days
  double getActiveDaysProgress(int activeDays) {
    return (activeDays / 90.0).clamp(0.0, 1.0);
  }

  /// Check if step is completed for payment progress
  bool isPaymentStepCompleted(int step, int onTimePayments) {
    return onTimePayments >= step;
  }

  /// Check if step is completed for active days progress
  bool isActiveDaysStepCompleted(int targetDays, int activeDays) {
    return activeDays >= targetDays;
  }
}
