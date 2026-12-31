import 'package:truagain/constants/business_info.dart';
import 'package:truagain/common/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:pdf/pdf.dart';

import '../../constants/colors.dart';
import '../../common/subscription_required_dialog.dart';
import '../../common/tru_again_membership.dart';
import '../../common/tru_again_ui.dart';
import '../../auth/controller/refral_services.dart';
import '../controller/referral_controller.dart';

import 'referral_user_detail_screen.dart';

class ReferralOverviewScreen extends StatefulWidget {
  const ReferralOverviewScreen({Key? key}) : super(key: key);

  @override
  _ReferralOverviewScreenState createState() => _ReferralOverviewScreenState();
}

class _ReferralOverviewScreenState extends State<ReferralOverviewScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _referralLinkController =
      TextEditingController();
  final ReferralController _referralController = Get.find<ReferralController>();
  bool _isLoadingEmailSend = false;

  // You can customize these values based on your app's data
  String _referrerName = "";
  String _referralCode = "";
  String _referralLink = "";
  bool _isLoading = true;
  bool _hasSubscriptionAccess = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not logged in');
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      if (!userDoc.exists) {
        throw Exception('User document not found');
      }

      final userData = userDoc.data() as Map<String, dynamic>;
      final bool hasAccess = hasActiveMembershipFromMap(userData);
      final rawCode = (userData['referralCode'] ?? '').toString().trim();
      final resolvedCode = rawCode.isNotEmpty ? rawCode : userId;
      final resolvedLink =
          '$kWebsiteUrl/referral/$resolvedCode';

      _referralLinkController.text = resolvedLink;
      setState(() {
        _referrerName = userData['name'] ?? "";
        _referralCode = resolvedCode;
        _referralLink = resolvedLink;
        _hasSubscriptionAccess = hasAccess;
        _isLoading = false;
      });
      if (!hasAccess && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showSubscriptionRequiredDialog(context);
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _referralLinkController.dispose();
    super.dispose();
  }

  /// Get count of qualified referrals (users with 3+ on-time payments)
  int _getQualifiedReferralsCount() {
    return _referralController.referralUsers
        .where((user) => user.onTimePayments >= 3)
        .length;
  }

  /// The last finished step: -1 for none, 1 for a used link, 2 for a
  /// successful referral.
  int _getReferralStep() {
    if (_getQualifiedReferralsCount() > 0) return 2;
    return _referralController.referralUsers.isEmpty ? -1 : 1;
  }

  /// Calculate total earnings based on qualified referrals
  int _getTotalEarnings() {
    // Get the payouts from _referralController, sum all of them and return here
    final payouts = _referralController.userPayouts;
    double total = 0.0;
    for (final payout in payouts) {
      final amount = payout['amount'];
      if (amount is num) {
        total += amount.toDouble();
      } else if (amount is String) {
        final parsed = double.tryParse(amount);
        if (parsed != null) total += parsed;
      }
    }
    return total.toInt();
  }

  Future<void> _sendReferralEmail() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      showTruAgainSnack(context, 'Please enter an email address.', isError: true);
      return;
    }

    // Basic email validation
    if (!isValidEmail(email)) {
      showTruAgainSnack(
        context,
        'Please enter a valid email address.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isLoadingEmailSend = true;
    });

    try {
      final result = await ReferralEmailService.sendReferralEmail(
        recipientEmail: email,
        referrerName: _referrerName,
        referralCode: _referralCode,
      );

      if (result['success']) {
        _emailController.clear();
        if (mounted) {
          showTruAgainSnack(
            context,
            'Referral email sent successfully!',
            isSuccess: true,
          );
        }
      } else {
        if (mounted) ReferralEmailService.showResultDialog(context, result);
      }
    } catch (e) {
      debugPrint('Error sending referral email: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'The invite could not be sent. Please try again.',
          isError: true,
        );
      }
    } finally {
      setState(() {
        _isLoadingEmailSend = false;
      });
    }
  }

  Widget _buildPayoutManagementSection(BuildContext context) {
    return Obx(() {
      if (_referralController.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      final payouts = _referralController.userPayouts;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Payout Management',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              if (payouts.isNotEmpty)
                ElevatedButton(
                  onPressed: () async {
                    final pdf = pw.Document();
                    pdf.addPage(
                      pw.Page(
                        build: (pw.Context context) {
                          return pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('Payouts',
                                  style: pw.TextStyle(
                                      fontSize: 18,
                                      fontWeight: pw.FontWeight.bold)),
                              pw.SizedBox(height: 12),
                              pw.Table.fromTextArray(
                                headers: ['Name', 'Email', 'Amount', 'Status'],
                                data: payouts
                                    .map((e) => [
                                          e['name'],
                                          e['email'],
                                          '\$${e['amount']}',
                                          e['status']
                                        ])
                                    .toList(),
                              ),
                            ],
                          );
                        },
                      ),
                    );

                    await Printing.layoutPdf(
                      onLayout: (PdfPageFormat format) async => pdf.save(),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryButtonColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  child: const Text('Export PDF'),
                ),
            ],
          ),
          const SizedBox(height: 16),

          if (payouts.isEmpty)
            const _EmptyReferralCard(
              icon: Icons.payment_outlined,
              title: 'No payouts available',
              message: 'Payouts will appear here once referrals qualify',
            )
          else
            for (final payout in payouts)
              _ReferralRowCard(
                name: payout['name']?.toString() ?? 'N/A',
                email: payout['email']?.toString() ?? 'N/A',
                amount: '\$${payout['amount'] ?? '0'}',
                status: payout['status']?.toString() ?? 'Pending',
                statusColor: _getStatusColor(payout['status']?.toString()),
              ),
        ],
      );
    });
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'paid':
        return Colors.green.shade700;
      case 'pending':
        return Colors.orange.shade700;
      case 'rejected':
      case 'failed':
      case 'cancelled':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  /// Overall payout status for the summary card, based on the real payouts.
  String _getPayoutStatusLabel() {
    final statuses = _referralController.userPayouts
        .map((payout) => payout['status']?.toString().toLowerCase());
    if (statuses.contains('pending')) return 'Pending';
    if (statuses.contains('paid')) return 'Paid';
    return 'None yet';
  }

  Widget _buildCard({
    required String title,
    required String value,
    required String subtitle,
    required Color bgColor,
    required Color textColor,
    Color? accentColor,
  }) {
    final bool isDark = bgColor == AppColors.trustNavy;
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14.r),
        border: isDark ? null : Border.all(color: TruAgainUI.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: TextStyle(
                color: isDark ? const Color(0xFFCBD5E1) : TruAgainUI.textSecondary,
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            value,
            style: TextStyle(
              color: accentColor ?? textColor,
              fontSize: 22.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.78)
                  : TruAgainUI.textSecondary,
              fontSize: 11.sp,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserDetailsSection() {
    return Obx(() {
      if (_referralController.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      final users = _referralController.referralUsers;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
               Text(
                'Referrals Management',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              
            ],
          ),
          const SizedBox(height: 16),

          if (users.isEmpty)
            const _EmptyReferralCard(
              icon: Icons.people_outline,
              title: 'No referrals yet',
              message: 'Start sharing your referral link to see users here',
            )
          else
            for (final user in users)
              _ReferralRowCard(
                name: user.name,
                email: user.email,
                status: user.onTimePayments >= 3 ? 'Qualified' : 'Pending',
                statusColor: user.onTimePayments >= 3
                    ? Colors.green.shade700
                    : Colors.orange.shade700,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReferralUserDetailScreen(user: user),
                  ),
                ),
              ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Referral Program',
        backgroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : !_hasSubscriptionAccess
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(24.w),
                      decoration: TruAgainUI.cardDecoration(radius: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56.w,
                            height: 56.w,
                            decoration: const BoxDecoration(
                              color: TruAgainUI.goldBg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.workspace_premium_outlined,
                              size: 28.sp,
                              color: TruAgainUI.goldText,
                            ),
                          ),
                          SizedBox(height: 14.h),
                          Text(
                            'Membership Required',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w800,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            'Only active TruAgain subscribers can access the Referral Program and earn \$20/month per qualified referral.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: TruAgainUI.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          SizedBox(height: 18.h),
                          TruAgainPrimaryButton(
                            label: 'View Membership Plans',
                            icon: Icons.credit_card_outlined,
                            onPressed: () =>
                                showSubscriptionRequiredDialog(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TruAgainNavyBanner(
                    eyebrowIcon: Icons.card_giftcard_outlined,
                    eyebrowText: 'TRUAGAIN AFFILIATE',
                    title: 'Invite & Earn \$20',
                    subtitle:
                        'Share your referral link and earn \$20/month for every friend who completes 3 on-time payments.',
                  ),
                  SizedBox(height: 14.h),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    crossAxisSpacing: 10.w,
                    mainAxisSpacing: 10.h,
                    childAspectRatio: 1.15,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildCard(
                        title: 'Total Referrals',
                        value: '${_referralController.referralUsers.length}',
                        subtitle: 'Signed up with your link',
                        bgColor: Colors.white,
                        textColor: TruAgainUI.textPrimary,
                        accentColor: AppColors.primaryButtonColor,
                      ),
                      _buildCard(
                        title: 'Qualified',
                        value: '${_getQualifiedReferralsCount()}',
                        subtitle: 'Completed 3+ payments',
                        bgColor: Colors.white,
                        textColor: TruAgainUI.textPrimary,
                        accentColor: TruAgainUI.successText,
                      ),
                      _buildCard(
                        title: 'Total Earnings',
                        value: '\$${_getTotalEarnings()}',
                        subtitle: 'Cumulative commissions',
                        bgColor: Colors.white,
                        textColor: TruAgainUI.textPrimary,
                        accentColor: TruAgainUI.goldText,
                      ),
                      _buildCard(
                        title: 'Payout Status',
                        value: _getPayoutStatusLabel(),
                        subtitle: 'Pending or paid rewards',
                        bgColor: Colors.white,
                        textColor: TruAgainUI.textPrimary,
                        accentColor: AppColors.primaryButtonColor,
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: TruAgainUI.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Eligibility Progress',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'When someone signs up using your code and completes 3 on-time payments, you qualify to earn.',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: TruAgainUI.textSecondary,
                          ),
                        ),
                        SizedBox(height: 14.h),
                        ReferralProgressBar(currentStep: _getReferralStep()),
                        SizedBox(height: 14.h),
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: TruAgainUI.surfaceSoft,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(color: TruAgainUI.border),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 30.w,
                                height: 30.w,
                                decoration: const BoxDecoration(
                                  color: TruAgainUI.goldBg,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.lightbulb_outline_rounded,
                                  color: TruAgainUI.goldText,
                                  size: 16.sp,
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Eligibility Rules',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w700,
                                        color: TruAgainUI.textPrimary,
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      '• Only active subscribers can become affiliates\n'
                                      '• Payouts begin after 90 days (3 billing cycles)\n'
                                      '• Earn \$20/month per qualified active referral',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: TruAgainUI.textSecondary,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: TruAgainUI.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Refer & Earn',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'Share your personal referral link or send an invite by email.',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: TruAgainUI.textSecondary,
                          ),
                        ),
                        SizedBox(height: 12.h),
                        TextField(
                          readOnly: true,
                          controller: _referralLinkController,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: TruAgainUI.textPrimary,
                          ),
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Referral link',
                            prefixIcon: Icon(
                              Icons.link_rounded,
                              size: 18.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(
                                Icons.copy_rounded,
                                color: AppColors.primaryButtonColor,
                              ),
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: _referralLink),
                                );
                                if (mounted) {
                                  showTruAgainSnack(
                                    context,
                                    'Referral link copied to clipboard!',
                                    isSuccess: true,
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                        SizedBox(height: 12.h),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                onChanged: (_) => setState(() {}),
                                decoration: TruAgainUI.inputDecoration(
                                  hintText: 'Enter friend email address',
                                  prefixIcon: Icon(
                                    Icons.email_outlined,
                                    size: 18.sp,
                                    color: TruAgainUI.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            ElevatedButton.icon(
                              onPressed: (_isLoadingEmailSend ||
                                      _emailController.text.trim().isEmpty)
                                  ? null
                                  : _sendReferralEmail,
                              icon: _isLoadingEmailSend
                                  ? SizedBox(
                                      width: 16.w,
                                      height: 16.w,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(Icons.send_rounded, size: 16.sp),
                              label: Text(
                                'Send',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: AppColors.primaryButtonColor,
                                disabledBackgroundColor:
                                    const Color(0xFFE5E7EB),
                                foregroundColor: Colors.white,
                                disabledForegroundColor:
                                    const Color(0xFF9CA3AF),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 14.h,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 18.h),
                  _buildUserDetailsSection(),
                  SizedBox(height: 18.h),
                  _buildPayoutManagementSection(context),
                  SizedBox(height: 24.h),
                ],
              ),
            ),
    );
  }
}

/// One referral or payout that fits the phone width. Shows an arrow when it
/// can be opened.
class _ReferralRowCard extends StatelessWidget {
  final String name;
  final String email;
  final String status;
  final Color statusColor;
  final String? amount;
  final VoidCallback? onTap;

  const _ReferralRowCard({
    required this.name,
    required this.email,
    required this.status,
    required this.statusColor,
    this.amount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      clipBehavior: Clip.antiAlias,
      decoration: TruAgainUI.cardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(14.r),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                          color: TruAgainUI.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 12.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (amount != null) ...[
                      Text(
                        amount!,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4.h),
                    ],
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
                if (onTap != null) ...[
                  SizedBox(width: 4.w),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22.sp,
                    color: TruAgainUI.hint,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when there are no referrals or payouts yet.
class _EmptyReferralCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _EmptyReferralCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24.r),
      decoration: TruAgainUI.cardDecoration(),
      child: Column(
        children: [
          Icon(icon, size: 44.sp, color: TruAgainUI.hint),
          SizedBox(height: 12.h),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: TruAgainUI.textPrimary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.sp, color: TruAgainUI.textSecondary),
          ),
        ],
      ),
    );
  }
}

class ReferralProgressBar extends StatelessWidget {
  final int currentStep; // The last finished step, or -1 for none

  const ReferralProgressBar({Key? key, required this.currentStep})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final steps = ['Referral Share', 'Referral Used', 'Successful'];
    final colors = [
      [const Color(0xFF8E2DE2), const Color(0xFF4A00E0)], // Purple gradient
      [Colors.grey, Colors.grey], // Inactive
      [const Color(0xFFFF416C), const Color(0xFFFF4B2B)], // Red gradient
    ];

    return Column(
      children: [
        Row(
          children: List.generate(steps.length * 2 - 1, (index) {
            if (index % 2 == 0) {
              int stepIndex = index ~/ 2;
              bool isCompleted = stepIndex <= currentStep;
              return Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isCompleted
                      ? LinearGradient(colors: colors[stepIndex])
                      : const LinearGradient(
                          colors: [Colors.grey, Colors.grey]),
                ),
                child: isCompleted
                    ? const Icon(Icons.check, color: Colors.white, size: 16)
                    : null,
              );
            } else {
              int prev = (index - 1) ~/ 2;
              bool isLineCompleted = prev < currentStep;
              return Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    gradient: isLineCompleted
                        ? LinearGradient(colors: colors[prev])
                        : const LinearGradient(
                            colors: [Colors.grey, Colors.grey]),
                  ),
                ),
              );
            }
          }),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: steps
              .map((label) => Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ))
              .toList(),
        )
      ],
    );
  }
}
