import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/ai_buddy/controller/chat_controller.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/dean_office/view/credit_dispute_letter.dart';
import 'package:truagain/auth/controller/api_controller.dart';
import 'package:truagain/profile/controller/profile_controller.dart';

class DisputeDetailsScreen extends StatefulWidget {
  final List<Map<String, String>>? selectedIssues;
  
  const DisputeDetailsScreen({super.key, this.selectedIssues});

  @override
  State<DisputeDetailsScreen> createState() => _DisputeDetailsScreenState();
}

class _DisputeDetailsScreenState extends State<DisputeDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final chatController = Get.put(ChatController());
  final apiController = Get.put(APIController());
  final profileController = Get.put(ProfileController());
  bool _isLoading = false;

  // Controllers for editable fields
  List<TextEditingController> _creditorControllers = [];
  List<TextEditingController> _accountNumberControllers = [];

  // Track editability
  List<bool> _isCreditorEditable = [];
  List<bool> _isAccountNumberEditable = [];

  // List to store selected demands for each account
  List<String?> _selectedDemands = [];
  List<String?> _selectedAccountTypes = [];
  List<String?> _selectedFcraSections = [];
  List<String?> _selectedMetro2Sections = [];
  List<String?> _selectedCivilCaseLaws = [];

  // Manual accounts
  List<Map<String, dynamic>> _manualAccounts = [];
  // Round and final dispute tracking
  int _currentRound = 1;
  bool _isFinalDispute = false;
  late final TextEditingController _roundController;

  // Account types mapping
  final List<String> accountTypes = [
    'Late Payments',
    'Student Loans',
    'Collections',
    'Medical Collections',
    'Charged-Off Accounts',
    'Repossessions',
    'Hard Inquiries',
    'Child Support',
    'Bankruptcy',
  ];

  final Map<String, List<String>> fcraSections = {
    'Late Payments': [
      '15 USC 1666(b): Obligations regarding correction of billing errors.',
      '15 USC 1637(b): Duty to provide accurate billing statements.',
      '15 USC 1681s-2: Responsibility to maintain accurate reporting by furnishers.',
      '15 USC 1681i: Requirements for reinvestigation of disputed information.',
      'FCRA § 623(a)(1)(A): Liability for inaccurate reporting of late payments.',
    ],
    'Student Loans': [
      'FCRA § 611(a): Right to dispute and correct inaccurate credit information.',
    ],
    'Collections': [
      '12 CFR 1006.34C: Validation of debt disclosure requirements.',
      '12 CFR 1006.6C: Communication protections under FDCPA.',
      '15 USC 1681e(b): Requirement for accurate reporting.',
      '15 USC 1681s-2(a): Furnisher duties to ensure accuracy.',
      'FCRA § 611(a): Right to dispute and demand investigation.',
    ],
    'Medical Collections': [
      '15 USC 1681i: Reinvestigation requirements.',
      '15 USC 1681s-2: Furnisher responsibilities.',
      '26 USC § 9816: Protection against reporting unresolved medical disputes.',
    ],
    'Charged-Off Accounts': [
      '15 USC 1681b(2): Permissible purposes for accessing reports.',
      '15 USC 1681(q): Unauthorized access protections.',
      '15 USC 1681c-2: Fraud alert and identity theft resolution.',
      'FCRA § 609: Validation of account ownership.',
    ],
    'Repossessions': [
      '15 USC 1681i: Right to dispute and reinvestigation.',
      '15 USC 1681s-2: Furnisher duties for accuracy.',
      'UCC9 Part 6: Regulations for secured transactions and repossessions.',
    ],
    'Hard Inquiries': [
      '15 USC 1681b(2): Consumer consent requirements.',
      '15 USC 1681(q): Prohibition of unauthorized access.',
      '15 USC 1681c-2: Fraud alerts and resolution.',
      'FCRA § 604: Permissible purpose.',
    ],
    'Child Support': [
      '15 USC 1681i: Reinvestigation requirements.',
      '15 USC 1681s-2: Furnisher duties.',
    ],
    'Bankruptcy': [
      '15 USC 1681b(2): Permissible purpose limitations.',
      '15 USC 1681(q): Protection against unauthorized access.',
      '18 USC 1028(A): Penalties for identity theft.',
      '15 USC 1681c-2: Fraud alert and resolution.',
    ],
  };

  final Map<String, List<String>> civilCaseLaws = {
    'Late Payments': [
      'Harris v. Mexican Specialty Foods, Inc.',
      'Gorman v. Wolpoff & Abramson, LLP',
      'Waldron v. U.S. Bank N.A.',
      'Saunders v. Branch Banking & Trust Co.',
      'Johnson v. MBNA America Bank, NA',
    ],
    'Student Loans': [
      'Gorman v. Wolpoff & Abramson, LLP',
      'Pintor v. Chase Bank USA, N.A.',
      'Hinkle v. Midland Credit Management, Inc.',
      'Drew v. Equifax Information Services, LLC',
      'Dennis v. BEH-1, LLC',
    ],
    'Collections': [
      'Waldron v. U.S. Bank N.A.',
      'Richardson v. Fleet Bank of Massachusetts',
      'Camacho v. Bridgeport Financial Inc.',
      'Clark v. Capital Credit & Collection Services, Inc.',
      'Tourgeman v. Collins Financial Services, Inc.',
    ],
    'Medical Collections': [
      'Drew v. Equifax Information Services, LLC',
      'Graziano v. Harrison',
      'Evon v. Law Offices of Sidney Mickell',
      'Heintz v. Jenkins',
      'Spokeo, Inc. v. Robins',
    ],
    'Charged-Off Accounts': [
      'Cohen v. Brown',
      'Dalton v. Capital Associated Industries, Inc.',
      'Sepulvado v. CSC Credit Services, Inc.',
      'Henson v. Santander Consumer USA Inc.',
      'Mangum v. Action Collection Service, Inc.',
    ],
    'Repossessions': [
      'Cohen v. Brown',
      'Vallies v. Sky Bank',
      'Rucker v. Davis',
      'Johnson v. Riddle',
      'Thomas v. Simpson & Son, Inc.',
    ],
    'Hard Inquiries': [
      'Smith v. Haines',
      'Pintos v. Pacific Creditors Association',
      'Dennis v. BEH-1, LLC',
      'Dalton v. Capital Associated Industries, Inc.',
      'Thomas v. TransUnion, LLC',
    ],
    'Child Support': [
      'Patterson v. TransUnion, LLC',
      'White v. Experian Information Solutions, Inc.',
      'Willis v. Capital Credit & Collection Service, Inc.',
      'Miller v. TransUnion, LLC',
      'Anderson v. Capital One Bank',
    ],
    'Bankruptcy': [
      'Spokeo, Inc. v. Robins',
      'Cohen v. Brown',
      'Acosta v. TransUnion, LLC',
      'Hernandez v. Experian Information Solutions, Inc.',
      'Torres v. Chase Bank USA, N.A.',
    ],
  };

  final Map<String, List<String>> metro2Sections = {
    'Late Payments': [
      'Code 008: Late due to change of address, never received statement.',
      'Code 105: Disputes date of last payment/open/delinquency.',
      'Code 106: Disputes present/previous account status/payment history profile/payment rating.',
      'Code 112: Claims inaccurate information.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Student Loans': [
      'Code 001: Not his/her account.',
      'Code 023: Claims account closed.',
      'Code 024: Claims account closed by consumer.',
      'Code 107: Disputes special comment/compliance condition code/narrative remarks.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Collections': [
      'Code 001: Not his/her account.',
      'Code 006: Not aware of collection.',
      'Code 012: Claims paid original creditor before collection status.',
      'Code 014: Claims paid before collection status.',
      'Code 040: Account involved in litigation.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Medical Collections': [
      'Code 038: Claims active military duty.',
      'Code 039: Insurance claim delayed.',
      'Code 041: Claims victim of natural or declared disaster.',
      'Code 112: Claims inaccurate information.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Charged-Off Accounts': [
      'Code 010: Settlement or partial payments accepted.',
      'Code 012: Claims paid original creditor before collection status.',
      'Code 105: Disputes date of last payment/open/delinquency.',
      'Code 106: Disputes present/previous account status/payment history profile/payment rating.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Repossessions': [
      'Code 023: Claims account closed.',
      'Code 031: Contract canceled or rescinded.',
      'Code 037: Account included in bankruptcy.',
      'Code 041: Claims victim of natural or declared disaster.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Hard Inquiries': [
      'Code 001: Not his/her account.',
      'Code 002: Belongs to another individual with the same/similar name.',
      'Code 103: True identity fraud/account fraudulently opened.',
      'Code 105: Disputes date of inquiry.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Child Support': [
      'Code 101: Not liable for account (e.g., belongs to ex-spouse).',
      'Code 105: Disputes date of payment or delinquency.',
      'Code 112: Claims inaccurate information.',
      'Code 107: Disputes compliance condition code/narrative remarks.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
    'Bankruptcy': [
      'Code 019: Included in the bankruptcy of another person.',
      'Code 037: Account included in bankruptcy.',
      'Code 102: Account reaffirmed or not included in bankruptcy.',
      'Code 112: Claims inaccurate information.',
      'Code XR: Mandatory deletion for unverifiable information.',
    ],
  };

  final Map<String, List<String>> demands = {
    'Late Payments': [
    'Immediate deletion of all late payments that violate FCRA or Metro 2 guidelines.',
    '1,000 statutory penalty per FCRA violation.',
    ],
    'Student Loans': [
    'Verification of balances and statuses by the servicer.',
    'Immediate correction or deletion of inaccuracies.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Collections': [
      'Account is unverifiable. Remove or Delete it from my consumer reports.',
    'Proof of debt ownership and itemized statements.',
    'Deletion for unverifiable debts under Metro 2.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Medical Collections': [
    'Deletion of unverifiable medical collections.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Charged-Off Accounts': [
    'Full transaction history and evidence of ownership.',
    'Deletion of unverifiable charged-off accounts.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Repossessions': [
    'Proof of lawful repossession procedures.',
    'Deletion for non-compliance.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Hard Inquiries': [
    'Proof of consumer authorization for each inquiry.',
    'Deletion of unauthorized inquiries.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Child Support': [
    'Deletion of inaccurate child support data.',
      '1,000 statutory penalty per FCRA violation.',
    ],
    'Bankruptcy': [
    'Immediate update of discharged debts status.',
    'Deletion of improperly reported bankruptcy entries.',
      '1,000 statutory penalty per FCRA violation.',
    ],
  };

  @override
  void initState() {
    super.initState();
    _roundController = TextEditingController(text: _currentRound.toString());
    if (widget.selectedIssues != null && widget.selectedIssues!.isNotEmpty) {
      _selectedDemands = List.filled(widget.selectedIssues!.length, null);
      _selectedAccountTypes = List.filled(widget.selectedIssues!.length, null);
      _selectedFcraSections = List.filled(widget.selectedIssues!.length, null);
      _selectedMetro2Sections = List.filled(widget.selectedIssues!.length, null);
      _selectedCivilCaseLaws = List.filled(widget.selectedIssues!.length, null);

      for (var issue in widget.selectedIssues!) {
        final creditor = issue['creditor'] ?? '';
        final accountNumber = issue['accountNumber'] ?? '';

        final isCreditorEditable = creditor.isEmpty || creditor == 'Unknown Creditor';
        final isAccountNumberEditable = accountNumber.isEmpty || accountNumber == 'N/A';

        _creditorControllers.add(TextEditingController(text: creditor));
        _accountNumberControllers.add(TextEditingController(text: accountNumber));

        _isCreditorEditable.add(isCreditorEditable);
        _isAccountNumberEditable.add(isAccountNumberEditable);
      }
    }
    
    // Only add a manual account if no issues are selected (pure manual mode)
    if (widget.selectedIssues == null || widget.selectedIssues!.isEmpty) {
      _addManualAccount();
    }
  }

  @override
  void dispose() {
    _roundController.dispose();
    for (var controller in _creditorControllers) {
      controller.dispose();
    }
    for (var controller in _accountNumberControllers) {
      controller.dispose();
    }
    for (var account in _manualAccounts) {
      account['creditorController']?.dispose();
      account['accountNumberController']?.dispose();
    }
    super.dispose();
  }

  void _updateRound(int nextRound) {
    final clamped = nextRound.clamp(1, 99);
    setState(() {
      _currentRound = clamped;
      final text = clamped.toString();
      if (_roundController.text != text) {
        _roundController.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    });
  }

  void _addManualAccount() {
    setState(() {
      _manualAccounts.add({
        'creditorController': TextEditingController(),
        'accountNumberController': TextEditingController(),
        'selectedDemand': null,
        'selectedAccountType': null,
        'selectedFcraSection': null,
        'selectedMetro2Section': null,
        'selectedCivilCaseLaw': null,
      });
    });
  }

  void _removeManualAccount(int index) {
    if (_manualAccounts.length > 1) {
      setState(() {
        _manualAccounts[index]['creditorController']?.dispose();
        _manualAccounts[index]['accountNumberController']?.dispose();
        _manualAccounts.removeAt(index);
      });
    } else {
      showTruAgainSnack(
        context,
        'At least one account is required.',
        isError: true,
      );
    }
  }

  bool _areAllFieldsSelected() {
    // Check selected issues (only need demands for selected issues)
    bool selectedIssuesValid = widget.selectedIssues == null || 
        widget.selectedIssues!.isEmpty || 
        _selectedDemands.every((demand) => demand != null);
    
    // Check manual accounts (need all fields for manual accounts)
    bool manualAccountsValid = _manualAccounts.isEmpty || _manualAccounts.every((account) => 
        account['selectedDemand'] != null &&
        account['selectedAccountType'] != null &&
        account['selectedFcraSection'] != null &&
        account['selectedMetro2Section'] != null &&
        account['selectedCivilCaseLaw'] != null &&
        account['creditorController'].text.trim().isNotEmpty &&
        account['accountNumberController'].text.trim().isNotEmpty);
    
    // At least one type of account must exist
    bool hasAnyAccounts = (widget.selectedIssues?.isNotEmpty ?? false) || 
        _manualAccounts.any((account) => 
            account['creditorController'].text.trim().isNotEmpty ||
            account['accountNumberController'].text.trim().isNotEmpty);
    
    return selectedIssuesValid && manualAccountsValid && hasAnyAccounts;
  }

  Color _getSeverityColor(String? severity) {
    switch (severity?.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  // Generate dispute letter using the new API format
  void _generateLetter() async {
    final token = await apiController.getAuthToken();
    // First, validate the form fields.
    if (!_formKey.currentState!.validate()) {
      showTruAgainSnack(
        context,
        'Please correct the errors before proceeding.',
        isError: true,
      );
      return;
    }

    // Check if we have any accounts at all
    bool hasSelectedIssues = widget.selectedIssues?.isNotEmpty ?? false;
    bool hasManualAccounts = _manualAccounts.any((account) => 
        account['creditorController'].text.trim().isNotEmpty &&
        account['accountNumberController'].text.trim().isNotEmpty);
    
    if (!hasSelectedIssues && !hasManualAccounts) {
      showTruAgainSnack(
        context,
        'Please add at least one account or select issues from the credit report.',
        isError: true,
      );
      return;
    }

    // Check if all fields are selected
    if (!_areAllFieldsSelected()) {
      showTruAgainSnack(
        context,
        'Please fill in all required fields for all accounts.',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Get current user data
      final currentUser = profileController.userModel.value;
      if (currentUser == null) {
        if (mounted) {
          showTruAgainSnack(
            context,
            'User data not found. Please login again.',
            isError: true,
          );
        }
        return;
      }

      // Capitalize the user name
      String capitalizedName = currentUser.name.split(' ').map((word) => 
          word.isNotEmpty ? word[0].toUpperCase() + word.substring(1).toLowerCase() : word
      ).join(' ');

      // Prepare accounts array for the new API format
      List<Map<String, dynamic>> accountsArray = [];
      
      // Add selected issues
      if (hasSelectedIssues) {
        for (int i = 0; i < widget.selectedIssues!.length; i++) {
          final issue = widget.selectedIssues![i];
          accountsArray.add({
            'creditorName': _creditorControllers[i].text,
            'accountNumber': _accountNumberControllers[i].text,
            'accountType': _selectedAccountTypes[i],
            'fcraSection': _selectedFcraSections[i],
            'metro2Section': _selectedMetro2Sections[i],
            'caseLaw': _selectedCivilCaseLaws[i],
            'demands': _selectedDemands[i],
          });
        }
      }
      
      // Add manual accounts
      for (var account in _manualAccounts) {
        if (account['creditorController'].text.trim().isNotEmpty &&
            account['accountNumberController'].text.trim().isNotEmpty) {
          accountsArray.add({
            'creditorName': account['creditorController'].text,
            'accountNumber': account['accountNumberController'].text,
            'accountType': account['selectedAccountType'],
            'fcraSection': account['selectedFcraSection'],
            'metro2Section': account['selectedMetro2Section'],
            'caseLaw': account['selectedCivilCaseLaw'],
            'demands': account['selectedDemand'],
          });
        }
      }

      // Only what the letter prints. Missing details stay empty, so the letter shows a
      // blank to fill in. The SSN is not sent; the member adds it to the letter.
      final userData = <String, dynamic>{
        'name': capitalizedName,
        'address': currentUser.address,
        'dateOfBirth': currentUser.dateOfBirth,
        'City': currentUser.city,
        'state': currentUser.state,
        'ZIPCode': currentUser.zipCode,
      };

      // Call the API with the new format
      final generatedLetter = await apiController.generateDisputeLetter(
        accounts: accountsArray,
        user: userData,
        round: _currentRound,
        isFinal: _isFinalDispute,
        showErrorSnackbar: false,
      );

      if (generatedLetter != null) {
        // Navigate to the letter screen
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CreditDisputeLetterScreen(
              accounts: accountsArray,
              name: capitalizedName,
              accountNumber: '',
              round: _currentRound,
              isFinal: _isFinalDispute,
             
              bankName: '',
              address: currentUser.address,
              zipCode: currentUser.zipCode,
              emailAddress: currentUser.email,
              disputeReason: '',
              natureOfDispute: '',
              otherReason: '',
              date: "${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}",
              letter: generatedLetter,
              FCRA: '',
              demand: '',
              CivilCase: '',
              Metro2: '',
              hasAccountData: true,
              selectedIssuesForAPI: accountsArray,
              userData: userData,
            ),
          ),
        );
      } else {
        if (mounted) {
          showTruAgainSnack(
            context,
            apiController.lastErrorMessage ??
                'Failed to generate dispute letter.',
            isError: true,
          );
        }
      }
    } catch (error) {
      log("Error generating letter: $error");
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to generate letter.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _isManualAccountComplete(Map<String, dynamic> account) {
    return account['creditorController'].text.trim().isNotEmpty &&
        account['accountNumberController'].text.trim().isNotEmpty &&
        account['selectedAccountType'] != null &&
        account['selectedFcraSection'] != null &&
        account['selectedMetro2Section'] != null &&
        account['selectedCivilCaseLaw'] != null &&
        account['selectedDemand'] != null;
  }

  bool _isSelectedIssueComplete(int index) {
    final creditorOk = !_isCreditorEditable[index] ||
        _creditorControllers[index].text.trim().isNotEmpty;
    final accountNumOk = !_isAccountNumberEditable[index] ||
        _accountNumberControllers[index].text.trim().isNotEmpty;
    return creditorOk && accountNumOk && _selectedDemands[index] != null;
  }

  Widget _buildAccountHeader({
    required int accountNumber,
    required bool isComplete,
    required bool isReportIssue,
    VoidCallback? onRemove,
  }) {
    return Row(
      children: [
        Container(
          width: 28.w,
          height: 28.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.trustNavy,
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Text(
            '$accountNumber',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Account $accountNumber',
                style: TextStyle(
                  fontSize: 15.5.sp,
                  fontWeight: FontWeight.w700,
                  color: TruAgainUI.textPrimary,
                ),
              ),
              Text(
                isReportIssue ? 'From Credit Report' : 'Manual Entry',
                style: TextStyle(
                  fontSize: 11.5.sp,
                  color: TruAgainUI.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (isComplete)
          TruAgainBadgeChip.success('Ready', icon: Icons.check_circle_outline)
        else
          TruAgainBadgeChip.neutral('Incomplete'),
        if (onRemove != null) ...[
          SizedBox(width: 8.w),
          Material(
            color: TruAgainUI.dangerBg,
            borderRadius: BorderRadius.circular(9.r),
            child: InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(9.r),
              child: Container(
                width: 34.w,
                height: 34.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9.r),
                  border: Border.all(color: TruAgainUI.dangerBorder, width: 1),
                ),
                child: Icon(
                  Icons.delete_outline_rounded,
                  color: TruAgainUI.danger,
                  size: 18.sp,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSubsectionTag(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 14.sp, color: AppColors.confidenceBlue),
        SizedBox(width: 6.w),
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            color: AppColors.confidenceBlue,
            letterSpacing: 0.7,
          ),
        ),
      ],
    );
  }

  Widget _buildStyledTextField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool readOnly = false,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TruAgainFieldLabel(label),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          onChanged: onChanged,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w500,
            color: readOnly ? TruAgainUI.textSecondary : TruAgainUI.textPrimary,
          ),
          decoration: TruAgainUI.inputDecoration(
            hintText: hintText,
            prefixIcon: Icon(
              prefixIcon,
              size: 18.sp,
              color: readOnly ? TruAgainUI.hint : TruAgainUI.textSecondary,
            ),
          ).copyWith(
            fillColor:
                readOnly ? TruAgainUI.mutedSurface : TruAgainUI.surfaceSoft,
          ),
        ),
      ],
    );
  }

  Widget _buildStyledDropdown({
    required String label,
    required String? value,
    required String hint,
    required List<String> items,
    required ValueChanged<String?>? onChanged,
    IconData? prefixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TruAgainFieldLabel(label),
        TruAgainDropdown<String>(
          value: value,
          hint: hint,
          prefixIcon: prefixIcon,
          options: items
              .map(
                (item) => TruAgainDropdownOption<String>(
                  value: item,
                  label: item,
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildSelectedIssueCard(int index) {
    final allDemands = [
      ...demands['Late Payments']!,
      ...demands['Student Loans']!,
      ...demands['Collections']!,
      ...demands['Medical Collections']!,
      ...demands['Charged-Off Accounts']!,
      ...demands['Repossessions']!,
      ...demands['Hard Inquiries']!,
      ...demands['Child Support']!,
      ...demands['Bankruptcy']!,
    ].toSet().toList();

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.w),
      decoration: TruAgainUI.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAccountHeader(
            accountNumber: index + 1,
            isComplete: _isSelectedIssueComplete(index),
            isReportIssue: true,
          ),
          Divider(height: 24.h, thickness: 1, color: TruAgainUI.border),
          _buildStyledTextField(
            label: 'Creditor\'s Name',
            controller: _creditorControllers[index],
            readOnly: !_isCreditorEditable[index],
            hintText: 'Enter creditor name',
            prefixIcon: Icons.account_balance_outlined,
            keyboardType: TextInputType.name,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s.-]')),
            ],
            validator: (value) {
              if (_isCreditorEditable[index]) {
                if (value == null || value.isEmpty) {
                  return 'Please enter a creditor name';
                }
                if (value.contains(RegExp(r'[0-9]'))) {
                  return 'Name cannot contain numbers';
                }
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(height: 14.h),
          _buildStyledTextField(
            label: 'Account Number',
            controller: _accountNumberControllers[index],
            readOnly: !_isAccountNumberEditable[index],
            hintText: 'Enter account number',
            prefixIcon: Icons.tag_rounded,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (value) {
              if (_isAccountNumberEditable[index] &&
                  (value == null || value.isEmpty)) {
                return 'Please enter an account number';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(height: 14.h),
          _buildStyledDropdown(
            label: 'Your Demand',
            value: _selectedDemands[index],
            hint: 'Select your demand',
            prefixIcon: Icons.gavel_rounded,
            items: allDemands,
            onChanged: (value) {
              setState(() {
                _selectedDemands[index] = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildManualAccountCard(int displayIndex, int manualIndex) {
    final account = _manualAccounts[manualIndex];
    final String? selectedType = account['selectedAccountType'];
    final bool hasType = selectedType != null;
    final bool canRemove =
        _manualAccounts.length > 1 || (widget.selectedIssues?.isNotEmpty ?? false);

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(16.w),
      decoration: TruAgainUI.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAccountHeader(
            accountNumber: displayIndex + 1,
            isComplete: _isManualAccountComplete(account),
            isReportIssue: false,
            onRemove:
                canRemove ? () => _removeManualAccount(manualIndex) : null,
          ),
          Divider(height: 24.h, thickness: 1, color: TruAgainUI.border),
          _buildSubsectionTag('Account Details', Icons.receipt_long_outlined),
          SizedBox(height: 12.h),
          _buildStyledTextField(
            label: 'Creditor\'s Name',
            controller: account['creditorController'],
            hintText: 'e.g. Capital One, Midland Credit',
            prefixIcon: Icons.account_balance_outlined,
            keyboardType: TextInputType.name,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s.-]')),
            ],
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter a creditor name';
              }
              if (value.contains(RegExp(r'[0-9]'))) {
                return 'Name cannot contain numbers';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(height: 14.h),
          _buildStyledTextField(
            label: 'Account Number',
            controller: account['accountNumberController'],
            hintText: 'Enter digits only',
            prefixIcon: Icons.tag_rounded,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter an account number';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(height: 14.h),
          _buildStyledDropdown(
            label: 'Account Type',
            value: selectedType,
            hint: 'Select account type',
            prefixIcon: Icons.category_outlined,
            items: accountTypes,
            onChanged: (value) {
              setState(() {
                account['selectedAccountType'] = value;
                account['selectedFcraSection'] = null;
                account['selectedMetro2Section'] = null;
                account['selectedCivilCaseLaw'] = null;
                account['selectedDemand'] = null;
              });
            },
          ),
          SizedBox(height: 18.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: TruAgainUI.pageBg,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: TruAgainUI.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSubsectionTag(
                  'Legal Citations & Demand',
                  Icons.balance_outlined,
                ),
                if (!hasType) ...[
                  SizedBox(height: 8.h),
                  Text(
                    'Select an Account Type above to unlock tailored FCRA, Metro 2, Case Law, and Demand options.',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: TruAgainUI.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
                SizedBox(height: 12.h),
                _buildStyledDropdown(
                  label: 'FCRA Section',
                  value: account['selectedFcraSection'],
                  hint: hasType
                      ? 'Select FCRA section'
                      : 'Choose an account type first',
                  items: hasType ? fcraSections[selectedType]! : const [],
                  onChanged: hasType
                      ? (value) {
                          setState(() {
                            account['selectedFcraSection'] = value;
                          });
                        }
                      : null,
                ),
                SizedBox(height: 12.h),
                _buildStyledDropdown(
                  label: 'Metro 2 Section',
                  value: account['selectedMetro2Section'],
                  hint: hasType
                      ? 'Select Metro 2 section'
                      : 'Choose an account type first',
                  items: hasType ? metro2Sections[selectedType]! : const [],
                  onChanged: hasType
                      ? (value) {
                          setState(() {
                            account['selectedMetro2Section'] = value;
                          });
                        }
                      : null,
                ),
                SizedBox(height: 12.h),
                _buildStyledDropdown(
                  label: 'Civil Case Law',
                  value: account['selectedCivilCaseLaw'],
                  hint: hasType
                      ? 'Select civil case law'
                      : 'Choose an account type first',
                  items: hasType ? civilCaseLaws[selectedType]! : const [],
                  onChanged: hasType
                      ? (value) {
                          setState(() {
                            account['selectedCivilCaseLaw'] = value;
                          });
                        }
                      : null,
                ),
                SizedBox(height: 12.h),
                _buildStyledDropdown(
                  label: 'Your Demand',
                  value: account['selectedDemand'],
                  hint: hasType
                      ? 'Select your demand'
                      : 'Choose an account type first',
                  items: hasType ? demands[selectedType]! : const [],
                  onChanged: hasType
                      ? (value) {
                          setState(() {
                            account['selectedDemand'] = value;
                          });
                        }
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoundStepButton({
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    final bool enabled = onTap != null;
    return Material(
      color: enabled ? TruAgainUI.backButtonFill : TruAgainUI.mutedSurface,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10.r),
        child: Container(
          width: 40.w,
          height: 40.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: TruAgainUI.border, width: 1),
          ),
          child: Icon(
            icon,
            size: 18.sp,
            color: enabled ? TruAgainUI.textPrimary : TruAgainUI.hint,
          ),
        ),
      ),
    );
  }

  Widget _buildFilingSettingsCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: TruAgainUI.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSubsectionTag('Filing Options', Icons.tune_rounded),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dispute Round',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Escalation cycle sent to the bureau',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12.w),
              _buildRoundStepButton(
                icon: Icons.remove_rounded,
                onTap: _currentRound > 1
                    ? () => _updateRound(_currentRound - 1)
                    : null,
              ),
              SizedBox(width: 8.w),
              SizedBox(
                width: 56.w,
                child: TextFormField(
                  controller: _roundController,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: TruAgainUI.textPrimary,
                  ),
                  decoration: TruAgainUI.inputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6.w,
                      vertical: 10.h,
                    ),
                  ),
                  onChanged: (value) {
                    final parsed = int.tryParse(value);
                    if (parsed != null && parsed >= 1) {
                      setState(() {
                        _currentRound = parsed.clamp(1, 99);
                      });
                    }
                  },
                ),
              ),
              SizedBox(width: 8.w),
              _buildRoundStepButton(
                icon: Icons.add_rounded,
                onTap: _currentRound < 99
                    ? () => _updateRound(_currentRound + 1)
                    : null,
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Material(
            color: _isFinalDispute ? TruAgainUI.goldBg : TruAgainUI.surfaceSoft,
            borderRadius: BorderRadius.circular(12.r),
            child: InkWell(
              onTap: () {
                setState(() {
                  _isFinalDispute = !_isFinalDispute;
                });
              },
              borderRadius: BorderRadius.circular(12.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: _isFinalDispute
                        ? const Color(0x66D9A21B)
                        : TruAgainUI.border,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    TruAgainCheckbox(
                      value: _isFinalDispute,
                      onChanged: (value) {
                        setState(() {
                          _isFinalDispute = value ?? false;
                        });
                      },
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mark as Final Dispute',
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w600,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            'Flags this letter as a final notice prior to formal escalation.',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              color: TruAgainUI.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildBottomActionBar(int totalAccounts, bool isReady) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: TruAgainUI.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x0D09234B),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  '$totalAccounts ${totalAccounts == 1 ? 'Account' : 'Accounts'} • Round $_currentRound',
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                    color: TruAgainUI.textSecondary,
                  ),
                ),
                const Spacer(),
                isReady
                    ? TruAgainBadgeChip.success(
                        'Ready to Generate',
                        icon: Icons.check_circle_outline,
                      )
                    : TruAgainBadgeChip.neutral('Fill Required Fields'),
              ],
            ),
            SizedBox(height: 10.h),
            TruAgainPrimaryButton(
              label: 'Generate Dispute Letter',
              icon: Icons.description_outlined,
              isLoading: _isLoading,
              onPressed: (_isLoading || !isReady) ? null : _generateLetter,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int selectedCount = widget.selectedIssues?.length ?? 0;
    final int totalAccounts = selectedCount + _manualAccounts.length;
    final bool isReady = _areAllFieldsSelected();
    final bool isManualEmpty = selectedCount == 0 &&
        _manualAccounts.isNotEmpty &&
        _manualAccounts.length == 1 &&
        _manualAccounts.first['creditorController'].text.isEmpty &&
        _manualAccounts.first['accountNumberController'].text.isEmpty;

    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Generate Dispute',
        backgroundColor: Colors.white,
        onBackPressed: () => Get.back(),
      ),
      bottomNavigationBar: _buildBottomActionBar(totalAccounts, isReady),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TruAgainNavyBanner(
                eyebrowIcon: Icons.gavel_outlined,
                eyebrowText: 'DEAN OFFICE',
                title: selectedCount > 0
                    ? 'AI-Targeted Dispute'
                    : 'Manual Dispute Letter',
                subtitle: isManualEmpty || selectedCount == 0
                    ? 'Fill in account details and legal citations to build your letter.'
                    : 'Select your demands for the issues detected on your report.',
                trailing: TruAgainBadgeChip.gold(
                  '$totalAccounts ${totalAccounts == 1 ? 'Account' : 'Accounts'}',
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int index = 0; index < totalAccounts; index++)
                      if (index < selectedCount)
                        _buildSelectedIssueCard(index)
                      else
                        _buildManualAccountCard(index, index - selectedCount),
                    TruAgainSecondaryButton(
                      label: 'Add Another Account',
                      icon: Icons.add_circle_outline_rounded,
                      height: 48.h,
                      onPressed: _addManualAccount,
                    ),
                    SizedBox(height: 14.h),
                    _buildFilingSettingsCard(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
