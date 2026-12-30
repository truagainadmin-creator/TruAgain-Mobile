import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_plus/share_plus.dart';
import 'package:truagain/auditorium/bookpdfviewer.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';

const String _bookDetailScreenDefaultImageUrl =
    'https://cdn3.iconfinder.com/data/icons/it-and-ui-mixed-filled-outlines/48/default_image-1024.png';

class BookDetailScreen extends StatefulWidget {
  final String id;
  final String title;
  final String author;
  final String image;
  final String description;
  final String bookUrl;
  final String userId;

  const BookDetailScreen({
    super.key,
    required this.id,
    required this.image,
    required this.title,
    required this.author,
    required this.description,
    required this.bookUrl,
    required this.userId,
  });

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  void onBookImageClick() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BookPdfViewer(
          pdfUrl: widget.bookUrl,
          bookName: widget.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final author = widget.author.trim();
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Digital Book',
        showBottomDivider: true,
      ),
      body: Column(
        children: [
          TruAgainNavyBanner(
            eyebrowIcon: Icons.menu_book_outlined,
            eyebrowText: 'Digital Book',
            title: widget.title,
            subtitle: author.isNotEmpty ? 'By $author' : null,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: TruAgainUI.cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: onBookImageClick,
                        child: Container(
                          constraints: BoxConstraints(
                            maxHeight: 230.h,
                            maxWidth: 210.w,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12.r),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1809234B),
                                blurRadius: 12,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: TruAgainNetworkImage(
                            fit: BoxFit.contain,
                            imageUrl: widget.image,
                            width: 165.w,
                            height: 220.h,
                            backgroundColor: TruAgainUI.mutedSurface,
                            errorWidget: TruAgainNetworkImage(
                              imageUrl: _bookDetailScreenDefaultImageUrl,
                              fit: BoxFit.contain,
                              width: 165.w,
                              height: 220.h,
                              backgroundColor: TruAgainUI.mutedSurface,
                              errorWidget: Container(
                                width: 165.w,
                                height: 220.h,
                                color: TruAgainUI.mutedSurface,
                                child: Icon(
                                  Icons.menu_book_rounded,
                                  color: TruAgainUI.hint,
                                  size: 46.sp,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 18.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'ABOUT THIS BOOK',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textSecondary,
                            letterSpacing: 0.75,
                          ),
                        ),
                        TruAgainBadgeChip.blue('Digital Guide'),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      widget.description.trim().isNotEmpty
                          ? widget.description.trim()
                          : 'Tap Open PDF below to start reading this guidebook.',
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        color: TruAgainUI.textBody,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: TruAgainUI.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46.h,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final byAuthor = author.isEmpty ? '' : ' by $author';
                          Share.share(
                            'I found "${widget.title}"$byAuthor in the TruAgain app.',
                            subject: widget.title,
                          );
                        },
                        icon: Icon(Icons.share_rounded, size: 17.sp),
                        label: const Text('Share'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: TruAgainUI.textPrimary,
                          side: const BorderSide(color: TruAgainUI.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 46.h,
                      child: ElevatedButton.icon(
                        onPressed: onBookImageClick,
                        icon: Icon(Icons.open_in_new_rounded, size: 17.sp),
                        label: Text(
                          'Open PDF',
                          style: TextStyle(
                            fontSize: 14.5.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.confidenceBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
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
}
