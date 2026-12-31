import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:truagain/admin/view_all_users_screen.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/pdf_viewer_screen.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/dean_office/controller/dispute_controller.dart';
import 'package:truagain/dean_office/model/dispute_model.dart';

import 'admin_content_management_screen.dart';

class AdminDisputesScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const AdminDisputesScreen({
    super.key,
    this.onSelectTab,
  });

  @override
  State<AdminDisputesScreen> createState() => _AdminDisputesScreenState();
}

class _AdminDisputesScreenState extends State<AdminDisputesScreen> {
  final DisputeController _disputeController = Get.put(DisputeController());
  int _selectedStatusIndex = 0;

  static const List<DisputeStatus> _statuses = [
    DisputeStatus.pending,
    DisputeStatus.approved,
    DisputeStatus.rejected,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAdminTopBar(),
      endDrawer: TruAgainAdminDrawer(
        activeTabIndex: 1,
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
          const TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.verified_user_outlined,
            eyebrowText: 'TruAgain Dispute Review',
            title: 'Manage Disputes',
            subtitle:
                'Review member dispute submissions, approve mailings, and track statuses.',
          ),
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
            child: TruAgainSegmentedTabs(
              labels: const ['Pending', 'Approved', 'Rejected'],
              selectedIndex: _selectedStatusIndex,
              onSelected: (index) =>
                  setState(() => _selectedStatusIndex = index),
            ),
          ),
          const Divider(height: 1, color: AdminDesign.cardBorder),
          Expanded(
            child: DisputeListTab(
              status: _statuses[_selectedStatusIndex],
              disputeController: _disputeController,
            ),
          ),
        ],
      ),
    );
  }
}

class DisputeListTab extends StatefulWidget {
  final DisputeStatus status;
  final DisputeController? disputeController;

  const DisputeListTab({
    super.key,
    required this.status,
    this.disputeController,
  });

  @override
  State<DisputeListTab> createState() => _DisputeListTabState();
}

class _DisputeListTabState extends State<DisputeListTab> {
  late final DisputeController _controller =
      widget.disputeController ?? Get.find<DisputeController>();
  late final Stream<List<DisputeModel>> _disputesStream =
      _controller.getAllDisputesStream();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DisputeModel>>(
      stream: _disputesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CustomLoadingIndicator(size: 25.w));
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(20.w),
              child: Text(
                'Error loading disputes: ${snapshot.error}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5.sp,
                  color: TruAgainUI.danger,
                ),
              ),
            ),
          );
        }

        final allDisputes = snapshot.data ?? [];
        final filteredDisputes =
            allDisputes.where((d) => d.status == widget.status).toList();

        if (filteredDisputes.isEmpty) {
          final statusName = widget.status.name;
          return Padding(
            padding: EdgeInsets.all(16.w),
            child: Center(
              child: TruAgainAdminEmptyState(
                icon: Icons.description_outlined,
                title: 'No $statusName disputes',
                subtitle:
                    'Submissions marked as $statusName will appear here for review.',
              ),
            ),
          );
        }

        return ListView.separated(
          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
          itemCount: filteredDisputes.length,
          separatorBuilder: (_, __) => SizedBox(height: 12.h),
          itemBuilder: (context, index) {
            return AdminDisputeCard(dispute: filteredDisputes[index]);
          },
        );
      },
    );
  }
}

class AdminDisputeCard extends StatelessWidget {
  final DisputeModel dispute;

  const AdminDisputeCard({
    super.key,
    required this.dispute,
  });

  String _formatDate(DateTime dateTime) {
    return DateFormat('dd MMM yyyy').format(dateTime);
  }

