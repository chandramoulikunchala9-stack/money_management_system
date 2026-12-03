import 'package:money_matters/features/multi_source/presentation/payment_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/features/accounts/presentation/screens/account_form_screen.dart';
import 'package:money_matters/features/accounts/presentation/screens/accounts_screen.dart';
import 'package:money_matters/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:money_matters/features/assistant/presentation/assistant_screen.dart';
import 'package:money_matters/features/categories/presentation/categories_screen.dart';
import 'package:money_matters/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:money_matters/features/data_management/presentation/data_screen.dart';
import 'package:money_matters/features/planning/presentation/plan_screen.dart';
import 'package:money_matters/features/settings/presentation/screens/more_screen.dart';
import 'package:money_matters/features/settings/presentation/screens/preferences_screen.dart';
import 'package:money_matters/features/settings/presentation/screens/privacy_screen.dart';
import 'package:money_matters/features/shell/presentation/app_shell.dart';
import 'package:money_matters/features/sms_intelligence/presentation/screens/sms_intelligence_screen.dart';
import 'package:money_matters/features/sms_intelligence/presentation/screens/sms_review_screen.dart';
import 'package:money_matters/features/transactions/presentation/screens/transaction_detail_screen.dart';
import 'package:money_matters/features/transactions/presentation/screens/transaction_form_screen.dart';
import 'package:money_matters/features/transactions/presentation/screens/transactions_screen.dart';
import 'package:money_matters/features/transactions/presentation/screens/transfer_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (context, state) => const TransactionsScreen(),
                routes: [
                  GoRoute(
                    path: 'transfer',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const TransferScreen(),
                  ),
                  GoRoute(
                    path: 'add',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const TransactionFormLoader(),
                  ),
                  GoRoute(
                    path: ':transactionId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => TransactionDetailScreen(
                      transactionId: state.pathParameters['transactionId']!,
                    ),
                  ),
                  GoRoute(
                    path: ':transactionId/edit',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => TransactionFormLoader(
                      transactionId: state.pathParameters['transactionId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plan',
                builder: (context, state) => const PlanScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/insights',
                builder: (context, state) => const AnalyticsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (context, state) => const MoreScreen(),
                routes: [
                  GoRoute(
                    path: 'assistant',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const AssistantScreen(),
                  ),
                  GoRoute(
                    path: 'assistant-settings',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        const AssistantSettingsScreen(),
                  ),
                  GoRoute(
                    path: 'categories',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const CategoriesScreen(),
                  ),
                  GoRoute(
                    path: 'data',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const DataScreen(),
                  ),
                  GoRoute(
                    path: 'privacy',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const PrivacyScreen(),
                  ),
                  GoRoute(
                    path: 'preferences',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const PreferencesScreen(),
                  ),
                  GoRoute(
                    path: 'accounts',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const AccountsScreen(),
                    routes: [
                      GoRoute(
                        path: 'add',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const AccountFormLoader(),
                      ),
                      GoRoute(
                        path: ':accountId/edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => AccountFormLoader(
                          accountId: state.pathParameters['accountId']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'payment-notifications',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const PaymentReviewScreen(),
                  ),
                  GoRoute(
                    path: 'sms',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const SmsIntelligenceScreen(),
                    routes: [
                      GoRoute(
                        path: 'review',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => const SmsReviewScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
