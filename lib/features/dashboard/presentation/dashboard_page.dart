import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/constants/exam_categories.dart';
import '../../../core/services/auth_session.dart';
import '../../../core/widgets/notification_bell.dart';
import '../../../core/routes/app_router.dart';
import '../../../core/routes/app_routes.dart';
import '../../../features/auth/presentation/bloc/auth_bloc/auth_bloc.dart';
import '../../../features/subscription/presentation/bloc/subscription/subscription_bloc.dart';
import '../../exam_papers/data/datasources/exam_attempt_remote_datasource.dart';
import '../../exam_papers/data/datasources/exam_paper_remote_datasource.dart';
import '../../exam_papers/data/model/exam_paper_model.dart';
import '../../subscription/data/model/subscription_model.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final ExamPaperRemoteDatasource _paperDatasource =
      ExamPaperRemoteDatasource();
  final ExamAttemptRemoteDatasource _attemptDatasource =
      ExamAttemptRemoteDatasource();

  List<ExamPaperModel> _recentPapers = [];
  bool _isLoadingPapers = true;

  int _totalPapers = 0;
  int _completedPapers = 0;
  int _inProgressPapers = 0;
  double _averageScore = 0.0;

  // N4: admin counts (null = not loaded)
  int? _totalUsers;
  int? _totalUploads;

  // N8: reload stats when the user comes back to the dashboard.
  bool _wasOnDashboard = true;

  void _onRouteChanged() {
    final path =
        appRouter.routerDelegate.currentConfiguration.uri.path;
    final onDashboard = path == AppRoutes.dashboard;
    if (onDashboard && !_wasOnDashboard && mounted) {
      _loadDashboardData();
    }
    _wasOnDashboard = onDashboard;
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    appRouter.routerDelegate.addListener(_onRouteChanged);
    _loadDashboardData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SubscriptionBloc>().add(LoadUserSubscription());
    });
  }

  Future<void> _loadDashboardData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        setState(() {
          _isLoadingPapers = false;
        });
        return;
      }

      final papers = await _paperDatasource.getPublishedExamPapers();
      papers.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      // M14: run the independent queries in parallel.
      final results = await Future.wait([
        _attemptDatasource.getUserCompletedAttempts(user.uid),
        _attemptDatasource.getUserActiveAttempts(user.uid),
        _attemptDatasource.getUserAveragePercentage(user.uid),
      ]);
      final completedAttempts = results[0] as List;
      final activeAttempts = results[1] as List;
      final averagePercentage = results[2] as double?;

      final totalPapers = papers.length;
      final completedCount = completedAttempts.length;
      final inProgressCount = activeAttempts.length;

      // M6: real average of the user's results (was hard-coded 78.5).
      final double avgScore = averagePercentage ?? 0.0;

      final recent = papers.take(3).toList();

      // N4: real counts for admins.
      int? totalUsers;
      int? totalUploads;
      if (AuthSession.instance.isAdmin) {
        try {
          final counts = await Future.wait([
            FirebaseFirestore.instance.collection('users').count().get(),
            FirebaseFirestore.instance.collection('exam_papers').count().get(),
          ]);
          totalUsers = counts[0].count;
          totalUploads = counts[1].count;
        } catch (e) {
          debugPrint('⚠️ Could not load admin counts: $e');
        }
      }

      if (!mounted) return;

      setState(() {
        _totalUsers = totalUsers;
        _totalUploads = totalUploads;
        _recentPapers = recent;
        _totalPapers = totalPapers;
        _completedPapers = completedCount;
        _inProgressPapers = inProgressCount;
        _averageScore = avgScore;
        _isLoadingPapers = false;
      });
    } catch (e) {
      debugPrint('❌ Error loading dashboard data: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingPapers = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        // C3: use the last known user, not only the *current* state
        // (it may be loading / success / failure at any moment).
        final user = authState is AuthAuthenticated
            ? authState.user
            : AuthSession.instance.user;

        final isAdmin = (user?.userType ?? 'user') == 'admin';

        final isPremium = user?.isPremium ?? false;
        // Admin can switch the AI Assistant off for a user.
        final aiEnabled = isAdmin || (user?.aiEnabled ?? true);
        final displayName = (user?.fullName?.trim().isNotEmpty ?? false)
            ? user!.fullName!.trim()
            : (user?.email ?? '');

        return BlocBuilder<SubscriptionBloc, SubscriptionState>(
          builder: (context, subState) {
            SubscriptionModel? subscription;
            if (subState is SubscriptionUserLoaded) {
              subscription = subState.subscription;
            }

            return Scaffold(
              backgroundColor: Colors.grey.shade50,
              drawer: _CustomDrawer(
                isPremium: isPremium,
                isAdmin: isAdmin,
                subscription: subscription,
                displayName: displayName,
                email: user?.email ?? '',
                aiEnabled: aiEnabled,
              ),
              appBar: _buildAppBar(
                context,
                isPremium,
                isAdmin,
                displayName,
                aiEnabled,
              ),
              body: SafeArea(
                child: _isLoadingPapers
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _loadDashboardData,
                        child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          // Welcome Section
                          SliverToBoxAdapter(
                            child: _WelcomeSection(
                              isPremium: isPremium,
                              isAdmin: isAdmin,
                              subscription: subscription,
                              displayName: displayName,
                            ),
                          ),

                          // Upload Paper Card - Admin only
                          if (isAdmin)
                            SliverToBoxAdapter(child: const _UploadPaperCard()),

                          // Stats
                          SliverToBoxAdapter(
                            child: _StatsSection(
                              totalPapers: _totalPapers,
                              completedPapers: _completedPapers,
                              inProgressPapers: _inProgressPapers,
                              averageScore: _averageScore,
                              isPremium: isPremium,
                              isAdmin: isAdmin,
                              totalUsers: _totalUsers,
                              totalUploads: _totalUploads,
                            ),
                          ),

                          // Quick Actions
                          SliverToBoxAdapter(
                            child: _QuickActionsSection(
                              isPremium: isPremium,
                              isAdmin: isAdmin,
                              aiEnabled: aiEnabled,
                            ),
                          ),

                          // Recent Papers
                          SliverToBoxAdapter(
                            child: _buildSectionHeader(
                              context,
                              'Recent Papers',
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: _RecentPapersList(papers: _recentPapers),
                          ),

                          // Categories
                          SliverToBoxAdapter(
                            child: _buildSectionHeader(
                              context,
                              'Browse Categories',
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: _CategoriesGrid(
                              isPremium: isPremium,
                              isAdmin: isAdmin,
                            ),
                          ),

                          // Premium Banner
                          if (!isPremium && !isAdmin)
                            SliverToBoxAdapter(child: _PremiumBanner()),

                          const SliverToBoxAdapter(child: SizedBox(height: 80)),
                        ],
                      ),
                      ),
              ),
            );
          },
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    bool isPremium,
    bool isAdmin,
    String displayName,
    bool aiEnabled,
  ) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: Builder(
        builder: (context) => IconButton(
          icon: const Icon(Icons.menu, color: Color(0xFF1E1B4B)),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child: Text(
                'R',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // ✅ Fixed: Expanded to prevent overflow
          Expanded(
            child: Text(
              'Rank Rise',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E1B4B),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isAdmin) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'ADMIN',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ] else if (isPremium) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.amber,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'PRO',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (aiEnabled)
          IconButton(
            onPressed: () {
              context.push('/chat');
            },
            icon: const Icon(
              Icons.chat_bubble_outline,
              color: Color(0xFF4B5563),
            ),
            tooltip: 'AI Assistant',
          ),
        // Notifications with unread badge
        NotificationBell(
          onPressed: () => context.push(AppRoutes.notifications),
        ),
        // M2: profile page
        InkWell(
          onTap: () => context.push(AppRoutes.profile),
          customBorder: const CircleBorder(),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFF4F46E5),
            child: Text(
              displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: Colors.grey.shade200),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E1B4B),
            ),
          ),
          TextButton(
            onPressed: () {
              context.push(AppRoutes.examPapers);
            },
            child: const Text('See All'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 1. Custom Drawer
// ============================================================
class _CustomDrawer extends StatelessWidget {
  final bool isPremium;
  final bool isAdmin;
  final SubscriptionModel? subscription;
  final String displayName;
  final String email;
  final bool aiEnabled;

  const _CustomDrawer({
    this.aiEnabled = true,
    required this.isPremium,
    required this.isAdmin,
    this.subscription,
    required this.displayName,
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    // Captured now: the drawer's own context is gone after it closes.
    final authBloc = context.read<AuthBloc>();
    final rootNavigator = Navigator.of(context, rootNavigator: true);

    final expiryText = subscription?.expiryDate != null
        ? 'Expires: ${_formatDate(subscription!.expiryDate!)}'
        : 'No active subscription';

    String roleLabel = 'Free Member';
    Color roleColor = Colors.white70;

    if (isAdmin) {
      roleLabel = '🔑 Admin';
      roleColor = Colors.amber.shade200;
    } else if (isPremium) {
      roleLabel = '✨ Premium Member';
      roleColor = Colors.white70;
    }

    return Drawer(
      width: 280,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: isAdmin
                    ? const LinearGradient(
                        colors: [Color(0xFFDC2626), Color(0xFF7C3AED)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : isPremium
                    ? const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : const LinearGradient(
                        colors: [Color(0xFF4F46E5), Color(0xFF1E1B4B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            displayName.isNotEmpty
                                ? displayName[0].toUpperCase()
                                : 'R',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF4F46E5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (isAdmin)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'ADMIN',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        )
                      else if (isPremium)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'PREMIUM',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // L2: show the user's name and email
                  Text(
                    displayName.isNotEmpty ? displayName : 'Rank Rise',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  if (email.isNotEmpty && email != displayName)
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  Text(
                    roleLabel,
                    style: TextStyle(fontSize: 14, color: roleColor),
                  ),
                  if ((isPremium || isAdmin) && subscription != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      expiryText,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Drawer Items
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildDrawerItem(
                    context,
                    icon: Icons.dashboard,
                    title: 'Dashboard',
                    route: AppRoutes.dashboard,
                    isSelected: true,
                  ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.upload_file,
                      title: 'Upload Paper',
                      route: AppRoutes.adminUploadExamPaper,
                      color: const Color(0xFF059669),
                    ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.people_alt_outlined,
                      title: 'Manage Users',
                      route: AppRoutes.adminManageUsers,
                      color: const Color(0xFF0EA5E9),
                    ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.campaign_outlined,
                      title: 'Send Notification',
                      route: AppRoutes.adminSendNotification,
                      color: const Color(0xFF7C3AED),
                    ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.library_books,
                      title: 'Manage Papers',
                      route: AppRoutes.adminManagePapers,
                      color: const Color(0xFF4F46E5),
                    ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.book,
                      title: 'Manage Books',
                      route: AppRoutes.adminBooks,
                      color: const Color(0xFFD97706),
                    ),
                  _buildDrawerItem(
                    context,
                    icon: Icons.assignment,
                    title: 'Exam Papers',
                    route: AppRoutes.examPapers,
                    color: const Color(0xFF4F46E5),
                  ),
                  if (aiEnabled)
                    _buildDrawerItem(
                      context,
                      icon: Icons.chat_bubble_outline,
                      title: 'AI Assistant',
                      route: '/chat',
                      color: const Color(0xFF7C3AED),
                    ),
                  _buildDrawerItem(
                    context,
                    icon: Icons.shopping_bag_outlined,
                    title: 'Book Shop',
                    route: AppRoutes.bookShop,
                    color: const Color(0xFF4F46E5),
                  ),
                  // H11: admins get the real plan management page; users get
                  // the purchase page. The empty "Add Plan" item is removed.
                  _buildDrawerItem(
                    context,
                    icon: Icons.subscriptions,
                    title: isAdmin
                        ? 'Manage Plans'
                        : (isPremium ? 'Premium Plan' : 'Upgrade to Premium'),
                    route: isAdmin
                        ? AppRoutes.adminManagePlans
                        : AppRoutes.subscription,
                    color: isAdmin
                        ? const Color(0xFFDC2626)
                        : (isPremium ? Colors.green : const Color(0xFF4F46E5)),
                  ),
                  const Divider(height: 32, thickness: 1),
                  _buildDrawerItem(
                    context,
                    icon: Icons.history,
                    title: 'History',
                    route: AppRoutes.history,
                  ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.shopping_cart,
                      title: 'Manage Orders',
                      route: AppRoutes.adminOrders,
                    ),
                  if (isAdmin)
                    _buildDrawerItem(
                      context,
                      icon: Icons.account_balance_outlined,
                      title: 'Payment Settings',
                      route: AppRoutes.adminPaymentSettings,
                    ),
                  _buildDrawerItem(
                    context,
                    icon: Icons.shopping_cart,
                    title: 'Order History',
                    route: AppRoutes.orderHistory,
                  ),
                  _buildDrawerItem(
                    context,
                    icon: Icons.bookmark,
                    title: 'Bookmarks',
                    route: AppRoutes.bookmarks,
                  ),
                  const Divider(height: 32, thickness: 1),
                  _buildDrawerItem(
                    context,
                    icon: Icons.person_outline,
                    title: 'My Profile',
                    route: AppRoutes.profile,
                  ),
                  _buildDrawerItem(
                    context,
                    icon: Icons.settings,
                    title: 'Settings',
                    route: AppRoutes.settings,
                  ),
                  _buildDrawerItem(
                    context,
                    icon: Icons.logout,
                    title: 'Logout',
                    route: null,
                    onTap: () => _confirmLogout(authBloc, rootNavigator),
                    color: Colors.red.shade400,
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    // N10: icon instead of a second version label.
                    child: const Icon(
                      Icons.school_rounded,
                      size: 18,
                      color: Color(0xFF4F46E5),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    isAdmin
                        ? 'Admin v${AppInfo.version}'
                        : (isPremium
                              ? 'Premium v${AppInfo.version}'
                              : 'Free v${AppInfo.version}'),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? route,
    VoidCallback? onTap,
    bool isSelected = false,
    Color? color,
  }) {
    final isActive =
        route != null && route == ModalRoute.of(context)?.settings.name;

    return ListTile(
      leading: Icon(
        icon,
        color: isSelected || isActive
            ? const Color(0xFF4F46E5)
            : color ?? Colors.grey.shade600,
        size: 22,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: isSelected || isActive
              ? FontWeight.w600
              : FontWeight.w500,
          color: isSelected || isActive
              ? const Color(0xFF4F46E5)
              : color ?? const Color(0xFF1E1B4B),
        ),
      ),
      trailing: isSelected || isActive
          ? Container(
              width: 4,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5),
                borderRadius: BorderRadius.circular(2),
              ),
            )
          : null,
      selected: isSelected || isActive,
      selectedTileColor: const Color(0xFF4F46E5).withValues(alpha: 0.05),
      onTap: () {
        // L3: close the drawer first, then navigate.
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        if (isSelected) return;
        if (route != null) {
          router.push(route);
        } else if (onTap != null) {
          onTap();
        }
      },
    );
  }

  void _confirmLogout(AuthBloc authBloc, NavigatorState rootNavigator) {
    // The drawer is already closed here, so use the root navigator.
    showDialog<bool>(
      context: rootNavigator.context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    ).then((confirmed) {
      // C4: the router redirect sends the user to Login after this.
      if (confirmed == true) authBloc.add(const LogoutSubmitted());
    });
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = date.difference(now);
    if (difference.inDays > 0) {
      return '${difference.inDays} days left';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hours left';
    } else {
      return 'Expires today';
    }
  }
}

// ============================================================
// 2. Welcome Section
// ============================================================
class _WelcomeSection extends StatelessWidget {
  final bool isPremium;
  final bool isAdmin;
  final SubscriptionModel? subscription;

  final String displayName;

  const _WelcomeSection({
    required this.isPremium,
    required this.isAdmin,
    this.subscription,
    this.displayName = '',
  });

  @override
  Widget build(BuildContext context) {
    final gradient = isAdmin
        ? const LinearGradient(
            colors: [Color(0xFFDC2626), Color(0xFF7C3AED)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : isPremium
        ? const LinearGradient(
            colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : const LinearGradient(
            colors: [Color(0xFF4F46E5), Color(0xFF1E1B4B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    final roleText = isAdmin
        ? 'Admin Panel 🔑'
        : (isPremium
              ? 'Enjoy all premium features ✨'
              : 'Upgrade to unlock all features 🚀');

    final badgeText = isAdmin ? 'ADMIN' : (isPremium ? 'PRO' : null);

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ✅ Fixed: Row with Expanded to prevent overflow
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        displayName.isNotEmpty
                            ? 'Hi, ${displayName.split(' ').first}! 👋'
                            : 'Welcome back! 👋',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (badgeText != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          badgeText,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  roleText,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isAdmin
                            ? Icons.admin_panel_settings
                            : (isPremium ? Icons.verified : Icons.trending_up),
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAdmin
                            ? 'Administrator Access'
                            : (isPremium
                                  ? '${subscription?.productId ?? 'Premium'} Active'
                                  : 'Start your learning journey'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 60,
            height: 60,
            child: Center(
              child: Text(
                isAdmin ? '🔑' : (isPremium ? '🌟' : '📚'),
                style: const TextStyle(fontSize: 40),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 3. Stats Section
// ============================================================
class _StatsSection extends StatelessWidget {
  final int totalPapers;
  final int completedPapers;
  final int inProgressPapers;
  final double averageScore;
  final bool isPremium;
  final bool isAdmin;
  final int? totalUsers;
  final int? totalUploads;

  const _StatsSection({
    required this.totalPapers,
    required this.completedPapers,
    required this.inProgressPapers,
    required this.averageScore,
    required this.isPremium,
    required this.isAdmin,
    this.totalUsers,
    this.totalUploads,
  });

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> stats = [
      {
        'icon': Icons.description,
        'label': 'Total Papers',
        'value': totalPapers.toString(),
        'color': const Color(0xFF4F46E5),
      },
      {
        'icon': Icons.assignment,
        'label': 'Completed',
        'value': completedPapers.toString(),
        'color': const Color(0xFF059669),
      },
      {
        'icon': Icons.timer,
        'label': 'In Progress',
        'value': inProgressPapers.toString(),
        'color': const Color(0xFFD97706),
      },
      {
        'icon': Icons.star,
        'label': 'Avg Score',
        'value': '${averageScore.round()}%',
        'color': isPremium ? const Color(0xFF7C3AED) : const Color(0xFFDC2626),
      },
    ];

    if (isAdmin) {
      stats.addAll([
        {
          'icon': Icons.people,
          'label': 'Total Users',
          'value': totalUsers?.toString() ?? '--',
          'color': const Color(0xFF7C3AED),
        },
        {
          'icon': Icons.upload_file,
          'label': 'Uploads',
          'value': totalUploads?.toString() ?? '--',
          'color': const Color(0xFF059669),
        },
      ]);
    }

    return SizedBox(
      height: 140,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: stats.length,
        itemBuilder: (context, index) {
          final stat = stats[index];
          final Color color = stat['color'] as Color;
          final IconData icon = stat['icon'] as IconData;
          final String label = stat['label'] as String;
          final String value = stat['value'] as String;

          // L1: 4 cards fit the screen width exactly (no clipping).
          const visibleCards = 4;
          const spacing = 10.0;
          final cardWidth =
              (MediaQuery.of(context).size.width - 32 - spacing * (visibleCards - 1)) /
              visibleCards;
          return Container(
            width: cardWidth,
            margin: EdgeInsets.only(
              right: index == stats.length - 1 ? 0 : spacing,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  value == '--' ? '--' : value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E1B4B),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// 4. Quick Actions
// ============================================================
// ============================================================
// 4. Quick Actions
// ============================================================
class _QuickActionsSection extends StatelessWidget {
  final bool isPremium;
  final bool isAdmin;
  final bool aiEnabled;

  const _QuickActionsSection({
    required this.isPremium,
    required this.isAdmin,
    this.aiEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> actions = [
      {
        'icon': Icons.search,
        'label': 'Search',
        'color': const Color(0xFF4F46E5),
        'route': AppRoutes.examPapers,
      },
      // AI Assistant, or Bookmarks when the admin switched AI off.
      aiEnabled
          ? {
              'icon': Icons.chat_bubble,
              'label': 'AI Assistant',
              'color': const Color(0xFF7C3AED),
              'route': '/chat',
            }
          : {
              'icon': Icons.bookmark,
              'label': 'Bookmarks',
              'color': const Color(0xFF7C3AED),
              'route': AppRoutes.bookmarks,
            },
      // ✅ Book Shop Button එකතු කරන්න
      {
        'icon': Icons.shopping_bag_outlined,
        'label': 'Book Shop',
        'color': const Color(0xFF4F46E5),
        'route': AppRoutes.bookShop,
      },
    ];

    if (isAdmin) {
      actions.insert(0, {
        'icon': Icons.upload_file,
        'label': 'Upload Paper',
        'color': const Color(0xFF059669),
        'route': AppRoutes.adminUploadExamPaper,
      });
    }

    actions.add({
      'icon': Icons.subscriptions,
      'label': isAdmin ? 'Plans' : (isPremium ? 'Premium' : 'Upgrade'),
      'color': isAdmin
          ? const Color(0xFFDC2626)
          : (isPremium ? const Color(0xFF7C3AED) : const Color(0xFFD97706)),
      'route': isAdmin ? AppRoutes.adminManagePlans : AppRoutes.subscription,
    });


    return Container(
      margin: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E1B4B),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: actions.map((action) {
              final Color color = action['color'] as Color;
              final IconData icon = action['icon'] as IconData;
              final String label = action['label'] as String;
              final String? route = action['route'] as String?;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (route != null) {
                      context.push(route);
                    } else if (label == 'Upgrade') {
                      context.push(AppRoutes.subscription);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('$label coming soon!'),
                          backgroundColor: Colors.grey.shade700,
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, color: color, size: 22),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 5. Recent Papers List
// ============================================================
class _RecentPapersList extends StatelessWidget {
  final List<ExamPaperModel> papers;

  const _RecentPapersList({required this.papers});

  @override
  Widget build(BuildContext context) {
    if (papers.isEmpty) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Icon(
                Icons.description_outlined,
                size: 48,
                color: Colors.grey.shade300,
              ),
              const SizedBox(height: 8),
              Text(
                'No papers available',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final paper = papers[index];

        void openPaper() {
          // M1: open the list filtered to this paper (Start / Continue /
          // View Result and the premium lock all live on that card).
          context.push(
            Uri(
              path: AppRoutes.examPapers,
              queryParameters: {'paperId': paper.id},
            ).toString(),
          );
        }

        return GestureDetector(
          onTap: openPaper,
          child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.insert_drive_file,
                  color: Color(0xFF4F46E5),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paper.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E1B4B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${paper.subject} • ${paper.grade} • ${paper.year}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: openPaper,
                icon: const Icon(Icons.arrow_forward_ios, size: 16),
                color: Colors.grey.shade400,
              ),
            ],
          ),
          ),
        );
      }, childCount: papers.length),
    );
  }
}

// ============================================================
// 6. Categories Grid
// ============================================================
class _CategoriesGrid extends StatelessWidget {
  final bool isPremium;
  final bool isAdmin;

  const _CategoriesGrid({required this.isPremium, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    // H6: every category is shown; premium ones are locked for free users
    // and each tile opens the paper list filtered by its category.
    final List<Map<String, dynamic>> categories = [
      {
        'name': ExamCategories.pastPapers,
        'icon': '📄',
        'color': const Color(0xFF4F46E5),
      },
      {
        'name': ExamCategories.modelPapers,
        'icon': '📝',
        'color': const Color(0xFF059669),
      },
      {
        'name': ExamCategories.termTests,
        'icon': '📋',
        'color': const Color(0xFFD97706),
      },
      {
        'name': ExamCategories.practiceTests,
        'icon': '🎯',
        'color': const Color(0xFF7C3AED),
      },
      {
        'name': ExamCategories.mockExams,
        'icon': '🏆',
        'color': const Color(0xFFDC2626),
      },
    ];

    return SliverGrid(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.2,
      ),
      delegate: SliverChildBuilderDelegate((context, index) {
        final category = categories[index];
        final Color color = category['color'] as Color;
        final String name = category['name'] as String;
        final String icon = category['icon'] as String;
        final bool isPremiumCat = ExamCategories.isPremiumCategory(name);
        final bool showLock = isPremiumCat && !isPremium && !isAdmin;

        return GestureDetector(
          onTap: () {
            if (showLock) {
              context.push(AppRoutes.subscription);
            } else {
              context.push(
                Uri(
                  path: AppRoutes.examPapers,
                  queryParameters: {'category': name},
                ).toString(),
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: showLock ? Colors.grey.shade100 : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: showLock
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.grey.withValues(alpha: 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
              border: showLock ? Border.all(color: Colors.grey.shade200) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: showLock
                        ? Colors.grey.shade300
                        : color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(
                      showLock ? '🔒' : icon,
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: showLock
                        ? Colors.grey.shade600
                        : const Color(0xFF1E1B4B),
                  ),
                ),
                if (showLock)
                  Text(
                    '🔒 Premium',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  ),
              ],
            ),
          ),
        );
      }, childCount: categories.length),
    );
  }
}

// ============================================================
// 7. Premium Banner
// ============================================================
class _PremiumBanner extends StatelessWidget {
  const _PremiumBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🚀 Upgrade to Premium',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unlock all papers, analytics, and more!',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    context.push(AppRoutes.subscription);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'View Plans',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const Text('⭐', style: TextStyle(fontSize: 48)),
        ],
      ),
    );
  }
}

// ============================================================
// 8. Upload Paper Card
// ============================================================
class _UploadPaperCard extends StatelessWidget {
  const _UploadPaperCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF059669), Color(0xFF10B981)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF059669).withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          context.push(AppRoutes.adminUploadExamPaper);
        },
        borderRadius: BorderRadius.circular(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.upload_file,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Upload New Paper',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Upload exam papers with CSV files',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
          ],
        ),
      ),
    );
  }
}
