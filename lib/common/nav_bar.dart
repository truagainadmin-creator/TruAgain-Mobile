import 'dart:async';

import 'package:curved_labeled_navigation_bar/curved_navigation_bar.dart';
import 'package:curved_labeled_navigation_bar/curved_navigation_bar_item.dart';
import 'package:flutter/material.dart';
import 'package:truagain/common/tru_again_announcement_banner.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/ai_buddy/view/chat_screen.dart';
import 'package:truagain/common/app_data.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/common/user_activity_service.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/auditorium/auditorium_home.dart';
import 'package:truagain/dean_office/credit_report_store.dart';
import 'package:truagain/dean_office/dean_no_activity_screen.dart';
import 'package:truagain/dean_office/view/further_credit_report.dart';
import 'package:truagain/frat_houuse/view/posts_feed.dart';
import 'package:truagain/profile/view/profile_screen.dart';

class CustomNavBar extends StatefulWidget {
  final int initialPage;
  const CustomNavBar({super.key, this.initialPage = 0});

  @override
  State<CustomNavBar> createState() => _CustomNavBarState();
}

class _CustomNavBarState extends State<CustomNavBar> {
  late int _page;
  late List<Widget> _pages;
  bool _hasDeanActivity = false;

  @override
  void initState() {
    super.initState();

    // Set the initial page from the constructor or from arguments
    final args = Get.arguments;
    if (args != null && args is int) {
      _page = args;
    } else {
      _page = widget.initialPage;
    }

    _initializePages();
    unawaited(_refreshAppData());
  }

  bool get _currentDeanHasActivity =>
      AppData.shared.rawTextList.isNotEmpty || AppData.shared.date != null;

  Future<void> _refreshAppData() async {
    final hasNewReport = await CreditReportStore.sync();
    await AppData.shared.loadFromSharedPreferences();
    final updatedHasActivity = _currentDeanHasActivity;
    if (mounted && (hasNewReport || updatedHasActivity != _hasDeanActivity)) {
      setState(() {
        _hasDeanActivity = updatedHasActivity;
        _pages[1] = _buildDeanScreen(updatedHasActivity);
      });
    }
  }

  void _selectTab(int index) {
    if (index >= 0 && index < 5 && index != _page) {
      setState(() => _page = index);
      _handleTabSideEffects(index);
    }
  }

  Widget _buildDeanScreen(bool hasActivity) =>
      hasActivity
          // A new key makes the screen read the report again
          ? FurtherCreditReport(key: UniqueKey())
          : const DeanOfficeNoActivity();

  void _initializePages() {
    _hasDeanActivity = _currentDeanHasActivity;
    _pages = [
      Auditorium(onSelectTab: _selectTab),
      _buildDeanScreen(_hasDeanActivity),
      const ChatScreen(),
      const PostsFeed(
        isAutomaticallyImplyLeading: false,
      ),
      const ProfileScreen(),
    ];
  }

  void _handleTabSideEffects(int index) {
    if (index == 1) {
      unawaited(_refreshAppData());
    }
    if (index == 0) {
      try {
        final userActivityService = Get.find<UserActivityService>();
        unawaited(
          userActivityService.setUserActive().catchError((Object e) {
            debugPrint('UserActivityService setUserActive failed: $e');
          }),
        );
      } catch (e) {
        debugPrint('UserActivityService not available: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset =
        (MediaQuery.paddingOf(context).bottom - 26.0).clamp(0.0, 8.0);

    return Scaffold(
      body: Column(
        children: [
          const TruAgainAnnouncementBanner(),
          Expanded(
            child: IndexedStack(
              index: _page,
              children: _pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: ColoredBox(
        color: Colors.white,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: CurvedNavigationBar(
            index: _page,
            height: 70.0,
            iconPadding: 9.0,
            items: [
              CurvedNavigationBarItem(
                child: Image.asset(
                  'assets/images/home.png',
                  width: 19.w,
                  height: 19.h,
                  color: _page == 0
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
                label: 'Auditorium',
                labelStyle: TextStyle(
                  fontSize: 9.5.sp,
                  fontWeight: _page == 0 ? FontWeight.w600 : FontWeight.w500,
                  color: _page == 0
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
              ),
              CurvedNavigationBarItem(
                child: Image.asset(
                  'assets/images/dean.png',
                  width: 19.w,
                  height: 19.h,
                  color: _page == 1
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
                label: 'Dean Office',
                labelStyle: TextStyle(
                  fontSize: 9.5.sp,
                  fontWeight: _page == 1 ? FontWeight.w600 : FontWeight.w500,
                  color: _page == 1
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
              ),
              CurvedNavigationBarItem(
                child: Image.asset(
                  'assets/images/message.png',
                  width: 19.w,
                  height: 19.h,
                  color: _page == 2
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
                label: 'Chat',
                labelStyle: TextStyle(
                  fontSize: 9.5.sp,
                  fontWeight: _page == 2 ? FontWeight.w600 : FontWeight.w500,
                  color: _page == 2
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
              ),
              CurvedNavigationBarItem(
                child: Image.asset(
                  'assets/images/frat.png',
                  width: 19.w,
                  height: 19.h,
                  color: _page == 3
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
                label: 'Frat House',
                labelStyle: TextStyle(
                  fontSize: 9.5.sp,
                  fontWeight: _page == 3 ? FontWeight.w600 : FontWeight.w500,
                  color: _page == 3
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
              ),
              CurvedNavigationBarItem(
                child: Image.asset(
                  'assets/images/tabler_user.png',
                  width: 19.w,
                  height: 19.h,
                  color: _page == 4
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
                label: 'Personal',
                labelStyle: TextStyle(
                  fontSize: 9.5.sp,
                  fontWeight: _page == 4 ? FontWeight.w600 : FontWeight.w500,
                  color: _page == 4
                      ? AppColors.primaryButtonColor
                      : AppColors.trustNavy,
                ),
              ),
            ],
            color: Colors.white,
            buttonBackgroundColor: Colors.white,
            backgroundColor: TruAgainUI.pageBg,
            animationCurve: Curves.easeOutCubic,
            animationDuration: const Duration(milliseconds: 260),
            onTap: (index) {
              if (index == _page) return;
              setState(() => _page = index);
              _handleTabSideEffects(index);
            },
          ),
        ),
      ),
    );
  }
}
