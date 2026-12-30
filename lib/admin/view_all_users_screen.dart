import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/admin_user_profile_screen.dart';
import 'package:truagain/admin/services/member_provisioning_service.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/auth/model/User_model.dart';
import 'package:truagain/auth/model/subscription_type.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/common/validators.dart';

class ViewAllUsersScreen extends StatefulWidget {
  const ViewAllUsersScreen({super.key});

  @override
  State<ViewAllUsersScreen> createState() => _ViewAllUsersScreenState();
}

class _ViewAllUsersScreenState extends State<ViewAllUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _allUsers = [];
  List<UserModel> _filteredUsers = [];
  bool _isLoading = true;
  String _selectedFilter = 'All';
  String _selectedSort = 'Name';

  final List<String> _filterOptions = [
    'All',
    'Subscribed',
    'Not Subscribed',
    'Monthly Subscription',
    'Annual Subscription',
  ];

  final List<String> _sortOptions = [
    'Name',
    'Email',
    'Recent Activity',
    'Subscription Status',
  ];

  @override
  void initState() {
    super.initState();
    _fetchAllUsers();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchAllUsers() async {
    try {
      setState(() => _isLoading = true);

      final querySnapshot =
          await FirebaseFirestore.instance.collection('users').get();

      // Leave the admin out of the list, so they can't delete their own account.
      final adminId = FirebaseAuth.instance.currentUser?.uid;
      final users =
          querySnapshot.docs.where((doc) => doc.id != adminId).map((doc) {
        final data = doc.data();
        if ((data['id']?.toString().isEmpty ?? true)) {
          data['id'] = doc.id;
        }
        return UserModel.fromMap(data);
      }).toList();

      if (!mounted) return;
      setState(() {
        _allUsers = users;
        _filteredUsers = users;
        _isLoading = false;
      });

      _applyFiltersAndSort();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminSnack(context, 'Failed to load users: $e', isError: true);
    }
  }

  void _onSearchChanged() {
    _applyFiltersAndSort();
  }

  void _applyFiltersAndSort() {
    List<UserModel> filtered = List.from(_allUsers);

    if (_searchController.text.isNotEmpty) {
      final String searchTerm = _searchController.text.toLowerCase();
      filtered = filtered
          .where((user) =>
              user.displayName.toLowerCase().contains(searchTerm) ||
              user.email.toLowerCase().contains(searchTerm) ||
              user.phoneNumber.contains(searchTerm))
          .toList();
    }

    switch (_selectedFilter) {
      case 'Subscribed':
        filtered = filtered
            .where((user) =>
                user.subscriptionType.isNotEmpty && user.subscriptionType != '')
            .toList();
        break;
      case 'Not Subscribed':
        filtered = filtered
            .where((user) =>
                user.subscriptionType.isEmpty || user.subscriptionType == '')
            .toList();
        break;
      case 'Monthly Subscription':
        filtered = filtered
            .where((user) => user.subscriptionType == 'months')
            .toList();
        break;
      case 'Annual Subscription':
        filtered =
            filtered.where((user) => user.subscriptionType == 'years').toList();
        break;
    }

    switch (_selectedSort) {
      case 'Name':
        filtered.sort((a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
        break;
      case 'Email':
        filtered.sort(
            (a, b) => a.email.toLowerCase().compareTo(b.email.toLowerCase()));
        break;
      case 'Recent Activity':
        filtered.sort((a, b) {
          if (a.lastActiveAt == null && b.lastActiveAt == null) return 0;
          if (a.lastActiveAt == null) return 1;
          if (b.lastActiveAt == null) return -1;
          return b.lastActiveAt!.compareTo(a.lastActiveAt!);
        });
        break;
      case 'Subscription Status':
        filtered.sort((a, b) {
          int getPriority(String type) {
            switch (type) {
              case 'years':
                return 3;
              case 'months':
                return 2;
              default:
                return 1;
            }
          }

          return getPriority(b.subscriptionType)
              .compareTo(getPriority(a.subscriptionType));
        });
        break;
    }

    setState(() => _filteredUsers = filtered);
  }

  TruAgainStatusBadge _subscriptionBadge(UserModel user) {
    switch (user.subscriptionType) {
      case 'years':
        return TruAgainStatusBadge.annual();
      case 'months':
        return TruAgainStatusBadge.monthly();
      default:
        return TruAgainStatusBadge.neutral();
    }
  }

  void _confirmDeleteUser(UserModel user) {
    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TruAgainModalHeader(
              eyebrowIcon: Icons.warning_amber_rounded,
              eyebrowText: 'TruAgain Directory',
              title: 'Delete Account',
              subtitle: user.displayName,
              onClose: () => Navigator.pop(dialogCtx),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Are you sure you want to permanently delete ${user.displayName}? This action cannot be undone.',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AdminDesign.slateText,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: 18.h),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogCtx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AdminDesign.navy,
                            side:
                                const BorderSide(color: AdminDesign.cardBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogCtx);
                            _deleteUser(user);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TruAgainUI.danger,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                          ),
                          child: const Text('Delete'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteUser(UserModel user) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.id)
          .delete();
      if (!mounted) return;
      showAdminSnack(
        context,
        'User ${user.displayName} has been deleted',
        isSuccess: true,
      );
      _fetchAllUsers();
    } catch (e) {
      if (!mounted) return;
      showAdminSnack(context, 'Failed to delete user: $e', isError: true);
    }
  }

  /// Returns the first problem in the form, or null when it is ready to send.
  String? _findDraftProblem(List<_NewMemberDraft> drafts) {
    for (final draft in drafts) {
      if (!isValidEmail(draft.email)) {
        return 'Please enter a valid email address for every member.';
      }
      if (draft.phone == null) {
        return 'Please enter every phone number with its country code, such as +1 555 000 0000.';
      }
    }
    return null;
  }

  /// Creates every member. Returns a message for each one that failed.
  Future<Map<_NewMemberDraft, String>> _createMembers(
    List<_NewMemberDraft> drafts,
  ) async {
    final failures = <_NewMemberDraft, String>{};
    for (final draft in drafts) {
      try {
        await MemberProvisioningService.createMember(
          email: draft.email,
          phone: draft.phone!,
          plan: draft.plan,
        );
      } catch (e) {
        final reason = e.toString().replaceFirst('Exception: ', '');
        failures[draft] = '${draft.email}: $reason';
      }
    }
    return failures;
  }

  void _showAddUsersModal() {
    final List<_NewMemberDraft> drafts = [_NewMemberDraft()];
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
          ),
          child: SizedBox(
            height: 0.78.sh,
            child: Column(
              children: [
                TruAgainModalHeader(
                  eyebrowIcon: Icons.person_add_alt_1_outlined,
                  eyebrowText: 'Member Provisioning',
                  title: 'Add Users',
                  subtitle:
                      'Create new member accounts and assign their initial subscription plan.',
                  onClose: () => Navigator.pop(sheetCtx),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.all(16.w),
                    children: [
                      ...List.generate(drafts.length, (index) {
                        final draft = drafts[index];
                        return Container(
                          margin: EdgeInsets.only(bottom: 12.h),
                          padding: EdgeInsets.all(14.w),
                          decoration: AdminDesign.cardDecoration(radius: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  AdminFieldLabel('Member ${index + 1}'),
                                  if (drafts.length > 1)
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        setModalState(() {
                                          drafts[index].dispose();
                                          drafts.removeAt(index);
                                        });
                                      },
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18.sp,
                                        color: AdminDesign.mutedText,
                                      ),
                                    )
                                  else
                                    Icon(
                                      Icons.phone_outlined,
                                      size: 16.sp,
                                      color: AdminDesign.mutedText,
                                    ),
                                ],
                              ),
                              const TruAgainFieldLabel('Email Address'),
                              TextField(
                                controller: draft.emailController,
                                keyboardType: TextInputType.emailAddress,
                                decoration: TruAgainUI.inputDecoration(
                                  hintText: 'member@example.com',
                                ),
                              ),
                              SizedBox(height: 12.h),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const TruAgainFieldLabel('Phone'),
                                        TextField(
                                          controller: draft.phoneController,
                                          keyboardType: TextInputType.phone,
                                          decoration:
                                              TruAgainUI.inputDecoration(
                                            hintText: '+1 555 000 0000',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 10.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const TruAgainFieldLabel(
                                          'Subscription Plan',
                                        ),
                                        DropdownButtonFormField<SubscriptionType>(
                                          value: draft.plan,
                                          isExpanded: true,
                                          decoration:
                                              TruAgainUI.inputDecoration(
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                              horizontal: 10.w,
                                              vertical: 12.h,
                                            ),
                                          ),
                                          items: const [
                                            DropdownMenuItem(
                                              value: SubscriptionType.months,
                                              child: Text('Monthly'),
                                            ),
                                            DropdownMenuItem(
                                              value: SubscriptionType.years,
                                              child: Text('Annual'),
                                            ),
                                          ],
                                          onChanged: (v) {
                                            if (v != null) {
                                              setModalState(
                                                () => draft.plan = v,
                                              );
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      OutlinedButton.icon(
                        onPressed: () {
                          setModalState(() => drafts.add(_NewMemberDraft()));
                        },
                        icon: Icon(
                          Icons.add_rounded,
                          size: 18.sp,
                          color: AdminDesign.blue,
                        ),
                        label: const Text('Add Another User'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AdminDesign.blue,
                          side: const BorderSide(color: AdminDesign.cardBorder),
                          minimumSize: Size(double.infinity, 44.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 14.h),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border:
                        Border(top: BorderSide(color: AdminDesign.cardBorder)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 44.h,
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.pop(sheetCtx),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AdminDesign.navy,
                                side: const BorderSide(
                                  color: AdminDesign.cardBorder,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 44.h,
                            child: ElevatedButton(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      final problem = _findDraftProblem(drafts);
                                      if (problem != null) {
                                        showAdminSnack(
                                          context,
                                          problem,
                                          isError: true,
                                        );
                                        return;
                                      }
                                      setModalState(() => isSaving = true);
                                      final failures =
                                          await _createMembers(drafts);
                                      if (!mounted) return;
                                      _fetchAllUsers();
                                      if (failures.isEmpty) {
                                        if (sheetCtx.mounted) {
                                          Navigator.pop(sheetCtx);
                                        }
                                        showAdminSnack(
                                          context,
                                          'All members were added.',
                                          isSuccess: true,
                                        );
                                        return;
                                      }
                                      // Only the members that failed stay in the form
                                      final created = drafts
                                          .where((d) => !failures.containsKey(d))
                                          .toList();
                                      if (modalCtx.mounted) {
                                        setModalState(() {
                                          isSaving = false;
                                          drafts.removeWhere(created.contains);
                                        });
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                          for (final d in created) {
                                            d.dispose();
                                          }
                                        });
                                      }
                                      showAdminSnack(
                                        context,
                                        failures.values.join('\n'),
                                        isError: true,
                                      );
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AdminDesign.blue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                              ),
                              child: isSaving
                                  ? CustomLoadingIndicator(
                                      size: 20.w,
                                      color: Colors.white,
                                    )
                                  : const Text('Add Users'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      for (final d in drafts) {
        d.dispose();
      }
    });
  }

  void _showBulkDeleteModal() {
    final Set<String> selectedIds = {};
    bool isDeleting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => SizedBox(
          height: 0.78.sh,
          child: Column(
            children: [
              TruAgainModalHeader(
                eyebrowIcon: Icons.delete_sweep_outlined,
                eyebrowText: 'Bulk Removal',
                title: 'Select Users to Delete',
                subtitle:
                    '${selectedIds.length} account(s) selected for removal.',
                onClose: () => Navigator.pop(sheetCtx),
              ),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.all(16.w),
                  itemCount: _allUsers.length,
                  separatorBuilder: (_, __) => SizedBox(height: 8.h),
                  itemBuilder: (_, index) {
                    final user = _allUsers[index];
                    final isChecked = selectedIds.contains(user.id);
                    return InkWell(
                      onTap: () {
                        setModalState(() {
                          if (isChecked) {
                            selectedIds.remove(user.id);
                          } else if (user.id.isNotEmpty) {
                            selectedIds.add(user.id);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(12.r),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 10.h,
                        ),
                        decoration: BoxDecoration(
                          color: isChecked
                              ? TruAgainUI.dangerBg
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: isChecked
                                ? const Color(0xFFFECACA)
                                : AdminDesign.cardBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            TruAgainCheckbox(
                              value: isChecked,
                              onChanged: (_) {
                                setModalState(() {
                                  if (isChecked) {
                                    selectedIds.remove(user.id);
                                  } else if (user.id.isNotEmpty) {
                                    selectedIds.add(user.id);
                                  }
                                });
                              },
                            ),
                            SizedBox(width: 12.w),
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
                                      fontWeight: FontWeight.w700,
                                      color: AdminDesign.navy,
                                    ),
                                  ),
                                  Text(
                                    user.email,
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
                    );
                  },
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 14.h),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AdminDesign.cardBorder)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44.h,
                          child: OutlinedButton(
                            onPressed: isDeleting
                                ? null
                                : () => Navigator.pop(sheetCtx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AdminDesign.navy,
                              side: const BorderSide(
                                color: AdminDesign.cardBorder,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 44.h,
                          child: ElevatedButton(
                            onPressed: selectedIds.isEmpty || isDeleting
                                ? null
                                : () async {
                                    setModalState(() => isDeleting = true);
                                    try {
                                      final batch = FirebaseFirestore.instance
                                          .batch();
                                      for (final id in selectedIds) {
                                        batch.delete(FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(id));
                                      }
                                      await batch.commit();
                                      if (sheetCtx.mounted) {
                                        Navigator.pop(sheetCtx);
                                      }
                                      if (mounted) {
                                        showAdminSnack(
                                          context,
                                          '${selectedIds.length} user(s) deleted.',
                                          isSuccess: true,
                                        );
                                        _fetchAllUsers();
                                      }
                                    } catch (e) {
                                      setModalState(() => isDeleting = false);
                                      if (mounted) {
                                        showAdminSnack(
                                          context,
                                          'Bulk delete failed: $e',
                                          isError: true,
                                        );
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TruAgainUI.danger,
                              disabledBackgroundColor:
                                  TruAgainUI.danger.withValues(alpha: 0.45),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                            child: isDeleting
                                ? CustomLoadingIndicator(
                                    size: 20.w,
                                    color: Colors.white,
                                  )
                                : const Text('Confirm Delete'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: TruAgainAdminTopBar(
        showBackButton: true,
        trailingActions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: AdminDesign.navy),
            onPressed: _fetchAllUsers,
          ),
        ],
      ),
      body: Column(
        children: [
          TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.groups_outlined,
            eyebrowText: 'TruAgain Directory',
            title: 'All Users (${_filteredUsers.length})',
            subtitle:
                'Search, filter, inspect member profiles, or manage user accounts.',
            bottomContent: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40.h,
                    child: ElevatedButton.icon(
                      onPressed: _showAddUsersModal,
                      icon: Icon(Icons.person_add_alt_1_outlined, size: 16.sp),
                      label: Text(
                        'Add New Users',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AdminDesign.blue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(horizontal: 10.w),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9.r),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: SizedBox(
                    height: 40.h,
                    child: ElevatedButton.icon(
                      onPressed: _allUsers.isEmpty ? null : _showBulkDeleteModal,
                      icon: Icon(Icons.delete_outline_rounded, size: 16.sp),
                      label: Text(
                        'Bulk Delete',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TruAgainUI.danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(horizontal: 10.w),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9.r),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(child: CustomLoadingIndicator(size: 25.w))
                : Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 10.h),
                        child: Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: AdminDesign.cardDecoration(radius: 14),
                          child: Column(
                            children: [
                              TextField(
                                controller: _searchController,
                                decoration: TruAgainUI.inputDecoration(
                                  hintText:
                                      'Search by name, email, or phone number',
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 10.h,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    size: 19.sp,
                                    color: AdminDesign.mutedText,
                                  ),
                                ),
                              ),
                              SizedBox(height: 10.h),
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: _selectedFilter,
                                      isExpanded: true,
                                      decoration: TruAgainUI.inputDecoration(
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10.w,
                                          vertical: 10.h,
                                        ),
                                      ),
                                      items: _filterOptions
                                          .map((filter) => DropdownMenuItem(
                                                value: filter,
                                                child: Text(
                                                  filter,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      TextStyle(fontSize: 12.5.sp),
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: (value) {
                                        if (value != null) {
                                          setState(() => _selectedFilter = value);
                                          _applyFiltersAndSort();
                                        }
                                      },
                                    ),
                                  ),
                                  SizedBox(width: 10.w),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: _selectedSort,
                                      isExpanded: true,
                                      decoration: TruAgainUI.inputDecoration(
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10.w,
                                          vertical: 10.h,
                                        ),
                                      ),
                                      items: _sortOptions
                                          .map((sort) => DropdownMenuItem(
                                                value: sort,
                                                child: Text(
                                                  sort,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      TextStyle(fontSize: 12.5.sp),
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: (value) {
                                        if (value != null) {
                                          setState(() => _selectedSort = value);
                                          _applyFiltersAndSort();
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: _filteredUsers.isEmpty
                            ? Padding(
                                padding: EdgeInsets.all(16.w),
                                child: const Center(
                                  child: TruAgainAdminEmptyState(
                                    icon: Icons.people_outline_rounded,
                                    title: 'No users found',
                                    subtitle:
                                        'Try adjusting your search or filter criteria.',
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: EdgeInsets.fromLTRB(
                                  16.w,
                                  2.h,
                                  16.w,
                                  24.h,
                                ),
                                itemCount: _filteredUsers.length,
                                separatorBuilder: (_, __) =>
                                    SizedBox(height: 10.h),
                                itemBuilder: (context, index) {
                                  final user = _filteredUsers[index];
                                  return InkWell(
                                    onTap: () => Get.to(
                                      () => AdminUserProfileScreen(user: user),
                                    ),
                                    borderRadius: BorderRadius.circular(14.r),
                                    child: Container(
                                      padding: EdgeInsets.fromLTRB(
                                        14.w,
                                        12.h,
                                        6.w,
                                        12.h,
                                      ),
                                      decoration:
                                          AdminDesign.cardDecoration(radius: 14),
                                      child: Row(
                                        children: [
                                          TruAgainUserAvatar(
                                            imageUrl: user.userAvatar,
                                            name: user.displayName,
                                            radius: 21,
                                          ),
                                          SizedBox(width: 12.w),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  user.displayName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14.5.sp,
                                                    color: AdminDesign.navy,
                                                  ),
                                                ),
                                                SizedBox(height: 2.h),
                                                Text(
                                                  user.email,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.sp,
                                                    color:
                                                        AdminDesign.slateText,
                                                  ),
                                                ),
                                                SizedBox(height: 4.h),
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.phone_outlined,
                                                      size: 12.sp,
                                                      color:
                                                          AdminDesign.mutedText,
                                                    ),
                                                    SizedBox(width: 4.w),
                                                    Expanded(
                                                      child: Text(
                                                        user.phoneNumber
                                                                .isNotEmpty
                                                            ? user.phoneNumber
                                                            : 'No Phone Provided',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11.5.sp,
                                                          color: AdminDesign
                                                              .mutedText,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          SizedBox(width: 6.w),
                                          _subscriptionBadge(user),
                                          PopupMenuButton<String>(
                                            color: Colors.white,
                                            elevation: 4,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12.r),
                                              side: const BorderSide(
                                                color: AdminDesign.cardBorder,
                                              ),
                                            ),
                                            icon: Icon(
                                              Icons.more_vert_rounded,
                                              size: 20.sp,
                                              color: AdminDesign.mutedText,
                                            ),
                                            onSelected: (value) {
                                              if (value == 'profile') {
                                                Get.to(
                                                  () => AdminUserProfileScreen(
                                                    user: user,
                                                  ),
                                                );
                                              } else if (value == 'delete') {
                                                _confirmDeleteUser(user);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              PopupMenuItem<String>(
                                                value: 'profile',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.person_outline,
                                                      size: 17.sp,
                                                      color: AdminDesign.blue,
                                                    ),
                                                    SizedBox(width: 8.w),
                                                    Text(
                                                      'View Profile',
                                                      style: TextStyle(
                                                        fontSize: 13.sp,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AdminDesign.blue,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'delete',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      size: 17.sp,
                                                      color: TruAgainUI.danger,
                                                    ),
                                                    SizedBox(width: 8.w),
                                                    Text(
                                                      'Delete Account',
                                                      style: TextStyle(
                                                        fontSize: 13.sp,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            TruAgainUI.danger,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _NewMemberDraft {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  SubscriptionType plan = SubscriptionType.months;

  String get email => emailController.text.trim().toLowerCase();
  String? get phone => toInternationalPhone(phoneController.text);

  void dispose() {
    emailController.dispose();
    phoneController.dispose();
  }
}
