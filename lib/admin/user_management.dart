import 'dart:convert';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_echarts/flutter_echarts.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/admin_user_profile_screen.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/auth/model/User_model.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/common/user_activity_service.dart';

import 'admin_content_management_screen.dart';
import 'view_all_users_screen.dart';

class UserManagementScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const UserManagementScreen({
    super.key,
    this.onSelectTab,
  });

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  String _selectedTimeFilter = '7D';
  String _memberSearchQuery = '';
  final TextEditingController _memberSearchController = TextEditingController();

  List<UserModel> _users = [];
  bool _isLoading = true;
  String? _error;

  Map<String, int> _activeUsersWeekly = {};
  int _totalUsers = 0;
  int _totalMonthly = 0;
  int _totalAnnual = 0;
  int _totalNotSubscribed = 0;
  double _monthlyPercentage = 0;
  double _annualPercentage = 0;
  double _notSubscribedPercentage = 0;

  @override
  void initState() {
    super.initState();
    _fetchUsersAndStats();
  }

  @override
  void dispose() {
    _memberSearchController.dispose();
    super.dispose();
  }

  Future<void> _fetchUsersAndStats() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final querySnapshot =
          await FirebaseFirestore.instance.collection('users').get();
      if (!mounted) return;
      // The admin is not a member, so the numbers leave them out.
      final adminId = FirebaseAuth.instance.currentUser?.uid;
      final users = querySnapshot.docs
          .where((doc) => doc.id != adminId)
          .map((doc) => UserModel.fromMap(doc.data(), documentId: doc.id))
          .toList();

      _users = users;
      _totalUsers = users.length;
      _totalMonthly = users.where((u) => u.subscriptionType == 'months').length;
      _totalAnnual = users.where((u) => u.subscriptionType == 'years').length;
      _totalNotSubscribed = users
          .where((u) => u.subscriptionType.isEmpty || u.subscriptionType == '')
          .length;

      if (_totalUsers > 0) {
        _monthlyPercentage = (_totalMonthly / _totalUsers) * 100;
        _annualPercentage = (_totalAnnual / _totalUsers) * 100;
        _notSubscribedPercentage = (_totalNotSubscribed / _totalUsers) * 100;
      } else {
        _monthlyPercentage = 0;
        _annualPercentage = 0;
        _notSubscribedPercentage = 0;
      }

      final int days = _getDaysFromFilter(_selectedTimeFilter);
      _activeUsersWeekly =
          await UserActivityService.getActiveUsersForTimeRange(days);

      await UserActivityService.cleanupInactiveUsers();

      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      log('Error fetching users and stats: $e');
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  int _getDaysFromFilter(String filter) {
    switch (filter) {
      case '7D':
        return 7;
      case '30D':
        return 30;
      case '90D':
        return 90;
      case '120D':
        return 120;
      default:
        return 7;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAdminTopBar(),
      endDrawer: TruAgainAdminDrawer(
        activeTabIndex: 3,
        onSelectTab: widget.onSelectTab,
        onManageContent: () {
          Get.to(() => const AdminContentManagementScreen());
        },
        onViewAllUsers: () {
          Get.to(() => const ViewAllUsersScreen());
        },
      ),
      body: Column(
        children: [
          TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.insights_outlined,
            eyebrowText: 'TruAgain Insights',
            title: 'User Statistics',
            subtitle:
                'Monitor active users, subscription mix, and member growth.',
            trailing: ElevatedButton.icon(
              onPressed: () {
                Get.to(() => const ViewAllUsersScreen());
              },
              icon: Icon(
                Icons.people_outline_rounded,
                size: 16.sp,
                color: Colors.white,
              ),
              label: Text(
                'All Users',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AdminDesign.blue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9.r),
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(child: CustomLoadingIndicator(size: 25.w))
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: TruAgainUI.danger),
                              ),
                              SizedBox(height: 12.h),
                              ElevatedButton(
                                onPressed: _fetchUsersAndStats,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AdminDesign.blue,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchUsersAndStats,
                        color: AdminDesign.blue,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 28.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildKpiGrid(),
                              SizedBox(height: 14.h),
                              _buildActiveUsersSection(),
                              SizedBox(height: 14.h),
                              _buildSubscriptionBreakdownSection(),
                              SizedBox(height: 14.h),
                              _buildSubscribedUsersSection(),
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid() {
    final int paidCount = _totalMonthly + _totalAnnual;
    final int paidPct =
        _totalUsers > 0 ? ((paidCount / _totalUsers) * 100).round() : 0;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiStatCard(
                label: 'TOTAL USERS',
                value: '$_totalUsers',
                valueColor: AdminDesign.navy,
                icon: Icons.groups_outlined,
                iconBg: AdminDesign.mutedSurface,
                iconColor: AdminDesign.navy,
                badgeWidget: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: TruAgainUI.successBg,
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: Text(
                    '$paidPct% paid',
                    style: TextStyle(
                      fontSize: 10.5.sp,
                      fontWeight: FontWeight.w700,
                      color: TruAgainUI.successText,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: _KpiStatCard(
                label: 'MONTHLY SUB',
                value: '$_totalMonthly',
                valueColor: AdminDesign.blue,
                icon: Icons.person_outline_rounded,
                iconBg: AdminDesign.blueBg,
                iconColor: AdminDesign.blue,
                subLabel: 'Active monthly',
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        Row(
          children: [
            Expanded(
              child: _KpiStatCard(
                label: 'ANNUAL SUB',
                value: '$_totalAnnual',
                valueColor: AdminDesign.goldText,
                icon: Icons.workspace_premium_outlined,
                iconBg: AdminDesign.goldBg,
                iconColor: AdminDesign.goldText,
                subLabel: 'Active annual',
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: _KpiStatCard(
                label: 'NOT SUBSCRIBED',
                value: '$_totalNotSubscribed',
                valueColor: AdminDesign.navy,
                icon: Icons.person_off_outlined,
                iconBg: AdminDesign.mutedSurface,
                iconColor: AdminDesign.slateText,
                subLabel: 'Free accounts',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActiveUsersSection() {
    final List<String> xAxisData = _activeUsersWeekly.keys.toList();
    final List<num> seriesData =
        xAxisData.map((key) => _activeUsersWeekly[key] ?? 0).toList();
    final int peak = seriesData.isEmpty
        ? 0
        : seriesData.map((e) => e.toInt()).reduce((a, b) => a > b ? a : b);
    final int days = _getDaysFromFilter(_selectedTimeFilter);

    final String echartOption = '''
    {
      "grid": {
        "left": "3%",
        "right": "4%",
        "top": "10%",
        "bottom": "4%",
        "containLabel": true
      },
      "xAxis": {
        "type": "category",
        "data": ${jsonEncode(xAxisData)},
        "axisLine": { "lineStyle": { "color": "#E2E8F0" } },
        "axisTick": { "alignWithLabel": true },
        "axisLabel": { "fontSize": 10, "color": "#64748B" }
      },
      "yAxis": {
        "type": "value",
        "minInterval": 1,
        "splitLine": { "lineStyle": { "color": "#F1F5F9", "type": "dashed" } },
        "axisLabel": { "fontSize": 10, "color": "#64748B" }
      },
      "series": [{
        "name": "Active Users",
        "data": ${jsonEncode(seriesData)},
        "type": "bar",
        "barWidth": "44%",
        "itemStyle": {
          "color": "#0754C7",
          "borderRadius": [6, 6, 0, 0]
        }
      }]
    }
    ''';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Users',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: AdminDesign.navy,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Daily activity over the last $days days (Peak: $peak)',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: AdminDesign.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              TruAgainSegmentedTabs(
                labels: const ['7D', '30D', '90D', '120D'],
                selectedIndex: const ['7D', '30D', '90D', '120D']
                    .indexOf(_selectedTimeFilter),
                expand: false,
                onSelected: (index) {
                  final val = const ['7D', '30D', '90D', '120D'][index];
                  if (val != _selectedTimeFilter) {
                    setState(() => _selectedTimeFilter = val);
                    _fetchUsersAndStats();
                  }
                },
              ),
            ],
          ),
          SizedBox(height: 14.h),
          SizedBox(
            height: 210.h,
            width: double.infinity,
            child: Echarts(
              key: ValueKey('$_selectedTimeFilter-${_users.length}'),
              option: echartOption,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionBreakdownSection() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subscription Breakdown',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w700,
              color: AdminDesign.navy,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            'Distribution across active plans and free accounts',
            style: TextStyle(
              fontSize: 11.5.sp,
              color: AdminDesign.mutedText,
            ),
          ),
          SizedBox(height: 16.h),
          SizedBox(
            height: 170.h,
            child: _totalUsers > 0
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 48.r,
                          sections: [
                            PieChartSectionData(
                              color: AdminDesign.blue,
                              value: _monthlyPercentage,
                              showTitle: false,
                              radius: 26.r,
                            ),
                            PieChartSectionData(
                              color: AdminDesign.gold,
                              value: _annualPercentage,
                              showTitle: false,
                              radius: 26.r,
                            ),
                            PieChartSectionData(
                              color: const Color(0xFF94A3B8),
                              value: _notSubscribedPercentage,
                              showTitle: false,
                              radius: 26.r,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$_totalUsers',
                            style: TextStyle(
                              fontSize: 22.sp,
                              fontWeight: FontWeight.w800,
                              color: AdminDesign.navy,
                            ),
                          ),
                          Text(
                            'TOTAL USERS',
                            style: TextStyle(
                              fontSize: 9.sp,
                              fontWeight: FontWeight.w700,
                              color: AdminDesign.mutedText,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : const Center(child: Text('No user data for chart')),
          ),
          SizedBox(height: 16.h),
          const Divider(height: 1, color: AdminDesign.mutedSurface),
          SizedBox(height: 12.h),
          _breakdownRow(
            color: AdminDesign.blue,
            label: 'Monthly Subscribed',
            count: _totalMonthly,
            pct: _monthlyPercentage,
          ),
          SizedBox(height: 8.h),
          _breakdownRow(
            color: AdminDesign.gold,
            label: 'Annual Subscribed',
            count: _totalAnnual,
            pct: _annualPercentage,
          ),
          SizedBox(height: 8.h),
          _breakdownRow(
            color: const Color(0xFF94A3B8),
            label: 'Not Subscribed',
            count: _totalNotSubscribed,
            pct: _notSubscribedPercentage,
          ),
        ],
      ),
    );
  }

  Widget _breakdownRow({
    required Color color,
    required String label,
    required int count,
    required double pct,
  }) {
    return Row(
      children: [
        Container(
          width: 9.w,
          height: 9.w,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w500,
              color: AdminDesign.navy,
            ),
          ),
        ),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
            color: AdminDesign.navy,
          ),
        ),
        SizedBox(width: 10.w),
        SizedBox(
          width: 34.w,
          child: Text(
            '${pct.toStringAsFixed(0)}%',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.sp,
              color: AdminDesign.mutedText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubscribedUsersSection() {
    final monthlyUsers =
        _users.where((u) => u.subscriptionType == 'months').toList();
    final annualUsers =
        _users.where((u) => u.subscriptionType == 'years').toList();
    final allSubscribed = [...annualUsers, ...monthlyUsers];

    final q = _memberSearchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? allSubscribed
        : allSubscribed
            .where((u) =>
                u.displayName.toLowerCase().contains(q) ||
                u.email.toLowerCase().contains(q))
            .toList();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Subscribed Members',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: AdminDesign.navy,
                ),
              ),
              SizedBox(width: 8.w),
              TruAgainStatusBadge.monthly(
                label: '${allSubscribed.length} active',
              ),
            ],
          ),
          SizedBox(height: 12.h),
          SizedBox(
            height: 40.h,
            child: TextField(
              controller: _memberSearchController,
              onChanged: (v) => setState(() => _memberSearchQuery = v),
              style: TextStyle(fontSize: 13.sp, color: AdminDesign.navy),
              decoration: TruAgainUI.inputDecoration(
                hintText: 'Search subscribed members...',
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 17.sp,
                  color: AdminDesign.mutedText,
                ),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          if (filtered.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No matching subscribed members found.'),
              ),
            )
          else
            Column(
              children: [
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length > 6 ? 6 : filtered.length,
                  separatorBuilder: (_, __) => const Divider(
                    height: 14,
                    color: AdminDesign.mutedSurface,
                  ),
                  itemBuilder: (context, index) {
                    final user = filtered[index];
                    final isAnnual = user.subscriptionType == 'years';
                    return InkWell(
                      onTap: () =>
                          Get.to(() => AdminUserProfileScreen(user: user)),
                      borderRadius: BorderRadius.circular(10.r),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 4.h),
                        child: Row(
                          children: [
                            TruAgainUserAvatar(
                              imageUrl: user.userAvatar,
                              name: user.displayName,
                              radius: 19,
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AdminDesign.navy,
                                    ),
                                  ),
                                  if (user.email.isNotEmpty)
                                    Text(
                                      user.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        color: AdminDesign.mutedText,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(width: 8.w),
                            isAnnual
                                ? TruAgainStatusBadge.annual()
                                : TruAgainStatusBadge.monthly(),
                            SizedBox(width: 4.w),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18.sp,
                              color: AdminDesign.mutedText,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (filtered.length > 6) ...[
                  SizedBox(height: 12.h),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        Get.to(() => const ViewAllUsersScreen());
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AdminDesign.blue,
                        side: const BorderSide(color: AdminDesign.cardBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                      child: const Text('View All Users'),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _KpiStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String? subLabel;
  final Widget? badgeWidget;

  const _KpiStatCard({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.subLabel,
    this.badgeWidget,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: AdminDesign.cardDecoration(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w700,
                    color: AdminDesign.mutedText,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Container(
                width: 30.w,
                height: 30.w,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16.sp, color: iconColor),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                  height: 1.0,
                ),
              ),
              const Spacer(),
              if (badgeWidget != null)
                badgeWidget!
              else if (subLabel != null)
                Flexible(
                  child: Text(
                    subLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: AdminDesign.mutedText,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
