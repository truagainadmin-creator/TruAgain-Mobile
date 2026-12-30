import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/referal/model/referral_models.dart';
import 'package:truagain/referal/view/referral_user_detail_screen.dart';

enum _PayoutChartRange { thisWeek, thisMonth, thisYear }

enum _AdminPayoutFilter { all, pending, paid, rejected }

class _AdminPayoutRecord {
  final String id;
  final String referrer;
  final String referee;
  final String referrerName;
  final String refereeName;
  final int month;
  final int year;
  final double amount;
  final String rawType;
  final String rawStatus;
  final String rejectionReason;
  final DateTime? approvedAt;

  const _AdminPayoutRecord({
    required this.id,
    required this.referrer,
    required this.referee,
    required this.referrerName,
    required this.refereeName,
    required this.month,
    required this.year,
    required this.amount,
    required this.rawType,
    required this.rawStatus,
    required this.rejectionReason,
    required this.approvedAt,
  });

  factory _AdminPayoutRecord.fromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return _AdminPayoutRecord(
      id: doc.id,
      referrer: (data['referrer'] ?? '').toString(),
      referee: (data['referee'] ?? '').toString(),
      referrerName: (data['referrerName'] ?? 'Unknown').toString(),
      refereeName: (data['refereeName'] ?? 'Unknown').toString(),
      month: (data['month'] is num) ? (data['month'] as num).toInt() : 1,
      year: (data['year'] is num)
          ? (data['year'] as num).toInt()
          : DateTime.now().year,
      amount: (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0,
      rawType: (data['type'] ?? 'SUBSCRIPTION_DISCOUNT').toString(),
      rawStatus: (data['status'] ?? 'Pending').toString(),
      rejectionReason: (data['rejectionReason'] ?? '').toString(),
      approvedAt: _parseFirestoreDate(data['approvedAt']),
    );
  }

  String get normalizedStatus {
    final lower = rawStatus.trim().toLowerCase();
    if (lower == 'paid') return 'Paid';
    if (lower == 'rejected') return 'Rejected';
    return 'Pending';
  }

  bool get isSubscriptionDiscount =>
      rawType.trim().toUpperCase() == 'SUBSCRIPTION_DISCOUNT' ||
      rawType.trim().toLowerCase() == 'subscriptiondiscount';

  String get readableType {
    final clean = rawType.replaceAll('_', ' ').trim();
    if (clean.isEmpty) return 'Subscription Discount';
    if (rawType.trim().toLowerCase() == 'subscriptiondiscount') {
      return 'Subscription Discount';
    }
    if (rawType.trim().toLowerCase() == 'cashpayout') {
      return 'Cash Payout';
    }
    return clean
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty
            ? ''
            : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  bool get isPastPeriod {
    final now = DateTime.now();
    return (now.month > month && now.year >= year) || (now.year > year);
  }

  bool get canUpdateStatus => normalizedStatus == 'Pending' && !isPastPeriod;

  String get monthYearLabel {
    const months = [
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
      'December',
    ];
    final safeMonth = (month >= 1 && month <= 12) ? months[month - 1] : 'Month';
    return '$safeMonth / $year';
  }
}

class _AdminReferredUserItem {
  final ReferralUser user;
  final String payoutStatus;
  final DateTime? createdAt;

  const _AdminReferredUserItem({
    required this.user,
    required this.payoutStatus,
    required this.createdAt,
  });
}

DateTime? _parseFirestoreDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String) return DateTime.tryParse(raw);
  return null;
}

class AdminReferralScreen extends StatefulWidget {
  const AdminReferralScreen({super.key});

  @override
  State<AdminReferralScreen> createState() => _AdminReferralScreenState();
}

