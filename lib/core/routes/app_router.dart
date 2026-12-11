import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/auth_session.dart';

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
import '../../features/account/presentation/notifications_page.dart';
import '../../features/account/presentation/profile_page.dart';
import '../../features/account/presentation/settings_page.dart';
import '../../features/account/presentation/admin/admin_manage_users_page.dart';
import '../../features/account/presentation/admin/admin_send_notification_page.dart';
import '../../features/book_shop/presentation/pages/admin/admin_payment_settings_page.dart';
import '../../features/exam_papers/presentation/pages/admin/admin_manage_papers_page.dart';
import '../../features/subscription/presentation/pages/admin/admin_manage_plans_page.dart';
import '../../features/subscription/presentation/pages/user/subscription_page.dart';
import 'app_routes.dart';

/// Pages that can be opened without being signed in.
const Set<String> _publicRoutes = {
  AppRoutes.splash,
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
};

/// Route guard (H13, C4).
/// - Signed-out users can only see the public pages. Because the router
///   listens to [AuthSession], logging out from anywhere sends the user to
///   Login and clears the back stack.
/// - `/admin/...` pages need an admin profile.
/// NOTE: this is only the UI side. The real protection is in
/// `firestore.rules` (users cannot make themselves admin/premium).
String? _guard(BuildContext context, GoRouterState state) {
  final location = state.matchedLocation;
  if (_publicRoutes.contains(location)) return null;

  final firebaseUser = FirebaseAuth.instance.currentUser;
  if (firebaseUser == null || !AuthSession.instance.isLoggedIn) {
    // Splash restores the session on app start.
    return firebaseUser == null ? AppRoutes.login : AppRoutes.splash;
  }

  if (location.startsWith('/admin') && !AuthSession.instance.isAdmin) {
    return AppRoutes.dashboard;
  }
  return null;
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  refreshListenable: AuthSession.instance,
  redirect: _guard,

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
      path: AppRoutes.adminManagePlans,
      name: 'adminManagePlans',
      builder: (_, __) => const AdminManagePlansPage(),
    ),
    // H11: old empty "Add Plan" placeholder now goes to Manage Plans.
    GoRoute(
      path: AppRoutes.adminAddPlan,
      redirect: (_, __) => AppRoutes.adminManagePlans,
    ),
    GoRoute(
      path: AppRoutes.adminManagePapers,
      name: 'adminManagePapers',
      builder: (_, __) => const AdminManagePapersPage(),
    ),

    // ============================================================
    // ACCOUNT ROUTES (M2, M15)
    // ============================================================
    GoRoute(
      path: AppRoutes.profile,
      name: 'profile',
      builder: (_, __) => const ProfilePage(),
    ),
    GoRoute(
      path: AppRoutes.settings,
      name: 'settings',
      builder: (_, __) => const SettingsPage(),
    ),
    GoRoute(
      path: AppRoutes.notifications,
      name: 'notifications',
      builder: (_, __) => const NotificationsPage(),
    ),
    GoRoute(
      path: AppRoutes.bookmarks,
      name: 'bookmarks',
      builder: (_, __) => const ExamPapersPage(bookmarkedOnly: true),
    ),
    GoRoute(
      path: AppRoutes.adminPaymentSettings,
      name: 'adminPaymentSettings',
      builder: (_, __) => const AdminPaymentSettingsPage(),
    ),
    GoRoute(
      path: AppRoutes.adminManageUsers,
      name: 'adminManageUsers',
      builder: (_, __) => const AdminManageUsersPage(),
    ),
    GoRoute(
      path: AppRoutes.adminSendNotification,
      name: 'adminSendNotification',
      builder: (_, state) => AdminSendNotificationPage(
        userId: state.uri.queryParameters['userId'],
        userLabel: state.uri.queryParameters['user'],
      ),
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
      builder: (_, state) => ExamPapersPage(
        category: state.uri.queryParameters['category'],
        paperId: state.uri.queryParameters['paperId'],
      ),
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
