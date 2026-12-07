import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/routes/app_routes.dart';
import '../../../data/datasources/book_remote_datasource.dart';
import '../../../data/datasources/cart_remote_datasource.dart';
import '../../../data/model/book_model.dart';
import '../../widgets/book_card.dart';
import 'book_details_page.dart';
import '../../../../../core/constants/book_subjects.dart';
import '../../../../../core/error/error_messages.dart';

class BookShopPage extends StatefulWidget {
  const BookShopPage({super.key});

  @override
  State<BookShopPage> createState() => _BookShopPageState();
}

class _BookShopPageState extends State<BookShopPage> {
  final BookRemoteDatasource _datasource = BookRemoteDatasource();

  // ✅ Cart Remote Datasource
  final CartRemoteDatasource _cartDatasource = CartRemoteDatasource();

  List<BookModel> _books = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';

  // ✅ Cart count
  int _cartCount = 0;

  // Category filter
  String _selectedCategory = 'All';
  // M3: same list the admin picks from when adding a book.
  final List<String> _categories = ['All', ...BookSubjects.all];

  @override
  void initState() {
    super.initState();
    _loadBooks();
    _loadCartCount();
  }

  // ============================================================
  // LOAD BOOKS
  // ============================================================

  Future<void> _loadBooks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final books = await _datasource.getActiveBooks();

      if (!mounted) return;

      setState(() {
        _books = books;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Failed to load shop books: $e');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = friendlyErrorMessage(e);
      });
    }
  }

  // ============================================================
  // LOAD CART COUNT - FIXED
  // ============================================================

  Future<void> _loadCartCount() async {
    final user = FirebaseAuth.instance.currentUser;

    // User not logged in - set count to 0
    if (user == null) {
      if (mounted) {
        setState(() {
          _cartCount = 0;
        });
      }
      return;
    }

    try {
      debugPrint('🔄 Loading cart count for user: ${user.uid}');

      final count = await _cartDatasource.getCartItemCount(user.uid);

      debugPrint('✅ Cart count loaded: $count');

      if (!mounted) return;

      setState(() {
        _cartCount = count;
      });
    } catch (e) {
      debugPrint('❌ Failed to load cart count: $e');
      // Don't show error to user, just keep count as 0
      if (mounted) {
        setState(() {
          _cartCount = 0;
        });
      }
    }
  }

  // ============================================================
  // FILTER
  // ============================================================

  List<BookModel> get _filteredBooks {
    final query = _searchQuery.trim().toLowerCase();

    return _books.where((book) {
      // Search filter
      final matchesSearch =
          query.isEmpty ||
          book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query) ||
          book.subject.toLowerCase().contains(query) ||
          book.grade.toLowerCase().contains(query);

      // Category filter
      final matchesCategory =
          _selectedCategory == 'All' ||
          BookSubjects.matches(book.subject, _selectedCategory);

      return matchesSearch && matchesCategory;
    }).toList();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildSearchBar(),
          _buildCategoryChips(),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  // ============================================================
  // APP BAR - UPDATED WITH CART ICON
  // ============================================================

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text(
        '📚 Book Shop',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E1B4B),
          fontSize: 20,
        ),
      ),
      centerTitle: false,
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF1E1B4B),
      elevation: 0,
      actions: [
        IconButton(
          onPressed: _loadBooks,
          icon: const Icon(Icons.refresh_rounded),
          color: const Color(0xFF4F46E5),
        ),
        // ✅ Updated Cart Icon with Badge
        IconButton(
          onPressed: () async {
            await context.push(AppRoutes.cart);
            // Cart page එකෙන් back ආවට පස්සේ count එක reload කරනවා
            _loadCartCount();
          },
          icon: _CartIcon(count: _cartCount),
        ),
        const SizedBox(width: 8),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: Colors.grey.shade200),
      ),
    );
  }

  // ============================================================
  // SEARCH BAR
  // ============================================================

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: TextField(
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
          },
          decoration: InputDecoration(
            hintText: 'Search books by title, author...',
            hintStyle: TextStyle(color: Colors.grey.shade400),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: Color(0xFF4F46E5),
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      setState(() {
                        _searchQuery = '';
                      });
                    },
                    icon: const Icon(
                      Icons.clear_rounded,
                      color: Color(0xFF4F46E5),
                    ),
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CATEGORY CHIPS
  // ============================================================

  Widget _buildCategoryChips() {
    return Container(
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = _selectedCategory == category;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              selected: isSelected,
              label: Text(
                category,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF1E1B4B),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
              backgroundColor: Colors.white,
              selectedColor: const Color(0xFF4F46E5),
              side: BorderSide(
                color: isSelected
                    ? const Color(0xFF4F46E5)
                    : Colors.grey.shade300,
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onSelected: (_) {
                setState(() {
                  _selectedCategory = category;
                });
              },
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // CONTENT
  // ============================================================

  Widget _buildContent() {
    if (_isLoading) {
      return _buildLoadingState();
    }

    if (_error != null) {
      return _buildError();
    }

    final books = _filteredBooks;

    if (books.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _loadBooks,
      color: const Color(0xFF4F46E5),
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.68,
        ),
        itemCount: books.length,
        itemBuilder: (context, index) {
          final book = books[index];
          return BookCard(
            book: book,
            onTap: () {
              _openBookDetails(book);
            },
          );
        },
      ),
    );
  }

  // ============================================================
  // LOADING STATE
  // ============================================================

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(
            color: Color(0xFF4F46E5),
            strokeWidth: 3,
          ),
          const SizedBox(height: 16),
          Text(
            'Loading books...',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // OPEN BOOK DETAILS
  // ============================================================

  void _openBookDetails(BookModel book) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BookDetailsPage(book: book)),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 60,
                color: Colors.red.shade400,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Oops! Something went wrong',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E1B4B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'We couldn\'t load the books.\nPlease check your connection.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadBooks,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text(
                'Try Again',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    final isSearching = _searchQuery.trim().isNotEmpty;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isSearching
                    ? Icons.search_off_rounded
                    : Icons.menu_book_outlined,
                size: 64,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isSearching ? 'No books found' : 'No books available',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E1B4B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'Try adjusting your search or filters.'
                  : 'Check back later for new books.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            if (isSearching) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  setState(() {
                    _searchQuery = '';
                    _selectedCategory = 'All';
                  });
                },
                child: const Text(
                  'Clear filters',
                  style: TextStyle(
                    color: Color(0xFF4F46E5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ================================================================
// CART ICON WITH BADGE
// ================================================================

class _CartIcon extends StatelessWidget {
  final int count;

  const _CartIcon({required this.count});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Icon(Icons.shopping_cart_outlined, size: 26),
        if (count > 0)
          Positioned(
            right: -7,
            top: -7,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
