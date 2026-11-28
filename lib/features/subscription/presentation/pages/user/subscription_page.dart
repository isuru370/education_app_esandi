import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../bloc/subscription/subscription_bloc.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  @override
  void initState() {
    super.initState();
    // Load subscriptions and user status on page load
    context.read<SubscriptionBloc>().add(LoadSubscriptions());
    context.read<SubscriptionBloc>().add(LoadUserSubscription());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        centerTitle: true,
        title: const Text(
          "Rank Rise Premium",
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        actions: [
          // ✅ Add refresh button
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<SubscriptionBloc>().add(CheckSubscriptionStatus());
            },
            tooltip: 'Check Subscription Status',
          ),
        ],
      ),
      body: BlocConsumer<SubscriptionBloc, SubscriptionState>(
        listener: (context, state) {
          // ✅ Handle purchase success
          if (state is SubscriptionPurchaseSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );

            // ✅ Reload user subscription after purchase
            Future.delayed(const Duration(milliseconds: 500), () {
              context.read<SubscriptionBloc>().add(LoadUserSubscription());
            });
          }

          // ✅ Handle verification in progress
          if (state is SubscriptionVerifying) {
            // Show verification status in a persistent snackbar
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Row(
                  children: [
                    SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 12),
                    Text('Verifying your purchase...'),
                  ],
                ),
                backgroundColor: Colors.blue,
                duration: Duration(seconds: 30), // Keep showing until done
              ),
            );
          }

          // ✅ Handle subscription loaded
          if (state is SubscriptionUserLoaded) {
            // Show active subscription status
            if (state.subscription.isAutoRenewing) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '✅ Premium Active! Expires: ${_formatDate(state.subscription.expiryDate)}',
                  ),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
          }

          // ✅ Handle failure
          if (state is SubscriptionFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        },
        builder: (context, state) {
          // ✅ Show loading state
          if (state is SubscriptionLoading) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading subscriptions...'),
                ],
              ),
            );
          }

          // ✅ Show verifying state
          if (state is SubscriptionVerifying) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Colors.blue),
                  const SizedBox(height: 16),
                  const Text(
                    'Verifying your subscription...',
                    style: TextStyle(fontSize: 16, color: Colors.blue),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This may take a few seconds',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          // ✅ Show user subscription status
          if (state is SubscriptionUserLoaded) {
            return _buildSubscriptionList(context, state);
          }

          // ✅ Show no subscription state
          if (state is SubscriptionNoSubscription) {
            return _buildSubscriptionList(context, state);
          }

          // ✅ Show loaded subscriptions
          if (state is SubscriptionLoaded) {
            return _buildSubscriptionList(context, state);
          }

          // ✅ Show failure state
          if (state is SubscriptionFailure) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                  const SizedBox(height: 16),
                  Text(
                    'Error: ${state.message}',
                    style: const TextStyle(fontSize: 16, color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () {
                      context.read<SubscriptionBloc>().add(LoadSubscriptions());
                      context.read<SubscriptionBloc>().add(
                        LoadUserSubscription(),
                      );
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          // ✅ Initial state
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.shopping_cart_outlined,
                  size: 64,
                  color: Colors.grey,
                ),
                SizedBox(height: 16),
                Text(
                  'No subscription data available',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                SizedBox(height: 8),
                Text(
                  'Pull down to refresh',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ✅ Build subscription list with user status
  Widget _buildSubscriptionList(BuildContext context, dynamic state) {
    List<ProductDetails> products = [];
    bool isPremium = false;
    String? expiryDate;
    bool isAutoRenewing = false;

    // Extract data from state
    if (state is SubscriptionLoaded) {
      products = state.products;
    } else if (state is SubscriptionUserLoaded) {
      isPremium = state.subscription.isAutoRenewing;
      expiryDate = state.subscription.expiryDate?.toIso8601String();
      isAutoRenewing = state.subscription.isAutoRenewing;
      // Get products from context
      final blocState = context.read<SubscriptionBloc>().state;
      if (blocState is SubscriptionLoaded) {
        products = blocState.products;
      }
    } else if (state is SubscriptionNoSubscription) {
      final blocState = context.read<SubscriptionBloc>().state;
      if (blocState is SubscriptionLoaded) {
        products = blocState.products;
      }
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // ✅ User status header
        if (isPremium)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified, color: Colors.green, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '✨ Premium Active',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      if (expiryDate != null)
                        Text(
                          'Expires: ${_formatDate(DateTime.tryParse(expiryDate))}',
                          style: const TextStyle(color: Colors.green),
                        ),
                      if (isAutoRenewing)
                        const Text(
                          '🔄 Auto-renewing',
                          style: TextStyle(fontSize: 12, color: Colors.green),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 20),

        const Text(
          "Upgrade to Premium",
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 10),

        const Text(
          "Unlock all premium learning features.",
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),

        const SizedBox(height: 30),

        // ✅ Show subscription cards
        if (products.isNotEmpty)
          ...products.map(
            (product) => _subscriptionCard(product, isPremium: isPremium),
          )
        else
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Text(
                'No subscription plans available',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
          ),

        const SizedBox(height: 25),

        // ✅ Restore purchases button
        OutlinedButton.icon(
          onPressed: isPremium
              ? null
              : () {
                  context.read<SubscriptionBloc>().add(RestorePurchases());
                },
          icon: const Icon(Icons.restore),
          label: Text(isPremium ? 'Already Premium' : 'Restore Purchases'),
        ),

        const SizedBox(height: 16),

        // ✅ Check status button
        TextButton.icon(
          onPressed: () {
            context.read<SubscriptionBloc>().add(CheckSubscriptionStatus());
          },
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('Check Subscription Status'),
          style: TextButton.styleFrom(foregroundColor: Colors.grey),
        ),
      ],
    );
  }

  Widget _subscriptionCard(ProductDetails product, {bool isPremium = false}) {
    return Card(
      elevation: 5,
      margin: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // ✅ Show active badge if premium
            if (isPremium)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green),
                ),
                child: const Text(
                  '✓ ACTIVE',
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),

            const SizedBox(height: 10),

            Text(
              product.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            Text(
              product.description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),

            const SizedBox(height: 25),

            Text(
              product.price,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isPremium
                    ? null
                    : () {
                        context.read<SubscriptionBloc>().add(
                          BuySubscription(product),
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isPremium ? Colors.grey : Colors.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isPremium ? 'Already Subscribed' : 'Subscribe Now',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ✅ Helper method to format date
  String _formatDate(DateTime? date) {
    if (date == null) return 'N/A';
    final now = DateTime.now();
    final difference = date.difference(now);

    if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} left';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} left';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} left';
    } else {
      return 'Expires today';
    }
  }
}
