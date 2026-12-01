import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:money_matters/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:money_matters/features/shell/presentation/app_shell.dart';
import 'package:money_matters/features/shell/presentation/feature_placeholder_screen.dart';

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
                builder: (context, state) => const FeaturePlaceholderScreen(
                  title: 'Transactions',
                  description:
                      'Search, review, and manage every debit and credit.',
                  icon: Icons.receipt_long_outlined,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plan',
                builder: (context, state) => const FeaturePlaceholderScreen(
                  title: 'Plan',
                  description:
                      'Budgets, recurring payments, and goals live here.',
                  icon: Icons.track_changes_outlined,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/insights',
                builder: (context, state) => const FeaturePlaceholderScreen(
                  title: 'Insights',
                  description:
                      'Explore cash flow, categories, and financial trends.',
                  icon: Icons.insights_outlined,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (context, state) => const FeaturePlaceholderScreen(
                  title: 'More',
                  description:
                      'Accounts, automation, privacy, backups, and settings.',
                  icon: Icons.widgets_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
