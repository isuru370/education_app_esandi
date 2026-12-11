import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/error/error_messages.dart';
import '../../../../../core/routes/app_routes.dart';
import '../../../../../core/services/auth_session.dart';
import '../../../../../core/services/payment_settings.dart';

import '../../../data/datasources/cart_remote_datasource.dart';
import '../../../data/datasources/order_remote_datasource.dart';
import '../../../data/model/cart_item_model.dart';
import '../../../data/model/order_model.dart';

class CheckoutPage extends StatefulWidget {
  /// H8 "Buy Now": order exactly these items without using the cart.
  /// When null, the user's cart is ordered.
  final List<CartItemModel>? directItems;

  const CheckoutPage({super.key, this.directItems});

  @override
  State<CheckoutPage> createState() =>
      _CheckoutPageState();
}

class _CheckoutPageState
    extends State<CheckoutPage> {
  final CartRemoteDatasource _cartDatasource =
      CartRemoteDatasource();

  final OrderRemoteDatasource _orderDatasource =
      OrderRemoteDatasource();

  final _formKey = GlobalKey<FormState>();

  final _nameController =
      TextEditingController();

  final _phoneController =
      TextEditingController();

  final _addressController =
      TextEditingController();

  List<CartItemModel> _items = [];

  bool _isLoading = true;
  bool _isPlacingOrder = false;

  /// H9: chosen payment method ('cod' or 'bank_transfer').
  String _paymentMethod = 'cod';

  // Change this later according to your delivery policy.
  final double _deliveryFee = 300;

  double get _subtotal {
    return _items.fold(
      0,
      (sum, item) => sum + item.totalPrice,
    );
  }

  double get _total {
    return _subtotal + _deliveryFee;
  }

  @override
  void initState() {
    super.initState();
    // L6: pre-fill delivery details from the profile.
    final profile = AuthSession.instance.user;
    _nameController.text = profile?.fullName ?? '';
    _phoneController.text = profile?.phoneNumber ?? '';
    _loadCart();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();

    super.dispose();
  }

  // ============================================================
  // LOAD CART
  // ============================================================

  Future<void> _loadCart() async {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      return;
    }

    try {
      final items = widget.directItems ??
          await _cartDatasource.getCart(
            user.uid,
          );

      if (!mounted) return;

      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        '❌ Checkout cart loading error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Failed to load cart.',
        isError: true,
      );
    }
  }

  // ============================================================
  // PLACE ORDER
  // ============================================================

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_items.isEmpty) {
      _showMessage(
        'Your cart is empty.',
        isError: true,
      );
      return;
    }

    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage(
        'Please login first.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isPlacingOrder = true;
    });

    try {
      debugPrint('🛍️ PLACE ORDER START');
      debugPrint(
        'User ID: ${user.uid}',
      );

      final order =
          await _orderDatasource.createOrder(
        userId: user.uid,
        customerName:
            _nameController.text.trim(),
        customerPhone:
            _phoneController.text.trim(),
        deliveryAddress:
            _addressController.text.trim(),
        deliveryFee: _deliveryFee,
        paymentMethod: _paymentMethod,
        directItems: widget.directItems,
      );

      debugPrint(
        '✅ ORDER CREATED: ${order.id}',
      );

      if (!mounted) return;

      await _showOrderSuccess(
        order,
      );
    } catch (e, stackTrace) {
      debugPrint(
        '❌ PLACE ORDER ERROR: $e',
      );

      debugPrint(
        'Stack: $stackTrace',
      );

      if (!mounted) return;

      _showMessage(
        friendlyErrorMessage(
          e,
          fallback: 'Could not place your order. Please try again.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPlacingOrder = false;
        });
      }
    }
  }

  // ============================================================
  // SUCCESS
  // ============================================================

  Future<void> _showOrderSuccess(
    OrderModel order,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(18),
          ),
          // Scrollable so the bank details fit on small screens.
          scrollable: true,
          content: Column(
            mainAxisSize:
                MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF16A34A,
                  ).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 42,
                  color: Color(
                    0xFF16A34A,
                  ),
                ),
              ),

              const SizedBox(height: 18),

              const Text(
                'Order Placed!',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight:
                      FontWeight.bold,
                  color:
                      Color(0xFF1E1B4B),
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Your order has been successfully placed.',
                textAlign:
                    TextAlign.center,
                style: TextStyle(
                  color:
                      Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Order number',
                style: TextStyle(
                  fontSize: 12,
                  color:
                      Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 3),

              Text(
                order.displayNumber,
                textAlign:
                    TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Rs. ${order.total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight:
                      FontWeight.bold,
                  color:
                      Color(0xFF4F46E5),
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Payment: ${order.paymentMethodLabel}',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),

              if (order.paymentMethod == 'bank_transfer') ...[
                const SizedBox(height: 10),
                // N3: show where to pay.
                BankDetailsCard(orderNumber: order.displayNumber),
                const SizedBox(height: 6),
                Text(
                  'We will confirm your order after the payment is '
                  'received. You can see these details again in My Orders.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(
                      context,
                    ).pop();
                  },
                  style:
                      ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(
                      0xFF4F46E5,
                    ),
                    foregroundColor:
                        Colors.white,
                  ),
                  child: const Text(
                    'View My Orders',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted) return;

    // L6: go to My Orders (not back to an empty cart). Back from there
    // returns to the dashboard.
    final router = GoRouter.of(context);
    router.go(AppRoutes.dashboard);
    router.push(AppRoutes.orderHistory);
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Colors.grey.shade50,

      appBar: AppBar(
        title: const Text(
          'Checkout',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E1B4B),
          ),
        ),
        centerTitle: true,
        backgroundColor:
            Colors.white,
        foregroundColor:
            const Color(0xFF1E1B4B),
        elevation: 0,
      ),

      body: _isLoading
          ? const Center(
              child:
                  CircularProgressIndicator(
                color:
                    Color(0xFF4F46E5),
              ),
            )
          : _items.isEmpty
              ? _buildEmptyCart()
              : _buildCheckout(),
    );
  }

  // ============================================================
  // CHECKOUT BODY
  // ============================================================

  Widget _buildCheckout() {
    return Form(
      key: _formKey,
      // N7: errors clear while the user types.
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: SingleChildScrollView(
        padding:
            const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          30,
        ),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            _buildSectionTitle(
              'Delivery Information',
            ),

            const SizedBox(height: 12),

            _buildCustomerForm(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Your Order',
            ),

            const SizedBox(height: 12),

            _buildOrderItems(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Payment Method',
            ),

            const SizedBox(height: 12),

            _buildPaymentMethods(),

            const SizedBox(height: 24),

            _buildPriceSummary(),

            const SizedBox(height: 20),

            _buildPlaceOrderButton(),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(
    String title,
  ) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Color(0xFF1E1B4B),
      ),
    );
  }

  // ============================================================
  // CUSTOMER FORM
  // ============================================================

  Widget _buildCustomerForm() {
    return Container(
      padding:
          const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          TextFormField(
            controller:
                _nameController,
            textInputAction:
                TextInputAction.next,
            decoration:
                _inputDecoration(
              label: 'Full Name',
              icon: Icons.person_outline,
            ),
            validator: (value) {
              if (value == null ||
                  value.trim().isEmpty) {
                return 'Please enter your name.';
              }

              return null;
            },
          ),

          const SizedBox(height: 14),

          TextFormField(
            controller:
                _phoneController,
            keyboardType:
                TextInputType.phone,
            textInputAction:
                TextInputAction.next,
            decoration:
                _inputDecoration(
              label: 'Phone Number',
              icon: Icons.phone_outlined,
            ),
            validator: (value) {
              if (value == null ||
                  value.trim().isEmpty) {
                return 'Please enter your phone number.';
              }

              if (value.trim().length <
                  9) {
                return 'Enter a valid phone number.';
              }

              return null;
            },
          ),

          const SizedBox(height: 14),

          TextFormField(
            controller:
                _addressController,
            maxLines: 3,
            textInputAction:
                TextInputAction.done,
            decoration:
                _inputDecoration(
              label: 'Delivery Address',
              icon:
                  Icons.location_on_outlined,
            ),
            validator: (value) {
              if (value == null ||
                  value.trim().isEmpty) {
                return 'Please enter your delivery address.';
              }

              return null;
            },
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor:
          Colors.grey.shade50,
      border: OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Colors.grey.shade200,
        ),
      ),
      enabledBorder:
          OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Colors.grey.shade200,
        ),
      ),
      focusedBorder:
          OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(12),
        borderSide:
            const BorderSide(
          color:
              Color(0xFF4F46E5),
        ),
      ),
    );
  }

  // ============================================================
  // ORDER ITEMS
  // ============================================================

  Widget _buildOrderItems() {
    return Container(
      padding:
          const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(16),
      ),
      child: Column(
        children: _items.map((item) {
          return Padding(
            padding:
                const EdgeInsets.only(
              bottom: 12,
            ),
            child: Row(
              children: [
                _buildItemImage(item),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style:
                            const TextStyle(
                          fontWeight:
                              FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        'Qty: ${item.quantity}',
                        style:
                            TextStyle(
                          fontSize: 12,
                          color: Colors
                              .grey
                              .shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                Text(
                  'Rs. ${item.totalPrice.toStringAsFixed(2)}',
                  style:
                      const TextStyle(
                    fontWeight:
                        FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildItemImage(
    CartItemModel item,
  ) {
    return Container(
      width: 55,
      height: 70,
      decoration:
          BoxDecoration(
        color:
            Colors.grey.shade100,
        borderRadius:
            BorderRadius.circular(8),
      ),
      child: item.imageUrl != null &&
              item.imageUrl!.isNotEmpty
          ? ClipRRect(
              borderRadius:
                  BorderRadius.circular(8),
              child: Image.network(
                item.imageUrl!,
                fit: BoxFit.cover,
                errorBuilder:
                    (
                  context,
                  error,
                  stackTrace,
                ) {
                  return const Icon(
                    Icons
                        .menu_book_outlined,
                    color: Colors.grey,
                  );
                },
              ),
            )
          : const Icon(
              Icons.menu_book_outlined,
              color: Colors.grey,
            ),
    );
  }

  // ============================================================
  // PRICE SUMMARY
  // ============================================================

  // ============================================================
  // PAYMENT METHOD (H9)
  // ============================================================

  Widget _buildPaymentMethods() {
    Widget option({
      required String value,
      required String title,
      required String subtitle,
      required IconData icon,
    }) {
      final selected = _paymentMethod == value;
      return InkWell(
        onTap: () => setState(() => _paymentMethod = value),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? const Color(0xFF4F46E5)
                  : Colors.grey.shade200,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF4F46E5)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected
                    ? const Color(0xFF4F46E5)
                    : Colors.grey.shade400,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        option(
          value: 'cod',
          title: 'Cash on Delivery',
          subtitle: 'Pay when the books arrive',
          icon: Icons.payments_outlined,
        ),
        option(
          value: 'bank_transfer',
          title: 'Bank Transfer',
          subtitle: 'We confirm the order after the payment is received',
          icon: Icons.account_balance_outlined,
        ),
        if (_paymentMethod == 'bank_transfer') const BankDetailsCard(),
      ],
    );
  }

  Widget _buildPriceSummary() {
    return Container(
      padding:
          const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _priceRow(
            'Subtotal',
            _subtotal,
          ),

          const SizedBox(height: 10),

          _priceRow(
            'Delivery Fee',
            _deliveryFee,
          ),

          const Padding(
            padding:
                EdgeInsets.symmetric(
              vertical: 12,
            ),
            child: Divider(),
          ),

          Row(
            children: [
              const Text(
                'Total',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                'Rs. ${_total.toStringAsFixed(2)}',
                style:
                    const TextStyle(
                  fontSize: 20,
                  fontWeight:
                      FontWeight.bold,
                  color:
                      Color(0xFF4F46E5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _priceRow(
    String label,
    double amount,
  ) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color:
                Colors.grey.shade700,
          ),
        ),
        const Spacer(),
        Text(
          'Rs. ${amount.toStringAsFixed(2)}',
          style: const TextStyle(
            fontWeight:
                FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // PLACE ORDER BUTTON
  // ============================================================

  Widget _buildPlaceOrderButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed:
            _isPlacingOrder
                ? null
                : _placeOrder,
        style:
            ElevatedButton.styleFrom(
          backgroundColor:
              const Color(0xFF4F46E5),
          foregroundColor:
              Colors.white,
          disabledBackgroundColor:
              Colors.grey.shade300,
          elevation: 0,
          shape:
              RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(14),
          ),
        ),
        child: _isPlacingOrder
            ? const SizedBox(
                width: 22,
                height: 22,
                child:
                    CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Text(
                'Place Order',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
      ),
    );
  }

  // ============================================================
  // EMPTY CART
  // ============================================================

  Widget _buildEmptyCart() {
    return Center(
      child: Padding(
        padding:
            const EdgeInsets.all(30),
        child: Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Icon(
              Icons
                  .shopping_cart_outlined,
              size: 70,
              color:
                  Colors.grey.shade400,
            ),

            const SizedBox(height: 16),

            const Text(
              'Your cart is empty',
              style: TextStyle(
                fontSize: 19,
                fontWeight:
                    FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Add books to your cart before checkout.',
              textAlign:
                  TextAlign.center,
              style: TextStyle(
                color:
                    Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError
                ? Colors.red
                : const Color(
                    0xFF16A34A,
                  ),
      ),
    );
  }
}
