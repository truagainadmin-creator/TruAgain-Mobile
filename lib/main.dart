import 'dart:developer';
import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/services/session_check.dart';
import 'package:truagain/admin/controllers/admin_controller.dart';
import 'package:truagain/auditorium/controller/auditorium_controller.dart';
import 'package:truagain/auth/controller/auth_controller.dart';
import 'package:truagain/auth/view/auth_page.dart';
import 'package:truagain/common/app_data.dart';
import 'package:truagain/common/user_activity_service.dart';
import 'package:truagain/frat_houuse/controller/frat_house_controller.dart';
import 'package:truagain/frat_houuse/controller/moderation_controller.dart';
import 'package:truagain/profile/controller/profile_controller.dart';
import 'package:truagain/stripe/controller/subscription_controller.dart';
import 'package:truagain/referal/controller/referral_controller.dart';
import 'package:truagain/profile/view/account_deletion_screen.dart';
import 'package:truagain/profile/view/blocked_users_screen.dart';
import 'package:truagain/profile/view/support_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:truagain/admin/admin_content_management_screen.dart';
import 'package:truagain/admin/edit_book_screen.dart';
import 'package:truagain/admin/edit_course_screen.dart';
import 'package:truagain/admin/admin_disputes_screen.dart';
import 'package:truagain/dean_office/view/user_disputes_screen.dart';
import 'dart:io';
import 'package:truagain/common/app_message.dart';
import 'package:path_provider/path_provider.dart';
import 'package:truagain/referal/view/deep_linking/deep_link_handler.dart';
import 'ai_buddy/controller/chat_controller.dart';
import 'dean_office/controller/ocr_controller.dart';
import 'referal/view/deep_linking/deep_linking_service.dart';
import 'referal/view/deep_linking/deep_linking_test.dart';
import 'auth/services/recaptcha_service.dart';

// App theme colors
class AppColors {
  static const Color primary = Color(0xFF0754C7); // Confidence Blue
  static const Color accent = Color(0xFF397FF0); // Accent Light Blue
  static const Color secondary = Color(0xFF09234B); // Trust Navy
  static const Color gold = Color(0xFFD9A21B); // Achievement Gold
  static const Color background = Colors.white;
  static const Color error = Colors.red;
  static const Color text = Colors.black87;
  static const Color textLight = Colors.black54;
}

// Configure Firebase Auth to not persist user sessions across app restarts
Future<void> _configureFirebaseAuth() async {
  try {
    // Force signout any existing user on app start
    if (FirebaseAuth.instance.currentUser != null) {
      log('Found existing user on app start, ensuring token is valid');
      final User currentUser = FirebaseAuth.instance.currentUser!;

      try {
        // Force reload user to get fresh data
        await currentUser.reload().timeout(kSessionCheckTimeout);
        log('User reloaded on app start: ${currentUser.uid}');

        // Try to refresh the token to check if it's valid
        await currentUser.getIdToken(true).timeout(kSessionCheckTimeout);

        // Verify user exists in Firestore
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .get()
            .timeout(kSessionCheckTimeout);

        // An offline copy cannot prove that the member was removed
        if (!userDoc.exists && !userDoc.metadata.isFromCache) {
          log('User not found in database, signing out: ${currentUser.uid}');
          await FirebaseAuth.instance.signOut();
        } else {
          log('Valid user found at app start: ${currentUser.uid}');
        }
      } catch (e) {
        log('Login check failed at app start: $e');
        if (isSessionRejected(e)) await FirebaseAuth.instance.signOut();
      }
    }
  } catch (e) {
    log('Error configuring Firebase Auth: $e');
  }
}

