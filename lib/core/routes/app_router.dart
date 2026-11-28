import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/pages/email_verification_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/book_shop/presentation/pages/admin/admin_add_book_page.dart';
import '../../features/book_shop/presentation/pages/admin/admin_books_page.dart';
import '../../features/book_shop/presentation/pages/admin/admin_orders_page.dart';
import '../../features/book_shop/presentation/pages/user/book_shop_page.dart';
import '../../features/book_shop/presentation/pages/user/cart_page.dart';
import '../../features/book_shop/presentation/pages/user/order_history_page.dart';
import '../../features/chat/presentation/chat_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/exam_papers/presentation/pages/exam_history_page.dart';
import '../../features/exam_papers/presentation/pages/exam_papers_page.dart';
import '../../features/exam_papers/presentation/pages/upload_exam_paper_page.dart';
import '../../features/splash/presentation/splash_page.dart';
import '../../features/subscription/presentation/pages/admin/admin_add_plan_page.dart';
import '../../features/subscription/presentation/pages/user/subscription_page.dart';
import 'app_routes.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.splash,

  routes: [
    // ============================================================
    // AUTH ROUTES
    // ============================================================
    GoRoute(
      path: AppRoutes.splash,
      name: 'splash',
      builder: (_, __) => const SplashPage(),
    ),
    GoRoute(
      path: AppRoutes.login,
      name: 'login',
      builder: (_, __) => const LoginPage(),
    ),
    GoRoute(
      path: AppRoutes.register,
      name: 'register',
      builder: (_, __) => const RegisterPage(),
    ),
    GoRoute(
      path: AppRoutes.forgotPassword,
      name: 'forgotPassword',
      builder: (_, __) => const ForgotPasswordPage(),
    ),
    GoRoute(
      path: AppRoutes.emailVerification,
      name: 'emailVerification',
      builder: (_, __) => const EmailVerificationPage(),
    ),

    // ============================================================
    // DASHBOARD ROUTES
    // ============================================================
    GoRoute(
      path: AppRoutes.dashboard,
      name: 'dashboard',
      builder: (_, __) => const DashboardPage(),
    ),

    // ============================================================
    // SUBSCRIPTION ROUTES
    // ============================================================
    GoRoute(
      path: AppRoutes.subscription,
      name: 'subscription',
      builder: (_, __) => const SubscriptionPage(),
    ),
    GoRoute(
      path: AppRoutes.adminAddPlan,
      name: 'adminAddPlan',
      builder: (_, __) => const AdminAddPlanPage(),
    ),

    // ============================================================
    // EXAM PAPER ROUTES
    // ============================================================
    GoRoute(
      path: AppRoutes.adminUploadExamPaper,
      name: 'adminUploadExamPaper',
      builder: (_, __) => const UploadExamPaperPage(),
    ),

    GoRoute(
      path: AppRoutes.examPapers,
      name: 'examPapers',
      builder: (_, __) => const ExamPapersPage(),
    ),

    GoRoute(
      path: AppRoutes.history,
      name: 'history',
      builder: (_, __) => const ExamHistoryPage(),
    ),

    // ============================================================
    // Admin Book ROUTE ✅
    // ============================================================
    GoRoute(
      path: AppRoutes.adminBooks,
      name: 'adminBooks',
      builder: (_, __) => const AdminBooksPage(),
    ),

    GoRoute(
      path: AppRoutes.adminAddBook,
      name: 'adminAddBook',
      builder: (_, __) => const AdminAddBookPage(),
    ),

    GoRoute(
      path: AppRoutes.cart,
      name: 'cart',
      builder: (_, __) => const CartPage(),
    ),

    GoRoute(
      path: AppRoutes.orderHistory,
      name: 'orderHistory',
      builder: (_, __) => const OrderHistoryPage(),
    ),

    GoRoute(
      path: AppRoutes.adminOrders,
      name: 'adminOrders',
      builder: (_, __) => const AdminOrdersPage(),
    ),
    // ============================================================
    // User Book ROUTE ✅
    // ============================================================
    GoRoute(
      path: AppRoutes.bookShop,
      name: 'bookShop',
      builder: (_, __) => const BookShopPage(),
    ),
    // ============================================================
    // CHAT ROUTE ✅
    // ============================================================
    GoRoute(
      path: AppRoutes.chat,
      name: 'chat',
      builder: (_, __) => const ChatPage(),
    ),
  ],

  // ============================================================
  // ERROR HANDLER
  // ============================================================
  errorBuilder: (context, state) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Page not found',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The page you are looking for does not exist.',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                // Go back to dashboard
                context.go(AppRoutes.dashboard);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Go to Dashboard'),
            ),
          ],
        ),
      ),
    );
  },
);