  TruAgainStatusBadge _buildBadge() {
    switch (dispute.status) {
      case DisputeStatus.pending:
        return TruAgainStatusBadge.needsReview();
      case DisputeStatus.approved:
        return TruAgainStatusBadge.approved(label: 'Approved');
      case DisputeStatus.rejected:
        return TruAgainStatusBadge.rejected(label: 'Rejected');
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Get.to(() => DisputeDetailScreen(dispute: dispute)),
      borderRadius: BorderRadius.circular(14.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: AdminDesign.cardDecoration(radius: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TruAgainUserAvatar(
                  imageUrl: dispute.userAvatar,
                  name: dispute.userName,
                  radius: 20,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dispute.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5.sp,
                          fontWeight: FontWeight.w700,
                          color: AdminDesign.navy,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 11.5.sp,
                            color: AdminDesign.mutedText,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            _formatDate(dispute.createdAt.toDate()),
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: AdminDesign.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                _buildBadge(),
              ],
            ),
            SizedBox(height: 12.h),
            Text(
              dispute.displayTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5.sp,
                fontWeight: FontWeight.w700,
                color: AdminDesign.navy,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              dispute.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.sp,
                color: AdminDesign.mutedText,
                height: 1.4,
              ),
            ),
            SizedBox(height: 12.h),
            const Divider(height: 1, color: AdminDesign.mutedSurface),
            SizedBox(height: 8.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${dispute.pdfUrls.length} ${dispute.pdfUrls.length == 1 ? 'document' : 'documents'}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AdminDesign.mutedText,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      size: 15.sp,
                      color: AdminDesign.blue,
                    ),
                    SizedBox(width: 5.w),
                    Text(
                      'View Details',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: AdminDesign.blue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DisputeDetailScreen extends StatefulWidget {
  final DisputeModel dispute;

  const DisputeDetailScreen({
    super.key,
    required this.dispute,
  });

  @override
  State<DisputeDetailScreen> createState() => _DisputeDetailScreenState();
}

class _DisputeDetailScreenState extends State<DisputeDetailScreen> {
  final TextEditingController _commentController = TextEditingController();
  final DisputeController _disputeController = Get.find<DisputeController>();
  bool _isLoading = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _approveDispute() async {
    if (_commentController.text.trim().isEmpty) {
      showAdminSnack(
        context,
        'Please provide a comment for the user',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await _mailLetter();
      if (!mounted) return;
      Navigator.of(context).pop();
      showAdminSnack(
        context,
        'Dispute approved and the letter was sent for mailing',
        isSuccess: true,
      );
    } on DisputeException catch (e) {
      if (mounted) showAdminSnack(context, e.message, isError: true);
    } catch (_) {
      if (mounted) {
        showAdminSnack(
          context,
          'We could not finish this. Check your connection and try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Mails the letter, and asks first when an earlier try may have mailed it.
  Future<void> _mailLetter() async {
    final comment = _commentController.text.trim();
    try {
      await _disputeController.approveDispute(widget.dispute.id, comment);
    } on LetterMayBeMailedException {
      if (!mounted) return;
      final mailAgain = await showTruAgainConfirm(
        context,
        title: 'Mail this letter again?',
        message:
            'This letter may already have been mailed. Check your mailing account first.',
        confirmLabel: 'Mail again',
      );
      if (!mailAgain) {
        throw const DisputeException('The letter was not mailed again.');
      }
      await _disputeController.approveDispute(widget.dispute.id, comment,
          mailAgain: true);
    }
  }

  Future<void> _rejectDispute() async {
    if (_commentController.text.trim().isEmpty) {
      showAdminSnack(
        context,
        'Please provide a reason for rejection',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final success = await _disputeController.rejectDispute(
        widget.dispute.id,
        _commentController.text.trim(),
      );

      if (!mounted) return;
      if (success) {
        Navigator.of(context).pop();
        showAdminSnack(
          context,
          'Dispute rejected',
          isSuccess: true,
        );
      } else {
        showAdminSnack(
          context,
          'Failed to reject dispute',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(
          context,
          'An error occurred: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatDate(DateTime dateTime) {
    return DateFormat('MMM d, yyyy, h:mm a').format(dateTime);
  }

  TruAgainStatusBadge _statusBadge() {
    switch (widget.dispute.status) {
      case DisputeStatus.approved:
        return TruAgainStatusBadge.approved(label: 'Approved');
      case DisputeStatus.rejected:
        return TruAgainStatusBadge.rejected(label: 'Rejected');
      case DisputeStatus.pending:
        return TruAgainStatusBadge.needsReview();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Dispute Review',
        showBottomDivider: true,
      ),
      body: _isLoading
          ? Center(child: CustomLoadingIndicator(size: 25.w))
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    color: AdminDesign.navy,
                    padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 18.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 13.5.sp,
                              color: AdminDesign.gold,
                            ),
                            SizedBox(width: 6.w),
                            Text(
                              'DISPUTE REVIEW',
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w700,
                                color: AdminDesign.gold,
                                letterSpacing: 0.9,
                              ),
                            ),
                            SizedBox(width: 10.w),
                            // The badge colors are see-through, so they need
                            // white behind them on the dark banner.
                            DecoratedBox(
                              decoration: const ShapeDecoration(
                                color: Colors.white,
                                shape: StadiumBorder(),
                              ),
                              child: _statusBadge(),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Text(
                          widget.dispute.displayTitle,
                          style: TextStyle(
                            fontSize: 19.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.25,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 13.sp,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                'Submitted on ${_formatDate(widget.dispute.createdAt.toDate())}',
                                style: TextStyle(
                                  fontSize: 12.5.sp,
                                  color: Colors.white.withValues(alpha: 0.80),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (widget.dispute.reviewedAt != null) ...[
                          SizedBox(height: 4.h),
                          Row(
                            children: [
                              Icon(
                                Icons.fact_check_outlined,
                                size: 13.sp,
                                color: Colors.white.withValues(alpha: 0.75),
                              ),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Text(
                                  'Reviewed on ${_formatDate(widget.dispute.reviewedAt!.toDate())}',
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    color: Colors.white.withValues(alpha: 0.80),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 28.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(14.w),
                          decoration: AdminDesign.cardDecoration(radius: 14),
                          child: Row(
                            children: [
                              TruAgainUserAvatar(
                                imageUrl: widget.dispute.userAvatar,
                                name: widget.dispute.userName,
                                radius: 22,
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.dispute.userName,
                                      style: TextStyle(
                                        fontSize: 15.5.sp,
                                        fontWeight: FontWeight.w700,
                                        color: AdminDesign.navy,
                                      ),
                                    ),
                                    SizedBox(height: 3.h),
                                    Text(
                                      'User ID: ${widget.dispute.userId}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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
                        ),
                        SizedBox(height: 16.h),
                        const AdminFieldLabel('Title'),
                        _readonlyBox(widget.dispute.displayTitle),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Description'),
                        _readonlyBox(widget.dispute.description),
                        if (widget.dispute.pdfUrls.isNotEmpty) ...[
                          SizedBox(height: 16.h),
                          const AdminFieldLabel('Attached Documents'),
                          SizedBox(height: 4.h),
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
                            children: widget.dispute.pdfUrls
                                .asMap()
                                .entries
                                .map((entry) {
                              final index = entry.key;
                              final pdfUrl = entry.value;
                              return ElevatedButton.icon(
                                onPressed: () {
                                  Get.to(() => PDFViewerScreen(
                                        pdfUrl: pdfUrl,
                                        title:
                                            '${widget.dispute.displayTitle} - Document ${index + 1}',
                                      ));
                                },
                                icon: Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 16.sp,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  widget.dispute.pdfUrls.length == 1
                                      ? 'View PDF Document'
                                      : 'View PDF ${index + 1}',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AdminDesign.blue,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  minimumSize: Size.zero,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14.w,
                                    vertical: 10.h,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9.r),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        SizedBox(height: 16.h),
                        if (widget.dispute.status == DisputeStatus.pending) ...[
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(16.w),
                            decoration: AdminDesign.cardDecoration(radius: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const AdminFieldLabel('Review Decision'),
                                SizedBox(height: 4.h),
                                TextField(
                                  controller: _commentController,
                                  maxLines: 3,
                                  decoration: TruAgainUI.inputDecoration(
                                    hintText:
                                        'Provide feedback or reason for approval/rejection',
                                  ),
                                ),
                                SizedBox(height: 14.h),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 44.h,
                                        child: OutlinedButton.icon(
                                          onPressed: _rejectDispute,
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18.sp,
                                          ),
                                          label: Text(
                                            'Reject',
                                            style: TextStyle(
                                              fontSize: 13.5.sp,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: TruAgainUI.danger,
                                            backgroundColor:
                                                TruAgainUI.dangerBg,
                                            side: const BorderSide(
                                              color: Color(0xFFFECACA),
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10.r),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 10.w),
                                    Expanded(
                                      child: SizedBox(
                                        height: 44.h,
                                        child: ElevatedButton.icon(
                                          onPressed: _approveDispute,
                                          icon: Icon(
                                            Icons.check_rounded,
                                            size: 18.sp,
                                          ),
                                          label: Text(
                                            'Approve & Send',
                                            style: TextStyle(
                                              fontSize: 13.5.sp,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AdminDesign.blue,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10.r),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          _buildDecisionAlertCard(),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _readonlyBox(String text) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 13.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AdminDesign.cardBorder),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14.sp,
          color: AdminDesign.navy,
          height: 1.45,
        ),
      ),
    );
  }

  Widget _buildDecisionAlertCard() {
    final bool isApproved = widget.dispute.status == DisputeStatus.approved;
    final Color bgColor =
        isApproved ? TruAgainUI.successBg : TruAgainUI.dangerBg;
    final Color borderColor =
        isApproved ? TruAgainUI.successBorder : const Color(0xFFFECACA);
    final Color titleColor =
        isApproved ? TruAgainUI.successText : const Color(0xFFB91C1C);
    final comment = widget.dispute.adminComment?.trim().isNotEmpty ?? false
        ? widget.dispute.adminComment!
        : 'No comment provided';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isApproved
                    ? Icons.check_circle_outline_rounded
                    : Icons.cancel_outlined,
                size: 18.sp,
                color: titleColor,
              ),
              SizedBox(width: 8.w),
              Text(
                isApproved ? 'Dispute Approved' : 'Dispute Rejected',
                style: TextStyle(
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(
            'Admin Comment: $comment',
            style: TextStyle(
              fontSize: 13.sp,
              color: titleColor,
              height: 1.4,
            ),
          ),
          if (isApproved && widget.dispute.postGridResponse != null) ...[
            SizedBox(height: 8.h),
            Text(
              'Letter has been sent through PostGrid service.',
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w500,
                color: titleColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
