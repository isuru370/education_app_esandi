import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../../core/error/error_messages.dart';
import '../../../data/datasources/cart_remote_datasource.dart';
import '../../../data/model/book_model.dart';
import '../../../data/model/cart_item_model.dart';
import 'checkout_page.dart';

class BookDetailsPage extends StatefulWidget {
  final BookModel book;

  const BookDetailsPage({super.key, required this.book});

  @override
  State<BookDetailsPage> createState() => _BookDetailsPageState();
}

class _BookDetailsPageState extends State<BookDetailsPage> {
  // ✅ Cart Remote Datasource
  final CartRemoteDatasource _cartDatasource = CartRemoteDatasource();

  int _quantity = 1;
  bool _isAddingToCart = false;

  int get _maxQuantity => widget.book.stock;

  double get _totalPrice => widget.book.price * _quantity;

  void _increaseQuantity() {
    if (_quantity >= _maxQuantity) {
      return;
    }

    setState(() {
      _quantity++;
    });
  }

  void _decreaseQuantity() {
    if (_quantity <= 1) {
      return;
    }

    setState(() {
      _quantity--;
    });
  }

  // ============================================================
  // ADD TO CART
  // ============================================================

  Future<void> _addToCart() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please login to add books to your cart.', isError: true);
      return;
    }

    if (widget.book.stock <= 0) {
      _showMessage('This book is out of stock.', isError: true);
      return;
    }

    if (_quantity > widget.book.stock) {
      _showMessage(
        'Only ${widget.book.stock} copies are available.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isAddingToCart = true;
    });

    try {
      debugPrint('🛒 ADD TO CART START');
      debugPrint('User ID: ${user.uid}');
      debugPrint('Book ID: ${widget.book.id}');
      debugPrint('Quantity: $_quantity');

      await _cartDatasource.addToCart(
        userId: user.uid,
        book: widget.book,
        quantity: _quantity,
      );

      debugPrint('✅ ADD TO CART SUCCESS');

      if (!mounted) return;

      _showMessage('Book added to cart successfully.');
    } catch (e, stackTrace) {
      debugPrint('❌ ADD TO CART ERROR: $e');
      debugPrint('Stack: $stackTrace');

      if (!mounted) return;

      _showMessage(
        friendlyErrorMessage(e, fallback: 'Could not add the book to cart.'),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAddingToCart = false;
        });
      }
    }
  }

  // ============================================================
  // BUY NOW
  // ============================================================

  /// H8: go straight to checkout with only this book (cart untouched).
  void _buyNow() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('Please login first.', isError: true);
      return;
    }
    if (widget.book.stock <= 0) {
      _showMessage('This book is out of stock.', isError: true);
      return;
    }

    final book = widget.book;
    final item = CartItemModel(
      id: book.id,
      userId: user.uid,
      bookId: book.id,
      title: book.title,
      author: book.author,
      imageUrl: book.imageUrl,
      price: book.price,
      quantity: _quantity,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutPage(directItems: [item]),
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : const Color(0xFF16A34A),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }


  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final isAvailable = book.stock > 0;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Book Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E1B4B),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E1B4B),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCover(),
            const SizedBox(height: 24),
            _buildTitleSection(),
            const SizedBox(height: 20),
            _buildBookInfo(),
            const SizedBox(height: 20),
            _buildDescription(),
            const SizedBox(height: 20),
            if (isAvailable) _buildPurchaseSection() else _buildOutOfStock(),
          ],
        ),
      ),
      // L5: buttons are always visible at the bottom.
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: _buildActionButtons(isAvailable),
        ),
      ),
    );
  }

  // ============================================================
  // COVER
  // ============================================================

  Widget _buildCover() {
    final imageUrl = widget.book.imageUrl;

    return Center(
      child: Container(
        width: 220,
        height: 290,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: imageUrl != null && imageUrl.isNotEmpty
              ? Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildPlaceholder();
                  },
                )
              : _buildPlaceholder(),
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return const Center(
      child: Icon(Icons.menu_book_outlined, size: 70, color: Colors.grey),
    );
  }

  // ============================================================
  // TITLE
  // ============================================================

  Widget _buildTitleSection() {
    final book = widget.book;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          book.title,
          style: const TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E1B4B),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'by ${book.author}',
          style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _InfoBadge(icon: Icons.subject_outlined, text: book.subject),
            const SizedBox(width: 8),
            _InfoBadge(icon: Icons.school_outlined, text: book.grade),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // BOOK INFO
  // ============================================================

  Widget _buildBookInfo() {
    final book = widget.book;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _InfoColumn(
              title: 'Price',
              value: 'Rs. ${book.price.toStringAsFixed(2)}',
              valueColor: const Color(0xFF4F46E5),
            ),
          ),
          Container(width: 1, height: 45, color: Colors.grey.shade200),
          Expanded(
            child: _InfoColumn(
              title: 'Stock',
              value: '${book.stock} Available',
              valueColor: book.stock > 0 ? const Color(0xFF16A34A) : Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DESCRIPTION
  // ============================================================

  Widget _buildDescription() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Description',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E1B4B),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.book.description.isEmpty
                ? 'No description available.'
                : widget.book.description,
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PURCHASE SECTION
  // ============================================================

  Widget _buildPurchaseSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quantity',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E1B4B),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _QuantityButton(icon: Icons.remove, onPressed: _decreaseQuantity),
              Container(
                width: 55,
                alignment: Alignment.center,
                child: Text(
                  '$_quantity',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _QuantityButton(icon: Icons.add, onPressed: _increaseQuantity),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Total',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Rs. ${_totalPrice.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4F46E5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // OUT OF STOCK
  // ============================================================

  Widget _buildOutOfStock() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.withValues(alpha: 0.15)),
      ),
      child: const Row(
        children: [
          Icon(Icons.remove_shopping_cart_outlined, color: Colors.red),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This book is currently out of stock.',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ACTION BUTTONS - UPDATED WITH LOADING STATE
  // ============================================================

  Widget _buildActionButtons(bool isAvailable) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: isAvailable && !_isAddingToCart ? _addToCart : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey.shade300,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: _isAddingToCart
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.shopping_cart_outlined),
            label: Text(
              _isAddingToCart ? 'Adding...' : 'Add to Cart',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: isAvailable && !_isAddingToCart
                ? () {
                    _buyNow();
                  }
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF4F46E5),
              side: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.shopping_bag_outlined),
            label: const Text(
              'Buy Now',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          ),
        ),
      ],
    );
  }
}

// ================================================================
// INFO BADGE
// ================================================================

class _InfoBadge extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoBadge({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF4F46E5)),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4F46E5),
            ),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// INFO COLUMN
// ================================================================

class _InfoColumn extends StatelessWidget {
  final String title;
  final String value;
  final Color valueColor;

  const _InfoColumn({
    required this.title,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

// ================================================================
// QUANTITY BUTTON
// ================================================================

class _QuantityButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _QuantityButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFF4F46E5).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: const Color(0xFF4F46E5)),
      ),
    );
  }
}
