import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/view/combined_signup.dart';
import '../constants/colors.dart';

class OnBoardingScreens extends StatefulWidget {
  const OnBoardingScreens({super.key});

  @override
  State<OnBoardingScreens> createState() => _OnBoardingScreensState();
}

class _OnBoardingScreensState extends State<OnBoardingScreens> {
  late final PageController _pageController;
  // List of dummy data
  final List<PageData> pages = [
    PageData(
        image: 'assets/images/bg_1.png',
        title: 'Auditorium',
        description:
            'A combined space for learning and testing. Users can attend lectures, watch tutorials, and take quizzes or assessments all in one place to build and validate their financial knowledge.',
        vector: false,
        bottomImage: 'assets/images/bottom_1.png',
        bottomVector: 'assets/images/vector1.png'),
    PageData(
        image: 'assets/images/bg_2.png',
        title: "The Dean's Office",
        description: 'The central hub for managing key financial tasks. ',
        vector: false,
        bottomImage: 'assets/images/bottom_1.png',
        bottomVector: 'assets/images/vector1.png'),
    PageData(
        image: 'assets/images/bg_3.png',
        title: 'The Frat House',
        description:
            'A community-driven space for hands-on practice and networking.',
        vector: true,
        bottomImage: 'assets/images/bottom_3.png',
        bottomVector: 'assets/images/vector1.png'),
  ];

  int currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController, // Attach the PageController
            itemCount: pages.length,
            onPageChanged: (index) {
              setState(() {
                currentPage = index;
              });
            },
            itemBuilder: (context, index) {
              final page = pages[index];
              return Stack(
                fit: StackFit.expand,
                children: [
                  BackgroundImage(image: page.image),
                  PositionedBottomContent(
                    bottomImage: page.bottomImage,
                    bottomVector: page.bottomVector,
                    vector: page.vector,
                    title: page.title,
                    description: page.description,
                    isLastPage: index ==
                        pages.length - 1, // Check if it's the last page
                    onPressed: () {
                      if (index < pages.length - 1) {
                        if (_pageController.hasClients) {
                          _pageController.animateToPage(
                            index + 1,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      } else {
                        Get.to(() => const CombinedSignUpScreen());
                      }
                    },
                  ),
                ],
              );
            },
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(top: 8.h, right: 16.w),
                child: Material(
                  color: Colors.black.withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(20.r),
                  child: InkWell(
                    onTap: () {
                      Get.to(() => const CombinedSignUpScreen());
                    },
                    borderRadius: BorderRadius.circular(20.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 6.h,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 24.h,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(pages.length, (index) {
                return Container(
                  margin: EdgeInsets.symmetric(horizontal: 5.w),
                  width: currentPage == index ? 20.w : 10.w,
                  height: 10.h,
                  decoration: BoxDecoration(
                    color: currentPage == index
                        ? AppColors.primaryButtonColor
                        : Colors.grey,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class BackgroundImage extends StatelessWidget {
  final String image;

  const BackgroundImage({
    super.key,
    required this.image,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Image.asset(
        image,
        fit: BoxFit.fill,
        width: 1.sw, // Full screen width
        height: 0.65.sh,
      ),
    );
  }
}

class PositionedBottomContent extends StatelessWidget {
  final String title;
  final String description;
  final String bottomImage;
  final String bottomVector;
  final bool vector;
  final bool isLastPage;
  final VoidCallback onPressed;

  const PositionedBottomContent({
    super.key,
    required this.title,
    required this.description,
    required this.onPressed,
    required this.bottomImage,
    required this.bottomVector,
    required this.vector,
    required this.isLastPage,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 0,
      child: Stack(
        children: [
          SizedBox(
            width: 1.sw, // Full screen width
            height: 0.55.sh, // 55% of screen height
            child: Image.asset(
              bottomImage,
              fit: BoxFit.cover, // Ensure image covers the area
            ),
          ),
          vector
              ? Positioned(
                  top: 25.h, // 25 logical pixels scaled
                  child: SizedBox(
                    height: 0.55.sh,
                    width: 1.sw,
                    child: Image.asset(
                      bottomVector,
                      fit: BoxFit.cover,
                    ),
                  ),
                )
              : const SizedBox(),
          Positioned(
            top: 140.h, // 140 logical pixels scaled
            child: Padding(
              padding: EdgeInsets.all(20.0.r), // Scaled padding
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.all(10.r), // Scaled padding
                    child: SizedBox(
                      width: 0.5.sw, // 50% of screen width
                      child: Text(
                        title,
                        maxLines: 2,
                        style: TextStyle(
                          decoration: TextDecoration.none,
                          textBaseline: TextBaseline.ideographic,
                          color: Colors.black,
                          fontSize: 32.sp, // Scaled font size
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(10.0.r), // Scaled padding
                    child: SizedBox(
                      width: 0.9.sw, // 90% of screen width
                      child: Text(
                        description,
                        style: TextStyle(
                          decoration: TextDecoration.none,
                          textBaseline: TextBaseline.ideographic,
                          color: Colors.black,
                          fontSize: 14.sp, // Scaled font size
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 345.h,
            left: 24.w,
            right: 24.w,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.confidenceBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shadowColor: Colors.transparent,
                minimumSize: Size(double.infinity, 52.h),
                padding: EdgeInsets.symmetric(horizontal: 18.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              onPressed: onPressed,
              child: !isLastPage
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Next',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 6.w),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 20.r,
                        ),
                      ],
                    )
                  : Text(
                      'Get Started',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class PageData {
  final String image;
  final String title;
  final String description;
  final String bottomImage;
  final String bottomVector;
  final bool vector;

  PageData({
    required this.bottomImage,
    required this.bottomVector,
    required this.vector,
    required this.image,
    required this.title,
    required this.description,
  });
}
