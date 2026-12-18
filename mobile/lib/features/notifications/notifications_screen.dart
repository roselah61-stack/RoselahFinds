import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../models/shopping.dart';
import '../../providers/core_providers.dart';
import '../../providers/shop_providers.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/state_views.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _icon(AppNotification n) => switch (n.type) {
        'order' => Icons.local_shipping_outlined,
        'payment' => Icons.account_balance_wallet_outlined,
        _ => Icons.campaign_outlined,
      };

  Future<void> _open(BuildContext context, WidgetRef ref, AppNotification n) async {
    if (!n.isRead) {
      ref.read(notificationServiceProvider).markRead(n.id).then((_) => ref.invalidate(notificationsProvider), onError: (_) {});
    }
    if (n.orderId != null) context.push('/orders/${n.orderId}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notificationsProvider);
    final unread = notes.value?.$2 ?? 0;
    return Scaffold(
      appBar: DetailAppBar(
        title: 'Notifications',
        trailing: unread > 0
            ? IconButton(
                tooltip: 'Mark all as read',
                icon: const Icon(Icons.done_all_rounded),
                onPressed: () async {
                  try {
                    await ref.read(notificationServiceProvider).markAllRead();
                    ref.invalidate(notificationsProvider);
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
              )
            : null,
      ),
      body: notes.when(
        loading: () => const LoadingView(label: 'Loading notifications'),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(notificationsProvider)),
        data: (data) => RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref.refresh(notificationsProvider.future).catchError((_) => (const <AppNotification>[], 0)),
          child: data.$1.isEmpty
              ? ListView(children: const [
                  EmptyState(icon: Icons.notifications_none_rounded, title: 'You\'re all caught up', message: 'Order updates and offers will appear here.'),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  itemCount: data.$1.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                  itemBuilder: (_, i) {
                    final n = data.$1[i];
                    return ListTile(
                      onTap: () => _open(context, ref, n),
                      tileColor: n.isRead ? null : AppColors.primaryContainer.withValues(alpha: 0.35),
                      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.page, vertical: Gap.xs),
                      leading: CircleAvatar(backgroundColor: AppColors.primaryContainer, child: Icon(_icon(n), color: AppColors.primary, size: 20)),
                      title: Text(n.title, style: AppText.titleSm),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n.body, style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant)),
                        const SizedBox(height: 2),
                        Text(formatDateTime(n.createdAt), style: AppText.bodySm),
                      ]),
                      trailing: n.isRead ? null : Semantics(label: 'Unread', child: const CircleAvatar(radius: 4, backgroundColor: AppColors.primary)),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
