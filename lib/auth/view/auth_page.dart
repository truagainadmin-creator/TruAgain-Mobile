import 'dart:developer';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/controller/auth_controller.dart';
import 'package:truagain/auth/services/admin_role.dart';
import 'package:truagain/auth/services/session_check.dart';
import 'package:truagain/auth/view/combined_signup.dart';
import 'package:truagain/common/admin_nav_bar.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/nav_bar.dart';
import 'package:truagain/onboarding_screens/on_boarding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with WidgetsBindingObserver {
  final authController = Get.find<AuthController>();
  late final Stream<User?> _authStateStream;
  String? _checkedIncompleteUid;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    // The admin role is read before the first screen opens, so the right home page shows.
    _authStateStream =
        FirebaseAuth.instance.authStateChanges().asyncMap((user) async {
      _isAdmin = user != null && await hasAdminRole(user);
      return user;
    });
    // Register for lifecycle events
    WidgetsBinding.instance.addObserver(this);
    // Ensure we have a fresh auth state when opening the app
    _refreshAuthState();
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // When app is resumed, refresh auth state
      log('App resumed, refreshing auth state');
      _refreshAuthState();
    }
  }

  Future<void> _refreshAuthState() async {
    log('Refreshing auth state on app start');
    
    // Get current user
    final user = FirebaseAuth.instance.currentUser;
    
    if (user != null) {
      try {
        // Force reload the user to ensure we have fresh data
        await user.reload();
        log('User reloaded: ${user.uid}');
        
        // Check for stale/abandoned registrations
        final isIncompleteRegistration = await authController.checkIncompleteRegistration();
        
        if (isIncompleteRegistration) {
          log('Found incomplete registration, user will be redirected or signed out');
          return;
        }
        
        // Check if the user has a proper email (not just phone auth)
        if (user.email == null || user.email!.isEmpty) {
          log('User has no email linked, likely incomplete signup');
          
          // Check if the user exists in Firestore with proper data
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
              
          if (!userDoc.exists || (userDoc.exists && (userDoc.data()?['email'] == null || userDoc.data()?['email'] == ''))) {
            log('User document does not exist or incomplete in Firestore, redirecting to CombinedSignUpScreen');
            
            // If the user has not completed registration, redirect to CombinedSignUpScreen
            // We'll do this in the build method to avoid navigation during async operation
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Get.offAll(() => const CombinedSignUpScreen());
            });
            return;
          }
        }
        
        // Verify the token is still valid
        await user.getIdToken(true);
        _isAdmin = await hasAdminRole(user);
        
        // Force UI update
        if (mounted) setState(() {});
      } catch (e) {
        log('Login check failed: $e');
        if (isSessionRejected(e)) await FirebaseAuth.instance.signOut();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<User?>(
        stream: _authStateStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.active) {
            if (snapshot.hasData) {
              final user = snapshot.data;

              if (user != null &&
                  (user.email == null || user.email!.isEmpty) &&
                  _checkedIncompleteUid != user.uid) {
                _checkedIncompleteUid = user.uid;
                Future.microtask(() async {
                  try {
                    await user.reload();
                    final refreshed = FirebaseAuth.instance.currentUser;
                    if (refreshed != null &&
                        (refreshed.email == null || refreshed.email!.isEmpty)) {
                      final userDoc = await FirebaseFirestore.instance
                          .collection('users')
                          .doc(refreshed.uid)
                          .get();

                      if (!userDoc.exists ||
                          (userDoc.data()?['email'] == null ||
                              userDoc.data()?['email'] == '')) {
                        if (Get.currentRoute != '/CombinedSignUpScreen') {
                          Get.offAll(() => const CombinedSignUpScreen());
                        }
                      }
                    }
                  } catch (e) {
                    log('Error checking incomplete registration: $e');
                  }
                });
              }

              log('User is signed in with UID: ${user?.uid}');
              log('User email: ${user?.email}');

              // Check for admin user first
              if (user != null && _isAdmin) {
                return const AdminNavBar();
              } else if (user != null) {
                // Only show main navigation if user has email linked or complete account
                if (user.email != null && user.email!.isNotEmpty) {
                  return const CustomNavBar();
                } else {
                  // Show loading while we check Firestore in the microtask
                  return Center(child: CustomLoadingIndicator(size: 25.w));
                }
              }
            } else {
              return const OnBoardingScreens();
            }
          }
          return Center(child: CustomLoadingIndicator(size: 25.w));
        },
      ),
    );
  }
}