// Configure WebView to prevent cache directory issues
Future<void> _configureWebView() async {
  try {
    if (Platform.isAndroid) {
      // Try multiple cache directory approaches
      final List<Future<Directory>> directoryFutures = [
        getApplicationDocumentsDirectory(),
        getTemporaryDirectory(),
        getApplicationSupportDirectory(),
      ];

      for (final dirFuture in directoryFutures) {
        try {
          final Directory appDir = await dirFuture;
          final Directory webViewCacheDir =
              Directory('${appDir.path}/cache/WebView');

          // Ensure the WebView cache directory exists
          if (!await webViewCacheDir.exists()) {
            await webViewCacheDir.create(recursive: true);
            log('Created WebView cache directory: ${webViewCacheDir.path}');
          }

          // If we successfully created one, break
          break;
        } catch (e) {
          log('Failed to create WebView cache in directory: $e');
          continue; // Try next directory
        }
      }

      // Alternative approach: Try to create the cache directory in the specific location
      try {
        final Directory specificCacheDir =
            Directory('/data/data/com.truagain.app/cache/WebView');
        if (!await specificCacheDir.exists()) {
          await specificCacheDir.create(recursive: true);
          log('Created specific WebView cache directory: ${specificCacheDir.path}');
        }
      } catch (e) {
        log('Could not create specific cache directory: $e');
      }
    }
  } catch (e) {
    log('Error configuring WebView: $e');
    // Continue without WebView configuration if it fails
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Initialize Firebase App Check for reCAPTCHA and security
  await RecaptchaService.initializeAppCheck();
  
  // 🔍 Verify which Firebase project + app is actually loaded
  final options = Firebase.app().options;

  log('🔥 Firebase Debug Info 🔥');
  log('Project ID: ${options.projectId}');
  log('App ID: ${options.appId}');
  log('API Key: ${options.apiKey}');
  log('Messaging Sender ID: ${options.messagingSenderId}');
  log('Storage Bucket: ${options.storageBucket}');
  
  // Enable app verification with reCAPTCHA protection
  // Firebase automatically handles reCAPTCHA verification when needed
  // For production, ensure appVerificationDisabledForTesting is false (default)
  
  // Run auth verification, Android WebView setup, and SharedPreferences load in parallel
  await Future.wait([
    _configureFirebaseAuth(),
    _configureWebView(),
    AppData.shared.loadFromSharedPreferences(),
  ]);

  // Core global controllers needed immediately on startup
  Get.put(AuthController());
  Get.put(ProfileController());
  Get.put(PostsContoller());
  Get.put(UserActivityService());
  Get.put(DeepLinkingService());

  // Feature controllers initialized lazily on first use
  Get.lazyPut(() => AdminController(), fenix: true);
  Get.lazyPut(() => AuditoriumController(), fenix: true);
  Get.lazyPut(() => ModerationController(), fenix: true);
  Get.lazyPut(() => OCRController(), fenix: true);
  Get.lazyPut(() => ChatController(), fenix: true);
  Get.lazyPut(() => SubscriptionController(), fenix: true);
  Get.lazyPut(() => ReferralController(), fenix: true);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late AppLinks appLinks;

  @override
  void initState() {
    super.initState();
    _initializeAppLinks();
  }

  Future<void> _initializeAppLinks() async {
    try {
      appLinks = AppLinks();
      // Initialize the stream listener only after AppLinks is properly initialized
      await Future.delayed(const Duration(
          milliseconds: 100)); // Small delay to ensure proper initialization

      if (!mounted) return;

      appLinks.uriLinkStream.listen(
        (uri) async {
          print('🔗 [MAIN] URI: $uri');
          await deepLinkHandler(uri);
        },
        onError: (err) {
          print('🔗 [MAIN] AppLinks Error: $err');
        },
      );

      log('🚀 [MAIN] AppLinks initialized successfully');
    } catch (e) {
      print('🔗 [MAIN] Error initializing AppLinks: $e');
      // Handle the error gracefully - maybe show a snackbar or retry initialization
    }
  }

  @override
  void dispose() {
    // Clean up any resources if needed
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      builder: (context, child) {
        return GetMaterialApp(
          title: 'TruAgain',
          scaffoldMessengerKey: appMessengerKey,
          theme: ThemeData(
            primarySwatch: Colors.blue,
            primaryColor: AppColors.primary,
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              secondary: AppColors.secondary,
              error: AppColors.error,
            ),
            scaffoldBackgroundColor: AppColors.background,
            appBarTheme: const AppBarTheme(
              backgroundColor: AppColors.background,
              foregroundColor: Color(0xFF111827),
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              iconTheme: IconThemeData(
                color: Color(0xFF111827),
              ),
            ),
            cardTheme: CardThemeData(
              color: Colors.white,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            checkboxTheme: CheckboxThemeData(
              checkColor: const WidgetStatePropertyAll(Colors.white),
              fillColor: WidgetStateProperty.resolveWith<Color>((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.primary;
                }
                return Colors.white;
              }),
              side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFFF8F9FC),
              hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
            buttonTheme: const ButtonThemeData(
              buttonColor: AppColors.primary,
              textTheme: ButtonTextTheme.primary,
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
              ),
            ),
            useMaterial3: true,
          ),
          debugShowCheckedModeBanner: false,
          initialRoute: '/',
          getPages: [
            GetPage(name: '/', page: () => const AuthPage()),
            GetPage(
                name: '/blocked-users', page: () => const BlockedUsersScreen()),
            GetPage(
                name: '/account-deletion',
                page: () => const AccountDeletionScreen()),
            GetPage(name: '/support', page: () => const SupportScreen()),
            GetPage(
                name: '/admin/content-management',
                page: () => const AdminContentManagementScreen()),
            GetPage(
                name: '/admin/edit-book', page: () => const EditBookScreen()),
            GetPage(
                name: '/admin/edit-course',
                page: () => const EditCourseScreen()),
            GetPage(
                name: '/admin/disputes',
                page: () => const AdminDisputesScreen()),
            GetPage(name: '/user/disputes', page: () => UserDisputesScreen()),
            GetPage(
                name: '/deep-link-test',
                page: () => const DeepLinkTestScreen()),
          ],
          home: const AuthPage(),
        );
      },
    );
  }
}
