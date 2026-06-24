import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:flutter/material.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<NotificationData>> _future = _load();
  Future<List<NotificationData>> _load() =>
      FitGuardRepository.instance.getNotifications();
  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  Future<void> _read(NotificationData item) async {
    if (item.read) return;
    try {
      await FitGuardRepository.instance.markNotificationRead(item.id);
      await _refresh();
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _readAll() async {
    try {
      await FitGuardRepository.instance.markAllNotificationsRead();
      await _refresh();
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _delete(NotificationData item) async {
    try {
      await FitGuardRepository.instance.deleteNotification(item.id);
      await _refresh();
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _clearAll() async {
    try {
      await FitGuardRepository.instance.clearNotifications();
      await _refresh();
    } catch (error) {
      _error(error);
    }
  }

  void _error(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error is ApiError ? error.message : 'Update failed.'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'read') _readAll();
            if (value == 'clear') _clearAll();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'read', child: Text('Mark all read')),
            PopupMenuItem(value: 'clear', child: Text('Clear all')),
          ],
        ),
      ],
    ),
    body: FutureBuilder<List<NotificationData>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: FilledButton(
              onPressed: _refresh,
              child: const Text('Retry'),
            ),
          );
        }
        final items = snapshot.data ?? const [];
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: items.isEmpty ? 1 : items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(40),
                  child: Text('No notifications yet.'),
                );
              }
              final item = items[index];
              return Dismissible(
                key: ValueKey(item.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: AppColors.error,
                  child: const Icon(Icons.delete_outline, color: Colors.white),
                ),
                confirmDismiss: (_) async {
                  await _delete(item);
                  return false;
                },
                child: ListTile(
                  onTap: () => _read(item),
                  tileColor: item.read
                      ? AppColors.cardBackground
                      : AppColors.primary.withValues(alpha: .16),
                  leading: Icon(
                    item.type.contains('risk')
                        ? Icons.health_and_safety
                        : Icons.notifications,
                  ),
                  title: Text(item.title),
                  subtitle: Text(item.body),
                  trailing: item.read
                      ? null
                      : const CircleAvatar(
                          radius: 4,
                          backgroundColor: AppColors.secondary,
                        ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
