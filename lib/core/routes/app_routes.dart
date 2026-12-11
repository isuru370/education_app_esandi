class AppRoutes {
  AppRoutes._();

  // Auth Routes
  static const splash = '/';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const emailVerification = '/email-verification';

  // Dashboard Routes
  static const dashboard = '/dashboard';

  // Subscription Routes
  static const subscription = '/subscription';
  /// Old placeholder path – now redirects to [adminManagePlans].
  static const adminAddPlan = '/admin/add-plan';
  static const chat = '/chat';
  static const adminUploadExamPaper = '/admin/upload-exam-paper';
  static const examPapers = '/exam-papers';
  static const history = '/history';

  static const adminAddBook = '/admin/add-book';
  static const adminBooks = '/admin/books';
  static const adminOrders = '/admin/orders';

  static const bookShop = '/book-shop';

  static const cart = '/cart';

  static const orderHistory = '/order-history';

  // Account
  static const profile = '/profile';
  static const settings = '/settings';
  static const notifications = '/notifications';
  static const bookmarks = '/bookmarks';

  // Admin
  static const adminManagePlans = '/admin/plans';
  static const adminManagePapers = '/admin/papers';
  static const adminManageUsers = '/admin/users';
  static const adminPaymentSettings = '/admin/payment-settings';
  static const adminSendNotification = '/admin/notifications';
}