class _AdminReferralScreenState extends State<AdminReferralScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = true;
  bool _isUpdatingPayout = false;
  bool _isExportingPdf = false;
  bool _showAllReferredUsers = false;
  String? _error;

  _PayoutChartRange _chartRange = _PayoutChartRange.thisWeek;
  bool _sortReferredLatest = true;
  _AdminPayoutFilter _payoutFilter = _AdminPayoutFilter.all;

  List<_AdminPayoutRecord> _payouts = [];
  List<_AdminReferredUserItem> _referredUsers = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _firestore.collection('payouts').get(),
        _firestore
            .collection('users')
            .where('isSubscribed', isEqualTo: true)
            .get(),
      ]);

      final payoutsSnap = results[0];
      final usersSnap = results[1];

      final payouts = payoutsSnap.docs
          .map(_AdminPayoutRecord.fromDoc)
          .toList()
        ..sort((a, b) {
          final yearDiff = b.year.compareTo(a.year);
          return yearDiff != 0 ? yearDiff : b.month.compareTo(a.month);
        });

      final now = DateTime.now();
      final Map<String, String> currentMonthPayoutByReferee = {};
      for (final payout in payouts) {
        if (payout.month == now.month &&
            payout.year == now.year &&
            payout.referee.isNotEmpty) {
          currentMonthPayoutByReferee.putIfAbsent(
            payout.referee,
            () => payout.normalizedStatus,
          );
        }
      }

      final adminEmail = (_auth.currentUser?.email ?? '').toLowerCase();
      final List<_AdminReferredUserItem> referred = [];
      for (final doc in usersSnap.docs) {
        final data = doc.data();
        final subscriptionId = (data['subscriptionId'] ?? '').toString();
        final hasFreeTrial = data['hasFreeTrial'] == true;
        final referredBy = (data['referredBy'] ?? '').toString();
        final email = (data['email'] ?? '').toString();

        if (subscriptionId.isEmpty && !hasFreeTrial) continue;
        if (referredBy.trim().isEmpty) continue;
        if (email.toLowerCase() == adminEmail) continue;

        final createdAt = _parseFirestoreDate(data['createdAt']);
        final normalizedMap = Map<String, dynamic>.from(data);
        if (createdAt != null) {
          normalizedMap['createdAt'] = createdAt.toIso8601String();
        }
        final referralUser = ReferralUser.fromMap(normalizedMap, doc.id);
        final status = currentMonthPayoutByReferee[doc.id] ?? 'N/A';

        referred.add(
          _AdminReferredUserItem(
            user: referralUser,
            payoutStatus: status,
            createdAt: createdAt,
          ),
        );
      }

      _sortReferredList(referred, _sortReferredLatest);

      if (!mounted) return;
      setState(() {
        _payouts = payouts;
        _referredUsers = referred;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Failed to load referral dashboard: $e';
      });
    }
  }

  void _sortReferredList(List<_AdminReferredUserItem> list, bool latest) {
    list.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return latest ? bDate.compareTo(aDate) : aDate.compareTo(bDate);
    });
  }

  List<_ChartPoint> _buildChartSeries() {
    final now = DateTime.now();
    late DateTime startDate;
    late bool groupByMonth;

    switch (_chartRange) {
      case _PayoutChartRange.thisWeek:
        startDate = now.subtract(const Duration(days: 6));
        groupByMonth = false;
        break;
      case _PayoutChartRange.thisMonth:
        startDate = now.subtract(const Duration(days: 29));
        groupByMonth = false;
        break;
      case _PayoutChartRange.thisYear:
        startDate = DateTime(now.year, now.month - 11, now.day);
        groupByMonth = true;
        break;
    }

    const weekKeys = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const monthKeys = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final Map<String, double> totalsByBucket = {};
    for (final payout in _payouts) {
      if (payout.normalizedStatus != 'Paid') continue;
      final approved = payout.approvedAt;
      if (approved == null || approved.isBefore(startDate)) continue;
      final key = groupByMonth
          ? monthKeys[approved.month - 1]
          : weekKeys[approved.weekday - 1];
      totalsByBucket[key] = (totalsByBucket[key] ?? 0) + payout.amount;
    }

    final keys = groupByMonth ? monthKeys : weekKeys;
    return [
      for (int i = 0; i < keys.length; i++)
        _ChartPoint(
          index: i,
          label: keys[i],
          value: totalsByBucket[keys[i]] ?? 0,
        ),
    ];
  }

  Future<void> _updatePayoutStatus(
    _AdminPayoutRecord payout,
    String newStatus, {
    String? rejectionReason,
  }) async {
    setState(() => _isUpdatingPayout = true);
    try {
      final payoutRef = _firestore.collection('payouts').doc(payout.id);
      final Map<String, dynamic> updateData = {
        'status': newStatus,
        'approvedAt': Timestamp.now(),
        'rejectionReason':
            newStatus == 'Rejected' ? (rejectionReason ?? '').trim() : '',
      };

      if (newStatus == 'Paid' &&
          payout.isSubscriptionDiscount &&
          payout.referrer.isNotEmpty) {
        final userRef = _firestore.collection('users').doc(payout.referrer);
        final userSnap = await userRef.get();
        final currentAmt =
            (userSnap.data()?['subscriptionReferralAmount'] as num?)
                    ?.toDouble() ??
                0.0;
        await userRef.update({
          'subscriptionReferralAmount': currentAmt + payout.amount,
        });
      }

      await payoutRef.update(updateData);
      await _loadDashboardData();
      if (mounted) {
        showAdminSnack(
          context,
          'Payout status updated to $newStatus.',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(
          context,
          'Failed to update payout status: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPayout = false);
      }
    }
  }

  Future<void> _confirmAndPay(_AdminPayoutRecord payout) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Text(
          'Confirm Payout Approval',
          style: TextStyle(
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
            color: AdminDesign.navy,
          ),
        ),
        content: Text(
          'Mark \$${payout.amount.toStringAsFixed(0)} payout for ${payout.referrerName} as Paid? You cannot undo this action.',
          style: TextStyle(
            fontSize: 13.5.sp,
            color: AdminDesign.slateText,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: TruAgainUI.successText,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Confirm Paid'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _updatePayoutStatus(payout, 'Paid');
    }
  }

  Future<void> _promptAndReject(_AdminPayoutRecord payout) async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Text(
          'Enter Rejection Reason',
          style: TextStyle(
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
            color: AdminDesign.navy,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Please provide a reason for rejecting this payout.',
              style: TextStyle(
                fontSize: 13.sp,
                color: AdminDesign.mutedText,
              ),
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: TruAgainUI.inputDecoration(
                hintText: 'Reason for rejection...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = reasonController.text.trim();
              if (text.isEmpty) {
                showAdminSnack(
                  ctx,
                  'Rejection reason cannot be empty.',
                  isError: true,
                );
                return;
              }
              Navigator.of(ctx).pop(text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: TruAgainUI.danger,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason != null && reason.isNotEmpty) {
      await _updatePayoutStatus(payout, 'Rejected', rejectionReason: reason);
    }
  }

  Future<void> _exportPayoutsPdf(
    List<_AdminPayoutRecord> records, {
    required String title,
  }) async {
    if (records.isEmpty) {
      showAdminSnack(context, 'No payouts to export.');
      return;
    }
    setState(() => _isExportingPdf = true);
    try {
      final doc = pw.Document();
      final nowLabel =
          '${DateTime.now().month}/${DateTime.now().day}/${DateTime.now().year}';

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          header: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'TruAgain',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: const PdfColor.fromInt(0xFF09234B),
                    ),
                  ),
                  pw.Text(
                    nowLabel,
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800,
                ),
              ),
              pw.SizedBox(height: 12),
            ],
          ),
          build: (_) => [
            pw.TableHelper.fromTextArray(
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF09234B),
              ),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: const [
                'Id',
                'Referee',
                'Referrer',
                'Amount',
                'Type',
                'Date',
                'Status',
              ],
              data: [
                for (int i = 0; i < records.length; i++)
                  [
                    '#${i + 1}',
                    records[i].refereeName,
                    records[i].referrerName,
                    '\$${records[i].amount.toStringAsFixed(0)}',
                    records[i].readableType,
                    records[i].monthYearLabel,
                    records[i].normalizedStatus,
                  ],
              ],
            ),
          ],
        ),
      );

      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: '${title.replaceAll(' ', '_')}.pdf',
      );
    } catch (e) {
      if (mounted) {
        showAdminSnack(
          context,
          'Could not export PDF: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  List<_AdminPayoutRecord> get _filteredPayouts {
    switch (_payoutFilter) {
      case _AdminPayoutFilter.all:
        return _payouts;
      case _AdminPayoutFilter.pending:
        return _payouts
            .where((p) => p.normalizedStatus == 'Pending')
            .toList();
      case _AdminPayoutFilter.paid:
        return _payouts.where((p) => p.normalizedStatus == 'Paid').toList();
      case _AdminPayoutFilter.rejected:
        return _payouts
            .where((p) => p.normalizedStatus == 'Rejected')
            .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAdminTopBar(
        showBackButton: true,
        titleLabel: 'Referrals',
        trailingActions: [],
      ),
      body: Column(
        children: [
          const TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.workspace_premium_outlined,
            eyebrowText: 'TruAgain Affiliate Program',
            title: 'Referral & Payout Management',
            subtitle:
                'Track affiliate performance, referred members, and payout requests.',
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AdminDesign.blue),
                  )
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
                                style: const TextStyle(
                                  color: TruAgainUI.danger,
                                ),
                              ),
                              SizedBox(height: 12.h),
                              ElevatedButton(
                                onPressed: _loadDashboardData,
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
                        onRefresh: _loadDashboardData,
                        color: AdminDesign.blue,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 32.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildOverviewCard(),
                              SizedBox(height: 14.h),
                              _buildReferredUsersCard(),
                              SizedBox(height: 14.h),
                              _buildEligibilityRulesCard(),
                              SizedBox(height: 14.h),
                              _buildPayoutManagementCard(),
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard() {
    final series = _buildChartSeries();
    final totalAmount =
        series.fold<double>(0.0, (total, point) => total + point.value);
    final maxY = series.fold<double>(0.0, (m, p) => p.value > m ? p.value : m);
    final safeMaxY = maxY <= 0 ? 40.0 : (maxY * 1.25);

    String rangeTitle;
    switch (_chartRange) {
      case _PayoutChartRange.thisWeek:
        rangeTitle = 'This week';
        break;
      case _PayoutChartRange.thisMonth:
        rangeTitle = 'This month';
        break;
      case _PayoutChartRange.thisYear:
        rangeTitle = 'This year';
        break;
    }

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Payout Overview',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                    color: AdminDesign.navy,
                  ),
                ),
              ),
              _RangeSelector(
                selected: _chartRange,
                onChanged: (next) => setState(() => _chartRange = next),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Text(
            rangeTitle,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: AdminDesign.mutedText,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            '\$${totalAmount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.w800,
              color: AdminDesign.navy,
              letterSpacing: -0.4,
            ),
          ),
          SizedBox(height: 16.h),
          SizedBox(
            height: 175.h,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (series.length - 1).toDouble(),
                minY: 0,
                maxY: safeMaxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: safeMaxY / 4,
                  getDrawingHorizontalLine: (_) => const FlLine(
                    color: AdminDesign.cardBorder,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38.w,
                      interval: safeMaxY / 4,
                      getTitlesWidget: (val, _) => Text(
                        '\$${val.toInt()}',
                        style: TextStyle(
                          fontSize: 10.sp,
                          color: AdminDesign.mutedText,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: _chartRange == _PayoutChartRange.thisYear ? 2 : 1,
                      getTitlesWidget: (val, _) {
                        final idx = val.round();
                        if (idx < 0 || idx >= series.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: EdgeInsets.only(top: 6.h),
                          child: Text(
                            series[idx].label,
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: AdminDesign.mutedText,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AdminDesign.navy,
                    getTooltipItems: (spots) => spots.map((spot) {
                      final idx = spot.x.round();
                      final lbl =
                          (idx >= 0 && idx < series.length) ? series[idx].label : '';
                      return LineTooltipItem(
                        '$lbl\n\$${spot.y.toStringAsFixed(2)}',
                        TextStyle(
                          color: Colors.white,
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (final point in series)
                        FlSpot(point.index.toDouble(), point.value),
                    ],
                    isCurved: true,
                    color: AdminDesign.blue,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AdminDesign.blue.withValues(alpha: 0.22),
                          AdminDesign.blue.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferredUsersCard() {
    final now = DateTime.now();
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'Aug',
      'September',
      'October',
      'November',
      'December',
    ];
    final monthTitle = '${months[now.month - 1]} ${now.year}';
    final visibleUsers = _showAllReferredUsers
        ? _referredUsers
        : _referredUsers.take(6).toList();

    return Container(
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
                      'Referral Users',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: AdminDesign.navy,
                      ),
                    ),
                    Text(
                      monthTitle,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AdminDesign.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              _SortPill(
                latest: _sortReferredLatest,
                onChanged: (latest) {
                  setState(() {
                    _sortReferredLatest = latest;
                    _sortReferredList(_referredUsers, latest);
                  });
                },
              ),
            ],
          ),
          SizedBox(height: 12.h),
          if (_referredUsers.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 28.h, horizontal: 16.w),
              decoration: BoxDecoration(
                color: AdminDesign.pageBg,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AdminDesign.cardBorder),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.people_outline_rounded,
                    size: 28.sp,
                    color: AdminDesign.mutedText,
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'No referred subscribers found.',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w600,
                      color: AdminDesign.slateText,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleUsers.length,
              separatorBuilder: (_, __) => SizedBox(height: 8.h),
              itemBuilder: (context, index) {
                final item = visibleUsers[index];
                final u = item.user;
                final initials = u.name.trim().isNotEmpty
                    ? u.name.trim().split(' ').map((e) => e[0]).take(2).join().toUpperCase()
                    : 'U';
                return Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: AdminDesign.pageBg,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: AdminDesign.cardBorder),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 19.r,
                        backgroundColor: AdminDesign.navy,
                        backgroundImage:
                            (u.userAvatar != null && u.userAvatar!.isNotEmpty)
                                ? NetworkImage(u.userAvatar!)
                                : null,
                        child: (u.userAvatar == null || u.userAvatar!.isEmpty)
                            ? Text(
                                initials,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.name.isNotEmpty ? u.name : 'Unnamed User',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.w700,
                                color: AdminDesign.navy,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              u.email,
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _PayoutStatusBadge(status: item.payoutStatus),
                          SizedBox(height: 6.h),
                          GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReferralUserDetailScreen(user: u),
                              ),
                            ),
                            child: Text(
                              'View Details',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w700,
                                color: AdminDesign.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            if (_referredUsers.length > 6) ...[
              SizedBox(height: 10.h),
              Center(
                child: TextButton(
                  onPressed: () => setState(
                    () => _showAllReferredUsers = !_showAllReferredUsers,
                  ),
                  child: Text(
                    _showAllReferredUsers
                        ? 'Show Fewer'
                        : 'View All (${_referredUsers.length})',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AdminDesign.blue,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildEligibilityRulesCard() {
    const rules = [
      'Only active subscribers can become affiliates.',
      'Payouts happen after 90 days (3 billing cycles) to reduce chargeback risk.',
      'Earn \$20/month per active referral who qualifies (after 3 payments).',
    ];

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                decoration: const BoxDecoration(
                  color: AdminDesign.gold,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lightbulb_outline_rounded,
                  color: Colors.white,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 11.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Eligibility Rules',
                      style: TextStyle(
                        fontSize: 15.5.sp,
                        fontWeight: FontWeight.w700,
                        color: AdminDesign.navy,
                      ),
                    ),
                    Text(
                      'Affiliate qualification criteria',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AdminDesign.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          for (final rule in rules) ...[
            Padding(
              padding: EdgeInsets.only(bottom: 7.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 5.h),
                    child: Container(
                      width: 6.w,
                      height: 6.w,
                      decoration: const BoxDecoration(
                        color: AdminDesign.gold,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  SizedBox(width: 9.w),
                  Expanded(
                    child: Text(
                      rule,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AdminDesign.slateText,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPayoutManagementCard() {
    final visiblePayouts = _filteredPayouts;
    final pendingCount =
        _payouts.where((p) => p.normalizedStatus == 'Pending').length;
    final paidCount =
        _payouts.where((p) => p.normalizedStatus == 'Paid').length;
    final rejectedCount =
        _payouts.where((p) => p.normalizedStatus == 'Rejected').length;

    return Container(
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
                      'Payout Management',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: AdminDesign.navy,
                      ),
                    ),
                    Text(
                      'Review, approve, or export affiliate payouts',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AdminDesign.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _isExportingPdf || _payouts.isEmpty
                    ? null
                    : () => _exportPayoutsPdf(
                          _payouts,
                          title: 'Payouts Report',
                        ),
                icon: Icon(Icons.picture_as_pdf_outlined, size: 15.sp),
                label: Text(
                  _isExportingPdf ? 'Exporting...' : 'Export PDF',
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AdminDesign.blue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 7.h,
                  ),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9.r),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterCountChip(
                  label: 'All',
                  count: _payouts.length,
                  selected: _payoutFilter == _AdminPayoutFilter.all,
                  onTap: () =>
                      setState(() => _payoutFilter = _AdminPayoutFilter.all),
                ),
                SizedBox(width: 7.w),
                _FilterCountChip(
                  label: 'Pending',
                  count: pendingCount,
                  selected: _payoutFilter == _AdminPayoutFilter.pending,
                  onTap: () => setState(
                    () => _payoutFilter = _AdminPayoutFilter.pending,
                  ),
                ),
                SizedBox(width: 7.w),
                _FilterCountChip(
                  label: 'Paid',
                  count: paidCount,
                  selected: _payoutFilter == _AdminPayoutFilter.paid,
                  onTap: () =>
                      setState(() => _payoutFilter = _AdminPayoutFilter.paid),
                ),
                SizedBox(width: 7.w),
                _FilterCountChip(
                  label: 'Rejected',
                  count: rejectedCount,
                  selected: _payoutFilter == _AdminPayoutFilter.rejected,
                  onTap: () => setState(
                    () => _payoutFilter = _AdminPayoutFilter.rejected,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          if (visiblePayouts.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 28.h, horizontal: 16.w),
              decoration: BoxDecoration(
                color: AdminDesign.pageBg,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AdminDesign.cardBorder),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 28.sp,
                    color: AdminDesign.mutedText,
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'No Payouts Yet',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                      color: AdminDesign.navy,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    'Referral payouts will appear here.',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AdminDesign.mutedText,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visiblePayouts.length,
              separatorBuilder: (_, __) => SizedBox(height: 10.h),
              itemBuilder: (context, index) {
                final payout = visiblePayouts[index];
                final canAct = payout.canUpdateStatus && !_isUpdatingPayout;
                return Container(
                  padding: EdgeInsets.all(13.w),
                  decoration: BoxDecoration(
                    color: AdminDesign.pageBg,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: AdminDesign.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '#${index + 1}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w700,
                              color: AdminDesign.mutedText,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              '\$${payout.amount.toStringAsFixed(0)} · ${payout.readableType}',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w800,
                                color: AdminDesign.navy,
                              ),
                            ),
                          ),
                          _PayoutStatusBadge(status: payout.normalizedStatus),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      _InfoLine(label: 'Referrer', value: payout.referrerName),
                      SizedBox(height: 3.h),
                      _InfoLine(label: 'Referee', value: payout.refereeName),
                      SizedBox(height: 3.h),
                      _InfoLine(label: 'Period', value: payout.monthYearLabel),
                      if (payout.rejectionReason.trim().isNotEmpty) ...[
                        SizedBox(height: 6.h),
                        Text(
                          'Reason: ${payout.rejectionReason}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: TruAgainUI.danger,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      SizedBox(height: 10.h),
                      Row(
                        children: [
                          if (canAct) ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _promptAndReject(payout),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: TruAgainUI.danger,
                                  side: const BorderSide(
                                    color: Color(0xFFFECACA),
                                  ),
                                  padding: EdgeInsets.symmetric(vertical: 8.h),
                                  minimumSize: Size.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9.r),
                                  ),
                                ),
                                child: Text(
                                  'Reject',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _confirmAndPay(payout),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TruAgainUI.successText,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: EdgeInsets.symmetric(vertical: 8.h),
                                  minimumSize: Size.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9.r),
                                  ),
                                ),
                                child: Text(
                                  'Mark Paid',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                          ] else
                            const Spacer(),
                          IconButton(
                            tooltip: 'Export single payout PDF',
                            onPressed: _isExportingPdf
                                ? null
                                : () => _exportPayoutsPdf(
                                      [payout],
                                      title:
                                          'Payout Report ${payout.refereeName} ${payout.year} ${payout.month}',
                                    ),
                            icon: Icon(
                              Icons.download_rounded,
                              size: 20.sp,
                              color: AdminDesign.blue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ChartPoint {
  final int index;
  final String label;
  final double value;

  const _ChartPoint({
    required this.index,
    required this.label,
    required this.value,
  });
}

class _RangeSelector extends StatelessWidget {
  final _PayoutChartRange selected;
  final ValueChanged<_PayoutChartRange> onChanged;

  const _RangeSelector({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: AdminDesign.mutedSurface,
        borderRadius: BorderRadius.circular(9.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _item('Week', _PayoutChartRange.thisWeek),
          _item('Month', _PayoutChartRange.thisMonth),
          _item('Year', _PayoutChartRange.thisYear),
        ],
      ),
    );
  }

  Widget _item(String label, _PayoutChartRange value) {
    final isSelected = selected == value;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 5.h),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.sp,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AdminDesign.navy : AdminDesign.mutedText,
          ),
        ),
      ),
    );
  }
}

class _SortPill extends StatelessWidget {
  final bool latest;
  final ValueChanged<bool> onChanged;

  const _SortPill({
    required this.latest,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: AdminDesign.mutedSurface,
        borderRadius: BorderRadius.circular(9.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pill('Latest', true),
          _pill('Oldest', false),
        ],
      ),
    );
  }

  Widget _pill(String label, bool isLatest) {
    final active = latest == isLatest;
    return GestureDetector(
      onTap: () => onChanged(isLatest),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 5.h),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.sp,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AdminDesign.navy : AdminDesign.mutedText,
          ),
        ),
      ),
    );
  }
}

class _FilterCountChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _FilterCountChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: selected ? AdminDesign.navy : Colors.white,
          borderRadius: BorderRadius.circular(999.r),
          border: Border.all(
            color: selected ? AdminDesign.navy : AdminDesign.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AdminDesign.slateText,
              ),
            ),
            SizedBox(width: 5.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.h),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.18)
                    : AdminDesign.mutedSurface,
                borderRadius: BorderRadius.circular(999.r),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AdminDesign.navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayoutStatusBadge extends StatelessWidget {
  final String status;

  const _PayoutStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'Paid':
        return TruAgainBadgeChip.success('Paid');
      case 'Pending':
        return TruAgainBadgeChip.gold('Pending');
      case 'Rejected':
        return TruAgainBadgeChip.danger('Rejected');
      default:
        return TruAgainBadgeChip.neutral(status);
    }
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;

  const _InfoLine({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 68.w,
          child: Text(
            '$label:',
            style: TextStyle(
              fontSize: 12.sp,
              color: AdminDesign.mutedText,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w600,
              color: AdminDesign.navy,
            ),
          ),
        ),
      ],
    );
  }
}
