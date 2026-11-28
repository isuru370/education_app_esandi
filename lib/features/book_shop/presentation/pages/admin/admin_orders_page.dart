import 'package:flutter/material.dart';

import '../../../data/datasources/order_remote_datasource.dart';
import '../../../data/model/order_model.dart';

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
      final orders;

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

  Future<void> _changeStatus(
    OrderModel order,
    String status,
  ) async {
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

  String _cleanError(Object error) {
    final message =
        error.toString();

    if (message.startsWith(
      'Exception: ',
    )) {
      return message.substring(11);
    }

    return message;
  }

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

  const _AdminOrderCard({
    required this.order,
    required this.onStatusChanged,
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
                      'Order ID',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _shortId(order.id),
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

          const SizedBox(height: 14),

          Row(
            children: [
              Text(
                '${order.items.length} items',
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

          const SizedBox(height: 14),

          DropdownButtonFormField<String>(
            value: order.status,
            decoration:
                const InputDecoration(
              labelText: 'Order Status',
              border:
                  OutlineInputBorder(),
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(
                value: 'pending',
                child: Text('Pending'),
              ),
              DropdownMenuItem(
                value: 'confirmed',
                child: Text('Confirmed'),
              ),
              DropdownMenuItem(
                value: 'processing',
                child: Text('Processing'),
              ),
              DropdownMenuItem(
                value: 'shipped',
                child: Text('Shipped'),
              ),
              DropdownMenuItem(
                value: 'delivered',
                child: Text('Delivered'),
              ),
              DropdownMenuItem(
                value: 'cancelled',
                child: Text('Cancelled'),
              ),
            ],
            onChanged: (value) {
              if (value == null ||
                  value == order.status) {
                return;
              }

              onStatusChanged(value);
            },
          ),
        ],
      ),
    );
  }

  String _shortId(String id) {
    if (id.length <= 12) {
      return '#$id';
    }

    return '#${id.substring(0, 12)}...';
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
            color.withOpacity(0.1),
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