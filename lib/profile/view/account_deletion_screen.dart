import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/controller/auth_controller.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/profile/controller/profile_controller.dart';

class AccountDeletionScreen extends StatefulWidget {
  const AccountDeletionScreen({super.key});

  @override
  State<AccountDeletionScreen> createState() => _AccountDeletionScreenState();
}

class _AccountDeletionScreenState extends State<AccountDeletionScreen> {
  final ProfileController _profileController = Get.find<ProfileController>();
  final AuthController _authController = Get.find<AuthController>();
  final TextEditingController _passwordController = TextEditingController();
  
  bool _confirmDelete = false;
  bool _understandConsequences = false;
  bool _isLoading = false;
  
  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool canDelete = _understandConsequences &&
        _confirmDelete &&
        _passwordController.text.trim().isNotEmpty &&
        !_isLoading;

    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Account Deletion',
        backgroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TruAgainNavyBanner(
                    eyebrowIcon: Icons.delete_forever_outlined,
                    eyebrowText: 'ACCOUNT SECURITY',
                    title: 'Delete Account',
                    subtitle:
                        'Permanently remove your TruAgain profile, posts, and subscription access.',
                  ),
                  SizedBox(height: 16.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: TruAgainUI.dangerBg,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(color: TruAgainUI.dangerBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: TruAgainUI.danger,
                              size: 22.sp,
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              'Permanent Action Warning',
                              style: TextStyle(
                                fontSize: 15.5.sp,
                                fontWeight: FontWeight.w800,
                                color: TruAgainUI.danger,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Text(
                          'Deleting your account is permanent and cannot be undone. When you delete your account:',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: TruAgainUI.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        _buildBulletPoint(
                          'Your profile, photos and chats will be permanently deleted',
                        ),
                        _buildBulletPoint(
                          'Your posts, comments, and other content will be removed',
                        ),
                        _buildBulletPoint(
                          'You will lose access to any purchases or subscriptions',
                        ),
                        _buildBulletPoint(
                          'We keep your signed agreement, signature and dispute letters as records',
                        ),
                        _buildBulletPoint(
                          'You will not be able to recover your account',
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: TruAgainUI.cardDecoration(radius: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const TruAgainFieldLabel('Confirm Current Password *'),
                        TextField(
                          controller: _passwordController,
                          obscureText: true,
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: TruAgainUI.textPrimary,
                          ),
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Enter your current password',
                            prefixIcon: Icon(
                              Icons.lock_outline_rounded,
                              size: 18.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ),
                        SizedBox(height: 14.h),
                        InkWell(
                          onTap: () => setState(() =>
                              _understandConsequences = !_understandConsequences),
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 6.h),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TruAgainCheckbox(
                                  value: _understandConsequences,
                                  onChanged: (v) => setState(() =>
                                      _understandConsequences = v ?? false),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    'I understand that deleting my account will permanently remove my data',
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      color: TruAgainUI.textBody,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        InkWell(
                          onTap: () =>
                              setState(() => _confirmDelete = !_confirmDelete),
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 6.h),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TruAgainCheckbox(
                                  value: _confirmDelete,
                                  onChanged: (v) => setState(
                                      () => _confirmDelete = v ?? false),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    'I confirm I want to permanently delete my account',
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      color: TruAgainUI.textBody,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 16.h),
                        TruAgainPrimaryButton(
                          label: 'Delete My Account',
                          backgroundColor: TruAgainUI.danger,
                          onPressed: canDelete ? _deleteAccount : null,
                        ),
                        SizedBox(height: 10.h),
                        TruAgainSecondaryButton(
                          label: 'Cancel',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(14.w),
                    decoration: TruAgainUI.cardDecoration(radius: 14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.support_agent_outlined,
                          color: TruAgainUI.textSecondary,
                          size: 20.sp,
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            'Have concerns before leaving? Contact Support instead.',
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Get.toNamed('/support'),
                          child: const Text('Support'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              color: TruAgainUI.danger,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: TruAgainUI.textBody,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _deleteAccount() async {
    // Validate password
    if (_passwordController.text.isEmpty) {
      showTruAgainSnack(
        context,
        'Please enter your password to confirm.',
        isError: true,
      );
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    // Authenticate user before allowing account deletion
    bool authenticated = await _profileController.reAuthenticate(_passwordController.text);
    
    if (!authenticated) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        showTruAgainSnack(
          context,
          'Incorrect password. Please try again.',
          isError: true,
        );
      }
      return;
    }
    
    // Show final confirmation dialog
    bool confirmDelete = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Are you absolutely sure?'),
        content: const Text(
          'This action is permanent and cannot be undone. Your data will be permanently deleted.'
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Yes, Delete My Account'),
          ),
        ],
      ),
    ) ?? false;
    
    if (confirmDelete) {
      try {
        // Proceed with account deletion
        await _profileController.deleteAccount();
        
        // Sign out the user
        _authController.logOut();
        
        // Navigate to login screen with message
        Get.offAllNamed('/');
      } catch (e) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          debugPrint('Failed to delete account: $e');
          showTruAgainSnack(
            context,
            'Failed to delete account. Please try again.',
            isError: true,
          );
        }
      }
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }
} 