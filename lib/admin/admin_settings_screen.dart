import 'package:truagain/constants/business_info.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/admin_content_management_screen.dart';
import 'package:truagain/admin/view_all_users_screen.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class _SiteSettingsData {
  final String iosAppUrl;
  final String androidAppUrl;
  final bool showAppDownload;
  final bool showStoreBadgesOnAuth;
  final String siteName;
  final String supportEmail;
  final String supportPhone;
  final String websiteUrl;
  final bool announcementEnabled;
  final String announcementText;

  const _SiteSettingsData({
    required this.iosAppUrl,
    required this.androidAppUrl,
    required this.showAppDownload,
    required this.showStoreBadgesOnAuth,
    required this.siteName,
    required this.supportEmail,
    required this.supportPhone,
    required this.websiteUrl,
    required this.announcementEnabled,
    required this.announcementText,
  });

  static const _SiteSettingsData defaults = _SiteSettingsData(
    iosAppUrl: '',
    androidAppUrl: '',
    showAppDownload: true,
    showStoreBadgesOnAuth: true,
    siteName: 'TruAgain',
    supportEmail: kSupportEmail,
    supportPhone: kSupportPhoneLabel,
    websiteUrl: kWebsiteUrl,
    announcementEnabled: false,
    announcementText: '',
  );

  factory _SiteSettingsData.fromMap(Map<String, dynamic> map) {
    return _SiteSettingsData(
      iosAppUrl: (map['iosAppUrl'] ?? defaults.iosAppUrl).toString(),
      androidAppUrl:
          (map['androidAppUrl'] ?? defaults.androidAppUrl).toString(),
      showAppDownload: map['showAppDownload'] is bool
          ? map['showAppDownload'] as bool
          : defaults.showAppDownload,
      showStoreBadgesOnAuth: map['showStoreBadgesOnAuth'] is bool
          ? map['showStoreBadgesOnAuth'] as bool
          : defaults.showStoreBadgesOnAuth,
      siteName: (map['siteName'] ?? defaults.siteName).toString(),
      supportEmail: (map['supportEmail'] ?? defaults.supportEmail).toString(),
      supportPhone: (map['supportPhone'] ?? defaults.supportPhone).toString(),
      websiteUrl: (map['websiteUrl'] ?? defaults.websiteUrl).toString(),
      announcementEnabled: map['announcementEnabled'] is bool
          ? map['announcementEnabled'] as bool
          : defaults.announcementEnabled,
      announcementText:
          (map['announcementText'] ?? defaults.announcementText).toString(),
    );
  }

  _SiteSettingsData normalized() {
    final trimmedName = siteName.trim();
    return _SiteSettingsData(
      iosAppUrl: iosAppUrl.trim(),
      androidAppUrl: androidAppUrl.trim(),
      showAppDownload: showAppDownload,
      showStoreBadgesOnAuth: showStoreBadgesOnAuth,
      siteName: trimmedName.isEmpty ? 'TruAgain' : trimmedName,
      supportEmail: supportEmail.trim(),
      supportPhone: supportPhone.trim(),
      websiteUrl: websiteUrl.trim(),
      announcementEnabled: announcementEnabled,
      announcementText: announcementText.trim(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'iosAppUrl': iosAppUrl,
      'androidAppUrl': androidAppUrl,
      'showAppDownload': showAppDownload,
      'showStoreBadgesOnAuth': showStoreBadgesOnAuth,
      'siteName': siteName,
      'supportEmail': supportEmail,
      'supportPhone': supportPhone,
      'websiteUrl': websiteUrl,
      'announcementEnabled': announcementEnabled,
      'announcementText': announcementText,
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _SiteSettingsData &&
        other.iosAppUrl == iosAppUrl &&
        other.androidAppUrl == androidAppUrl &&
        other.showAppDownload == showAppDownload &&
        other.showStoreBadgesOnAuth == showStoreBadgesOnAuth &&
        other.siteName == siteName &&
        other.supportEmail == supportEmail &&
        other.supportPhone == supportPhone &&
        other.websiteUrl == websiteUrl &&
        other.announcementEnabled == announcementEnabled &&
        other.announcementText == announcementText;
  }

  @override
  int get hashCode => Object.hash(
        iosAppUrl,
        androidAppUrl,
        showAppDownload,
        showStoreBadgesOnAuth,
        siteName,
        supportEmail,
        supportPhone,
        websiteUrl,
        announcementEnabled,
        announcementText,
      );
}

class AdminSettingsScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const AdminSettingsScreen({
    super.key,
    this.onSelectTab,
  });

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final DocumentReference<Map<String, dynamic>> _settingsDoc =
      FirebaseFirestore.instance.collection('website_settings').doc('general');

  final TextEditingController _iosUrlController = TextEditingController();
  final TextEditingController _androidUrlController = TextEditingController();
  final TextEditingController _siteNameController = TextEditingController();
  final TextEditingController _websiteUrlController = TextEditingController();
  final TextEditingController _supportEmailController = TextEditingController();
  final TextEditingController _supportPhoneController = TextEditingController();
  final TextEditingController _announcementController = TextEditingController();

  bool _showAppDownload = _SiteSettingsData.defaults.showAppDownload;
  bool _showStoreBadgesOnAuth =
      _SiteSettingsData.defaults.showStoreBadgesOnAuth;
  bool _announcementEnabled = _SiteSettingsData.defaults.announcementEnabled;

  _SiteSettingsData _savedSettings = _SiteSettingsData.defaults;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _iosUrlController.dispose();
    _androidUrlController.dispose();
    _siteNameController.dispose();
    _websiteUrlController.dispose();
    _supportEmailController.dispose();
    _supportPhoneController.dispose();
    _announcementController.dispose();
    super.dispose();
  }

  void _applyToForm(_SiteSettingsData data) {
    _iosUrlController.text = data.iosAppUrl;
    _androidUrlController.text = data.androidAppUrl;
    _siteNameController.text = data.siteName;
    _websiteUrlController.text = data.websiteUrl;
    _supportEmailController.text = data.supportEmail;
    _supportPhoneController.text = data.supportPhone;
    _announcementController.text = data.announcementText;
    _showAppDownload = data.showAppDownload;
    _showStoreBadgesOnAuth = data.showStoreBadgesOnAuth;
    _announcementEnabled = data.announcementEnabled;
  }

  _SiteSettingsData get _currentForm => _SiteSettingsData(
        iosAppUrl: _iosUrlController.text.trim(),
        androidAppUrl: _androidUrlController.text.trim(),
        showAppDownload: _showAppDownload,
        showStoreBadgesOnAuth: _showStoreBadgesOnAuth,
        siteName: _siteNameController.text.trim(),
        supportEmail: _supportEmailController.text.trim(),
        supportPhone: _supportPhoneController.text.trim(),
        websiteUrl: _websiteUrlController.text.trim(),
        announcementEnabled: _announcementEnabled,
        announcementText: _announcementController.text.trim(),
      );

  bool get _hasUnsavedChanges => _currentForm != _savedSettings;

  bool _isValidOptionalUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final snap = await _settingsDoc.get();
      final data = snap.exists && snap.data() != null
          ? _SiteSettingsData.fromMap(snap.data()!).normalized()
          : _SiteSettingsData.defaults;
      if (!mounted) return;
      setState(() {
        _savedSettings = data;
        _applyToForm(data);
        _isLoading = false;
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = e.code == 'permission-denied'
            ? "Permission denied reading 'website_settings'."
            : (e.message ?? 'Failed to load settings.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to load settings: $e';
      });
    }
  }

  void _resetDefaults() {
    setState(() {
      _applyToForm(_SiteSettingsData.defaults);
    });
    showAdminSnack(
      context,
      'Loaded default values. Tap Save Settings to apply.',
    );
  }

  Future<void> _saveSettings() async {
    FocusScope.of(context).unfocus();
    final form = _currentForm.normalized();

    if (!_isValidOptionalUrl(form.iosAppUrl)) {
      showAdminSnack(
        context,
        'Please enter a valid iOS App Store URL (starting with https://).',
        isError: true,
      );
      return;
    }
    if (!_isValidOptionalUrl(form.androidAppUrl)) {
      showAdminSnack(
        context,
        'Please enter a valid Android Google Play URL (starting with https://).',
        isError: true,
      );
      return;
    }
    if (!_isValidOptionalUrl(form.websiteUrl)) {
      showAdminSnack(
        context,
        'Please enter a valid Official Website URL (starting with https://).',
        isError: true,
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _settingsDoc.set(form.toMap(), SetOptions(merge: true));
      if (!mounted) return;
      setState(() {
        _savedSettings = form;
        _applyToForm(form);
        _isSaving = false;
      });
      showAdminSnack(
        context,
        'Website & app settings saved.',
        isSuccess: true,
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final msg = e.code == 'permission-denied'
          ? "Permission denied by Firestore rules for 'website_settings'."
          : (e.message ?? 'Failed to save settings.');
      showAdminSnack(context, msg, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showAdminSnack(context, 'Failed to save settings: $e', isError: true);
    }
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return;
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        showAdminSnack(context, 'Could not open link.', isError: true);
      }
    } catch (_) {
      if (mounted) {
        showAdminSnack(context, 'Could not open link.', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAdminTopBar(),
      endDrawer: TruAgainAdminDrawer(
        activeTabIndex: 4,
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
            eyebrowIcon: Icons.settings_outlined,
            eyebrowText: 'Website Configuration',
            title: 'Website & App Settings',
            subtitle:
                'Manage store download links, support details, and customer announcements.',
            trailing: OutlinedButton.icon(
              onPressed: _isSaving ? null : _resetDefaults,
              icon: Icon(
                Icons.restart_alt_rounded,
                size: 16.sp,
                color: Colors.white,
              ),
              label: Text(
                'Defaults',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9.r),
                ),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AdminDesign.blue),
                  )
                : _loadError != null
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _loadError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: TruAgainUI.danger,
                                ),
                              ),
                              SizedBox(height: 12.h),
                              ElevatedButton(
                                onPressed: _loadSettings,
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
                        onRefresh: _loadSettings,
                        color: AdminDesign.blue,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 100.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildAppLinksCard(),
                              SizedBox(height: 14.h),
                              _buildSupportDetailsCard(),
                              SizedBox(height: 14.h),
                              _buildAnnouncementCard(),
                              SizedBox(height: 14.h),
                              _buildStoreBadgePreviewCard(),
                              SizedBox(height: 18.h),
                              TruAgainPrimaryButton(
                                label: _hasUnsavedChanges
                                    ? 'Save Settings'
                                    : 'No Changes to Save',
                                icon: Icons.save_outlined,
                                isLoading: _isSaving,
                                onPressed:
                                    _hasUnsavedChanges ? _saveSettings : null,
                              ),
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppLinksCard() {
    final iosValid = _iosUrlController.text.trim().isNotEmpty &&
        _isValidOptionalUrl(_iosUrlController.text);
    final androidValid = _androidUrlController.text.trim().isNotEmpty &&
        _isValidOptionalUrl(_androidUrlController.text);

    return _SettingsSectionCard(
      icon: Icons.smartphone_rounded,
      iconBg: AdminDesign.blueBg,
      iconColor: AdminDesign.blue,
      title: 'Mobile App Store Links',
      subtitle: 'Update iOS App Store and Android Google Play URLs.',
      children: [
        const AdminFieldLabel('iOS App Store URL'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _iosUrlController,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: TruAgainUI.inputDecoration(
                  hintText: 'https://apps.apple.com/...',
                ),
              ),
            ),
            if (iosValid) ...[
              SizedBox(width: 8.w),
              _ExternalLinkButton(
                tooltip: 'Open iOS App Store link',
                onTap: () => _openExternalUrl(_iosUrlController.text),
              ),
            ],
          ],
        ),
        SizedBox(height: 14.h),
        const AdminFieldLabel('Android Google Play URL'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _androidUrlController,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: TruAgainUI.inputDecoration(
                  hintText: 'https://play.google.com/store/apps/details?id=...',
                ),
              ),
            ),
            if (androidValid) ...[
              SizedBox(width: 8.w),
              _ExternalLinkButton(
                tooltip: 'Open Google Play Store link',
                onTap: () => _openExternalUrl(_androidUrlController.text),
              ),
            ],
          ],
        ),
        SizedBox(height: 14.h),
        _SettingsToggleTile(
          title: 'Show "Get the App" in Navigation',
          description:
              'Displays the Get the App download trigger in the customer header and sidebar.',
          value: _showAppDownload,
          onChanged: (val) => setState(() => _showAppDownload = val),
        ),
        SizedBox(height: 10.h),
        _SettingsToggleTile(
          title: 'Show Store Badges on Login & Sign-Up',
          description:
              'Displays App Store and Google Play badges beneath authentication cards.',
          value: _showStoreBadgesOnAuth,
          onChanged: (val) => setState(() => _showStoreBadgesOnAuth = val),
        ),
      ],
    );
  }

  Widget _buildSupportDetailsCard() {
    return _SettingsSectionCard(
      icon: Icons.public_rounded,
      iconBg: AdminDesign.goldBg,
      iconColor: AdminDesign.goldText,
      title: 'Website & Support Details',
      subtitle: 'General brand and contact info shared across customer pages.',
      children: [
        const AdminFieldLabel('Platform Name'),
        TextField(
          controller: _siteNameController,
          onChanged: (_) => setState(() {}),
          decoration: TruAgainUI.inputDecoration(hintText: 'TruAgain'),
        ),
        SizedBox(height: 12.h),
        const AdminFieldLabel('Official Website URL'),
        TextField(
          controller: _websiteUrlController,
          keyboardType: TextInputType.url,
          onChanged: (_) => setState(() {}),
          decoration: TruAgainUI.inputDecoration(
            hintText: 'https://truagain.com',
          ),
        ),
        SizedBox(height: 12.h),
        const AdminFieldLabel('Support Email'),
        TextField(
          controller: _supportEmailController,
          keyboardType: TextInputType.emailAddress,
          onChanged: (_) => setState(() {}),
          decoration: TruAgainUI.inputDecoration(
            hintText: 'support@truagain.com',
          ),
        ),
        SizedBox(height: 12.h),
        const AdminFieldLabel('Support Phone Number'),
        TextField(
          controller: _supportPhoneController,
          keyboardType: TextInputType.phone,
          onChanged: (_) => setState(() {}),
          decoration: TruAgainUI.inputDecoration(
            hintText: '+1 (800) 555-0199',
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementCard() {
    final previewText = _announcementController.text.trim();

    return _SettingsSectionCard(
      icon: Icons.campaign_outlined,
      iconBg: AdminDesign.navy.withValues(alpha: 0.08),
      iconColor: AdminDesign.navy,
      title: 'Customer Announcement Banner',
      subtitle: 'Broadcast a portal-wide notice at the top of member pages.',
      children: [
        _SettingsToggleTile(
          title: 'Enable Customer Banner',
          description:
              'Shows this banner above customer pages (hidden for admin accounts).',
          value: _announcementEnabled,
          onChanged: (val) => setState(() => _announcementEnabled = val),
        ),
        SizedBox(height: 12.h),
        const AdminFieldLabel('Banner Message'),
        TextField(
          controller: _announcementController,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: TruAgainUI.inputDecoration(
            hintText:
                'Example: New live Q&A workshop this Thursday at 7 PM EST in The Auditorium.',
          ),
        ),
        if (_announcementEnabled && previewText.isNotEmpty) ...[
          SizedBox(height: 12.h),
          const AdminFieldLabel('Live Preview'),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: AdminDesign.blue,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.campaign_rounded,
                  size: 17.sp,
                  color: AdminDesign.gold,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    previewText,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStoreBadgePreviewCard() {
    final iosUrl = _iosUrlController.text.trim();
    final androidUrl = _androidUrlController.text.trim();
    final hasAny = iosUrl.isNotEmpty || androidUrl.isNotEmpty;

    return _SettingsSectionCard(
      icon: Icons.verified_user_outlined,
      iconBg: TruAgainUI.successBg,
      iconColor: TruAgainUI.successText,
      title: 'Store Badge Preview',
      subtitle: 'Active store buttons displayed in customer portals.',
      children: [
        if (!hasAny)
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: AdminDesign.pageBg,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: AdminDesign.cardBorder),
            ),
            child: Text(
              'Add an iOS or Android store URL to display download badges.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AdminDesign.mutedText,
              ),
            ),
          )
        else
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            children: [
              if (androidUrl.isNotEmpty)
                _StorePreviewButton(
                  icon: Icons.shop_rounded,
                  caption: 'GET IT ON',
                  storeName: 'Google Play',
                  onTap: () => _openExternalUrl(androidUrl),
                ),
              if (iosUrl.isNotEmpty)
                _StorePreviewButton(
                  icon: Icons.apple_rounded,
                  caption: 'Download on the',
                  storeName: 'App Store',
                  onTap: () => _openExternalUrl(iosUrl),
                ),
            ],
          ),
      ],
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _SettingsSectionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, size: 19.sp, color: iconColor),
              ),
              SizedBox(width: 11.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                        color: AdminDesign.navy,
                      ),
                    ),
                    SizedBox(height: 1.5.h),
                    Text(
                      subtitle,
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
          const Divider(height: 1, color: AdminDesign.cardBorder),
          SizedBox(height: 14.h),
          ...children,
        ],
      ),
    );
  }
}

