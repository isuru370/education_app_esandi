import 'package:flutter/material.dart';

import '../../../data/datasources/order_remote_datasource.dart';
import '../../../data/model/order_model.dart';
import '../../../../../core/error/error_messages.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({
    super.key,
  });

  @override
  State<AdminOrdersPage> createState() =>
      _AdminOrdersPageState();
}

class _AdminOrdersPageState
    extends State<AdminOrdersPage> {
  final OrderRemoteDatasource _datasource =
      OrderRemoteDatasource();

  List<OrderModel> _orders = [];

  bool _isLoading = true;
  String _selectedStatus = 'all';

  final List<String> _statuses = [
    'all',
    'pending',
    'confirmed',
    'processing',
    'shipped',
    'delivered',
    'cancelled',
  ];

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  // ============================================================
  // LOAD ORDERS
  // ============================================================

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final List<OrderModel> orders;

      if (_selectedStatus == 'all') {
        orders =
            await _datasource.getAllOrders();
      } else {
        orders =
            await _datasource.getOrdersByStatus(
          _selectedStatus,
        );
      }

      if (!mounted) return;

      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        '❌ Admin orders error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        'Failed to load orders.',
        isError: true,
      );
    }
  }

  // ============================================================
  // CHANGE STATUS
  // ============================================================

  /// N3: admin confirms the money was received.
  Future<void> _markPaid(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark payment as received?'),
        content: Text(
          'Order ${order.displayNumber} – Rs. ${order.total.toStringAsFixed(2)} '
          '(${order.paymentMethodLabel}).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Mark as paid'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _datasource.updatePaymentStatus(
        orderId: order.id,
        paymentStatus: 'paid',
      );
      _showMessage('Payment marked as received');
      _loadOrders();
    } catch (e) {
      _showMessage(_cleanError(e), isError: true);
    }
  }

  Future<void> _changeStatus(
    OrderModel order,
    String status,
  ) async {
    // M5: confirm before changing (cancel / delivered can't be undone).
    final isFinal = status == 'cancelled' || status == 'delivered';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Mark order as "${status[0].toUpperCase()}${status.substring(1)}"?'),
        content: Text(
          'Order ${order.displayNumber} – ${order.customerName}.'
          '${isFinal ? '\nThis cannot be changed later.' : ''}'
          '${status == 'cancelled' ? '\nThe books will be added back to stock.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      // Rebuild so the dropdown shows the real status again.
      if (mounted) setState(() {});
      return;
    }

    try {
      await _datasource.updateOrderStatus(
        orderId: order.id,
        status: status,
      );

      if (!mounted) return;

      _showMessage(
        'Order status updated.',
      );

      await _loadOrders();
    } catch (e) {
      _showMessage(
        _cleanError(e),
        isError: true,
      );
    }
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
          'Orders',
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
        actions: [
          IconButton(
            onPressed: _loadOrders,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
        ],
      ),

      body: Column(
        children: [
          _buildStatusFilter(),

          Expanded(
            child: _buildOrders(),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STATUS FILTER
  // ============================================================

  Widget _buildStatusFilter() {
    return Container(
      height: 55,
      color: Colors.white,
      child: ListView.builder(
        scrollDirection:
            Axis.horizontal,
        padding:
            const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 9,
        ),
        itemCount: _statuses.length,
        itemBuilder: (context, index) {
          final status =
              _statuses[index];

          final selected =
              status == _selectedStatus;

          return Padding(
            padding:
                const EdgeInsets.only(
              right: 8,
            ),
            child: ChoiceChip(
              label: Text(
                _formatStatus(status),
              ),
              selected: selected,
              onSelected: (_) {
                setState(() {
                  _selectedStatus = status;
                });

                _loadOrders();
              },
              selectedColor:
                  const Color(0xFF4F46E5),
              labelStyle: TextStyle(
                color: selected
                    ? Colors.white
                    : Colors.black87,
                fontWeight:
                    FontWeight.w600,
              ),
              backgroundColor:
                  Colors.grey.shade100,
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // ORDERS
  // ============================================================

  Widget _buildOrders() {
    if (_isLoading) {
      return const Center(
        child:
            CircularProgressIndicator(
          color: Color(0xFF4F46E5),
        ),
      );
    }

    if (_orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 65,
              color:
                  Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            const Text(
              'No orders found',
              style: TextStyle(
                fontSize: 18,
                fontWeight:
                    FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.builder(
        padding:
            const EdgeInsets.all(16),
        itemCount: _orders.length,
        itemBuilder: (context, index) {
          return _AdminOrderCard(
            order: _orders[index],
            onMarkPaid: () => _markPaid(_orders[index]),
            onStatusChanged:
                (status) {
              _changeStatus(
                _orders[index],
                status,
              );
            },
          );
        },
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String _formatStatus(String status) {
    if (status == 'all') {
      return 'All';
    }

    return status[0].toUpperCase() +
        status.substring(1);
  }

  String _cleanError(Object error) => friendlyErrorMessage(error);

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Colors.red
            : const Color(
                0xFF16A34A,
              ),
      ),
    );
  }
}

// ================================================================
// ADMIN ORDER CARD
// ================================================================

class _AdminOrderCard
    extends StatelessWidget {
  final OrderModel order;

  final ValueChanged<String>
      onStatusChanged;

  final VoidCallback onMarkPaid;

  const _AdminOrderCard({
    required this.order,
    required this.onStatusChanged,
    required this.onMarkPaid,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin:
          const EdgeInsets.only(
        bottom: 12,
      ),
      padding:
          const EdgeInsets.all(16),
      decoration:
          BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Order',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      order.displayNumber,
                      style:
                          const TextStyle(
                        fontWeight:
                            FontWeight.bold,
                        color: Color(
                          0xFF1E1B4B,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              _StatusBadge(
                status: order.status,
              ),
            ],
          ),

          const SizedBox(height: 14),

          Text(
            order.customerName,
            style: const TextStyle(
              fontSize: 15,
              fontWeight:
                  FontWeight.w600,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            order.customerPhone,
            style: TextStyle(
              fontSize: 12,
              color:
                  Colors.grey.shade600,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            order.deliveryAddress,
            maxLines: 2,
            overflow:
                TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color:
                  Colors.grey.shade700,
            ),
          ),

          const SizedBox(height: 12),

          // M5: show which books were ordered.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: order.items
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.quantity} × ${item.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            'Rs. ${item.totalPrice.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Payment: ${order.paymentMethodLabel} • '
            '${order.paymentStatus.isEmpty ? 'Pending' : order.paymentStatus[0].toUpperCase() + order.paymentStatus.substring(1)}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Text(
                order.items.length == 1
                    ? '1 item'
                    : '${order.items.length} items',
                style: TextStyle(
                  fontSize: 12,
                  color:
                      Colors.grey.shade600,
                ),
              ),

              const Spacer(),

              Text(
                'Rs. ${order.total.toStringAsFixed(2)}',
                style:
                    const TextStyle(
                  fontSize: 16,
                  fontWeight:
                      FontWeight.bold,
                  color:
                      Color(0xFF4F46E5),
                ),
              ),
            ],
          ),

          // N3: payment can be marked as received.
          if (order.paymentStatus != 'paid' && order.status != 'cancelled')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onMarkPaid,
                icon: const Icon(Icons.price_check, size: 18),
                label: const Text('Mark payment as received'),
              ),
            ),

          const SizedBox(height: 14),

          // M5: only the allowed next statuses can be chosen.
          Builder(
            builder: (context) {
              final options = [
                order.status,
                ...OrderRemoteDatasource.nextStatuses(order.status),
              ];
              final isFinal = options.length == 1;
              return DropdownButtonFormField<String>(
                // New key each build, so a cancelled change snaps back to the real status.
                key: UniqueKey(),
                initialValue: order.status,
                decoration: InputDecoration(
                  labelText: 'Order Status',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  helperText: isFinal ? 'Final status' : null,
                ),
                items: options
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(
                          value[0].toUpperCase() + value.substring(1),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: isFinal
                    ? null
                    : (value) {
                        if (value == null || value == order.status) {
                          return;
                        }
                        onStatusChanged(value);
                      },
              );
            },
          ),
        ],
      ),
    );
  }

}

// ================================================================
// STATUS BADGE
// ================================================================

class _StatusBadge
    extends StatelessWidget {
  final String status;

  const _StatusBadge({
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        _getColor(status);

    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration:
          BoxDecoration(
        color:
            color.withValues(alpha: 0.1),
        borderRadius:
            BorderRadius.circular(8),
      ),
      child: Text(
        _format(status),
        style: TextStyle(
          fontSize: 10,
          fontWeight:
              FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Color _getColor(String status) {
    switch (status) {
      case 'confirmed':
        return Colors.blue;

      case 'processing':
        return Colors.orange;

      case 'shipped':
        return Colors.indigo;

      case 'delivered':
        return Colors.green;

      case 'cancelled':
        return Colors.red;

      case 'pending':
      default:
        return Colors.amber.shade800;
    }
  }

  String _format(String status) {
    if (status.isEmpty) {
      return 'Pending';
    }

    return status[0].toUpperCase() +
        status.substring(1);
  }
}