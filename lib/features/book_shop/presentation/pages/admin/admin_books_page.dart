import 'package:flutter/material.dart';

import '../../../data/datasources/book_remote_datasource.dart';
import '../../../data/model/book_model.dart';
import 'admin_add_book_page.dart';
import 'admin_edit_book_page.dart';

class AdminBooksPage extends StatefulWidget {
  const AdminBooksPage({super.key});

  @override
  State<AdminBooksPage> createState() => _AdminBooksPageState();
}

class _AdminBooksPageState extends State<AdminBooksPage> {
  final BookRemoteDatasource _datasource = BookRemoteDatasource();

  List<BookModel> _books = [];

  bool _isLoading = true;

  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  // ============================================================
  // LOAD BOOKS
  // ============================================================

  Future<void> _loadBooks() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final books = await _datasource.getAllBooks();

      if (!mounted) return;

      setState(() {
        _books = books;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Failed to load books: $e');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Failed to load books.', isError: true);
    }
  }

  // ============================================================
  // FILTER BOOKS
  // ============================================================

  List<BookModel> get _filteredBooks {
    if (_searchQuery.trim().isEmpty) {
      return _books;
    }

    final query = _searchQuery.trim().toLowerCase();

    return _books.where((book) {
      return book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query) ||
          book.subject.toLowerCase().contains(query) ||
          book.grade.toLowerCase().contains(query);
    }).toList();
  }

  // ============================================================
  // ADD BOOK
  // ============================================================

  Future<void> _openAddBook() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AdminAddBookPage()),
    );

    _loadBooks();
  }

  Future<void> _openEditBook(BookModel book) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminEditBookPage(book: book)),
    );

    if (result == true) {
      _loadBooks();
    }
  }

  // ============================================================
  // ACTIVATE / DEACTIVATE
  // ============================================================

  Future<void> _toggleBookStatus(BookModel book) async {
    try {
      if (book.isActive) {
        await _datasource.deactivateBook(book.id);
      } else {
        await _datasource.activateBook(book.id);
      }

      await _loadBooks();

      if (!mounted) return;

      _showMessage(book.isActive ? 'Book deactivated.' : 'Book activated.');
    } catch (e) {
      debugPrint('❌ Status update error: $e');

      if (!mounted) return;

      _showMessage('Failed to update book status.', isError: true);
    }
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteBook(BookModel book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Book?'),
          content: Text(
            'Are you sure you want to delete '
            '"${book.title}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _datasource.deleteBook(book.id);

      await _loadBooks();

      if (!mounted) return;

      _showMessage('Book deleted successfully.');
    } catch (e) {
      debugPrint('❌ Delete book error: $e');

      if (!mounted) return;

      _showMessage('Failed to delete book.', isError: true);
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : const Color(0xFF16A34A),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,

      appBar: AppBar(
        title: const Text(
          'Book Management',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E1B4B),
        elevation: 0,

        actions: [
          IconButton(
            onPressed: _loadBooks,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddBook,
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Book'),
      ),

      body: Column(
        children: [
          _buildSearchBar(),

          _buildSummary(),

          Expanded(child: _buildBooksList()),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH
  // ============================================================

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: TextField(
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          hintText: 'Search books...',
          // L8: grey hint so it does not look like typed text.
          hintStyle: TextStyle(color: Colors.grey.shade500),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    setState(() {
                      _searchQuery = '';
                    });
                  },
                  icon: const Icon(Icons.clear_rounded),
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SUMMARY
  // ============================================================

  Widget _buildSummary() {
    final activeCount = _books.where((book) => book.isActive).length;

    final inactiveCount = _books.where((book) => !book.isActive).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: _SummaryCard(
              icon: Icons.menu_book_rounded,
              title: 'Total',
              value: '${_books.length}',
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: _SummaryCard(
              icon: Icons.check_circle_outline,
              title: 'Active',
              value: '$activeCount',
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: _SummaryCard(
              icon: Icons.pause_circle_outline,
              title: 'Inactive',
              value: '$inactiveCount',
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOOK LIST
  // ============================================================

  Widget _buildBooksList() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF4F46E5)),
      );
    }

    final books = _filteredBooks;

    if (books.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _loadBooks,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
        itemCount: books.length,
        itemBuilder: (context, index) {
          return _BookManagementCard(
            book: books[index],
            onEdit: () => _openEditBook(books[index]),
            onToggleStatus: () => _toggleBookStatus(books[index]),
            onDelete: () => _deleteBook(books[index]),
          );
        },
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 70,
              color: Colors.grey.shade400,
            ),

            const SizedBox(height: 16),

            Text(
              _searchQuery.isNotEmpty ? 'No books found' : 'No books yet',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E1B4B),
              ),
            ),

            const SizedBox(height: 8),

            Text(
              _searchQuery.isNotEmpty
                  ? 'Try another search.'
                  : 'Add your first book to the shop.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),

            if (_searchQuery.isEmpty) ...[
              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: _openAddBook,
                icon: const Icon(Icons.add),
                label: const Text('Add Book'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ================================================================
// BOOK MANAGEMENT CARD
// ================================================================

class _BookManagementCard extends StatelessWidget {
  final BookModel book;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;

  const _BookManagementCard({
    required this.book,
    required this.onEdit,
    required this.onToggleStatus,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBookImage(),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E1B4B),
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Text(
                      '${book.subject} • ${book.grade}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        Text(
                          'Rs. ${book.price.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF4F46E5),
                          ),
                        ),

                        const SizedBox(width: 10),

                        _StatusBadge(isActive: book.isActive),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Divider(height: 1),

          const SizedBox(height: 12),

          Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 18,
                color: book.stock > 0 ? Colors.green : Colors.red,
              ),

              const SizedBox(width: 6),

              Text(
                'Stock: ${book.stock}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: book.stock > 0 ? Colors.grey.shade700 : Colors.red,
                ),
              ),

              const Spacer(),

              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'status') {
                    onToggleStatus();
                  }

                  if (value == 'edit') {
                    onEdit();
                  }

                  if (value == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (context) => [
                  // H10: the Edit item was missing, so Edit Book never opened.
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 20),
                        SizedBox(width: 10),
                        Text('Edit'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'status',
                    child: Row(
                      children: [
                        Icon(
                          book.isActive
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(book.isActive ? 'Deactivate' : 'Activate'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'delete',
                    child: const Row(
                      children: [
                        Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        SizedBox(width: 10),
                        Text('Delete', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.more_vert, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBookImage() {
    return Container(
      width: 82,
      height: 110,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: book.imageUrl != null && book.imageUrl!.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                book.imageUrl!,
                fit: BoxFit.cover,
                // L4: same placeholder as "no cover" instead of a
                // broken-image icon.
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.menu_book_outlined,
                    size: 38,
                    color: Colors.grey,
                  );
                },
              ),
            )
          : const Icon(Icons.menu_book_outlined, size: 38, color: Colors.grey),
    );
  }
}

// ================================================================
// SUMMARY CARD
// ================================================================

class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _SummaryCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF4F46E5)),

          const SizedBox(width: 8),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// STATUS BADGE
// ================================================================

class _StatusBadge extends StatelessWidget {
  final bool isActive;

  const _StatusBadge({required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? const Color(0xFF16A34A).withValues(alpha: 0.1)
            : Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isActive ? 'Active' : 'Inactive',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isActive ? const Color(0xFF16A34A) : Colors.red,
        ),
      ),
    );
  }
}
