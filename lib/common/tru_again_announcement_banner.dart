import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/constants/colors.dart';

/// Displays the live customer announcement configured in `website_settings/general`.
class TruAgainAnnouncementBanner extends StatefulWidget {
  const TruAgainAnnouncementBanner({super.key});

  @override
  State<TruAgainAnnouncementBanner> createState() =>
      _TruAgainAnnouncementBannerState();
}

class _TruAgainAnnouncementBannerState
    extends State<TruAgainAnnouncementBanner> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _settingsStream =
      FirebaseFirestore.instance
          .collection('website_settings')
          .doc('general')
          .snapshots();
  String _dismissedText = '';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _settingsStream,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        if (data == null) return const SizedBox.shrink();

        final bool enabled = data['announcementEnabled'] == true;
        final String text = (data['announcementText'] ?? '').toString().trim();

        if (!enabled || text.isEmpty || text == _dismissedText) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.trustNavy, AppColors.confidenceBlue],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.trustNavy.withValues(alpha: 0.14),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
              child: Row(
                children: [
                  Icon(
                    Icons.campaign_rounded,
                    color: AppColors.achievementGold,
                    size: 18.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _dismissedText = text),
                    borderRadius: BorderRadius.circular(14.r),
                    child: Padding(
                      padding: EdgeInsets.all(4.r),
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.white.withValues(alpha: 0.85),
                        size: 16.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