class _SettingsToggleTile extends StatelessWidget {
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsToggleTile({
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
        decoration: BoxDecoration(
          color: AdminDesign.pageBg,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AdminDesign.cardBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w600,
                      color: AdminDesign.navy,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: AdminDesign.mutedText,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 10.w),
            Switch.adaptive(
              value: value,
              activeTrackColor: AdminDesign.blue,
              activeThumbColor: Colors.white,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ExternalLinkButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;

  const _ExternalLinkButton({
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10.r),
        child: Container(
          width: 44.w,
          height: 44.w,
          decoration: BoxDecoration(
            color: AdminDesign.pageBg,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: AdminDesign.cardBorder),
          ),
          child: Icon(
            Icons.open_in_new_rounded,
            size: 18.sp,
            color: AdminDesign.blue,
          ),
        ),
      ),
    );
  }
}

class _StorePreviewButton extends StatelessWidget {
  final IconData icon;
  final String caption;
  final String storeName;
  final VoidCallback onTap;

  const _StorePreviewButton({
    required this.icon,
    required this.caption,
    required this.storeName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: AdminDesign.navy,
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22.sp, color: Colors.white),
            SizedBox(width: 8.w),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  caption,
                  style: TextStyle(
                    fontSize: 9.5.sp,
                    color: Colors.white.withValues(alpha: 0.78),
                    height: 1.1,
                  ),
                ),
                Text(
                  storeName,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
