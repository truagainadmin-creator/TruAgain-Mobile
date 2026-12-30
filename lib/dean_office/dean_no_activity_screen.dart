import 'package:flutter/material.dart';
import 'package:truagain/dean_office/view/dean_zero_activity_screen.dart';

/// Dean Office tab before a credit report is uploaded. It is shown inside the
/// tab layout, so the bottom menu stays visible.
class DeanOfficeNoActivity extends StatelessWidget {
  const DeanOfficeNoActivity({super.key});

  @override
  Widget build(BuildContext context) => const DeanZeroActivityScreen();
}
