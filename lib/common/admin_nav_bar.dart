import 'package:curved_labeled_navigation_bar/curved_navigation_bar.dart';
import 'package:curved_labeled_navigation_bar/curved_navigation_bar_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/constants/colors.dart';
import '../admin/admin_content_upload_screen.dart';
import '../admin/admin_disputes_screen.dart';
import '../admin/admin_posts_screen.dart';
import '../admin/admin_settings_screen.dart';
import '../admin/user_management.dart';

class AdminNavBar extends StatefulWidget {
  const AdminNavBar({super.key});

  @override
  State<AdminNavBar> createState() => _AdminNavBarState();
}

class _AdminNavBarState extends State<AdminNavBar> {
  int _page = 0;

  void _selectTab(int index) {
    if (index >= 0 && index < 5) {
      setState(() => _page = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset =
        (MediaQuery.paddingOf(context).bottom - 26.0).clamp(0.0, 8.0);
    final List<Widget> pages = [
      AdminUploadContentScreen(onSelectTab: _selectTab),
      AdminDisputesScreen(onSelectTab: _selectTab),
      AdminPostsFeed(onSelectTab: _selectTab),
      UserManagementScreen(onSelectTab: _selectTab),
      AdminSettingsScreen(onSelectTab: _selectTab),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _page,
        children: pages,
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
              'assets/images/message.png',
              width: 19.w,
              height: 19.h,
              color: _page == 0 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
            label: 'Content',
            labelStyle: TextStyle(
              fontSize: 9.5.sp,
              fontWeight: _page == 0 ? FontWeight.w600 : FontWeight.w500,
              color: _page == 0 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
          ),
          CurvedNavigationBarItem(
            child: Icon(
              Icons.description_outlined,
              size: 20.h,
              color: _page == 1 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
            label: 'Disputes',
            labelStyle: TextStyle(
              fontSize: 9.5.sp,
              fontWeight: _page == 1 ? FontWeight.w600 : FontWeight.w500,
              color: _page == 1 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
          ),
          CurvedNavigationBarItem(
            child: Image.asset(
              'assets/images/frat.png',
              width: 19.w,
              height: 19.h,
              color: _page == 2 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
            label: 'Posts',
            labelStyle: TextStyle(
              fontSize: 9.5.sp,
              fontWeight: _page == 2 ? FontWeight.w600 : FontWeight.w500,
              color: _page == 2 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
          ),
          CurvedNavigationBarItem(
            child: Icon(
              Icons.people_outline_rounded,
              size: 20.h,
              color: _page == 3 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
            label: 'Users',
            labelStyle: TextStyle(
              fontSize: 9.5.sp,
              fontWeight: _page == 3 ? FontWeight.w600 : FontWeight.w500,
              color: _page == 3 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
          ),
          CurvedNavigationBarItem(
            child: Icon(
              Icons.settings_outlined,
              size: 20.h,
              color: _page == 4 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
            label: 'Settings',
            labelStyle: TextStyle(
              fontSize: 9.5.sp,
              fontWeight: _page == 4 ? FontWeight.w600 : FontWeight.w500,
              color: _page == 4 ? AppColors.primaryButtonColor : AdminDesign.navy,
            ),
          ),
        ],
        color: Colors.white,
        buttonBackgroundColor: Colors.white,
        backgroundColor: AdminDesign.pageBg,
        animationCurve: Curves.easeOutCubic,
        animationDuration: const Duration(milliseconds: 260),
        onTap: _selectTab,
          ),
        ),
      ),
    );
  }
}
