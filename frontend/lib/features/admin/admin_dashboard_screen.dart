import 'dart:async';

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/admin/admin_repository.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/auth_repo.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/login_screen.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _index = 0;
  late final Future<bool> _allowed = PrefHelper.getUserRole().then(
    (role) => role == 'admin',
  );

  static const _titles = [
    'Dashboard',
    'Users',
    'Applications',
    'Exercises',
    'Mistakes',
  ];

  Future<void> _logout() async {
    await AuthRepo().logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreenDark()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _allowed,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.data != true) {
        return const Scaffold(
          body: Center(child: Text('Administrator access is required.')),
        );
      }
      final pages = [
        const _OverviewTab(),
        const _UsersTab(),
        const _ApplicationsTab(),
        const _ExercisesTab(),
        const _MistakesTab(),
      ];
      return Scaffold(
        appBar: AppBar(
          title: Text(_titles[_index]),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              onPressed: _logout,
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              label: 'Overview',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              label: 'Users',
            ),
            NavigationDestination(
              icon: Icon(Icons.badge_outlined),
              label: 'Requests',
            ),
            NavigationDestination(
              icon: Icon(Icons.fitness_center),
              label: 'Exercises',
            ),
            NavigationDestination(
              icon: Icon(Icons.healing_outlined),
              label: 'Mistakes',
            ),
          ],
        ),
      );
    },
  );
}

class _OverviewTab extends StatefulWidget {
  const _OverviewTab();
  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  late Future<Map<String, dynamic>> _future = AdminRepository.instance
      .getDashboard();
  late Future<List<Map<String, dynamic>>> _atRisk = AdminRepository.instance
      .getAtRiskUsers();

  Future<void> _refreshAll() async {
    final d = AdminRepository.instance.getDashboard();
    final r = AdminRepository.instance.getAtRiskUsers();
    setState(() {
      _future = d;
      _atRisk = r;
    });
    await Future.wait([d, r]);
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refreshAll,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const SectionHeader(
          title: 'FitGuard operations',
          subtitle: 'Live metrics returned by the administration API.',
        ),
        const SizedBox(height: 12),
        _AsyncView<Map<String, dynamic>>(
          future: _future,
          onRetry: _refreshAll,
          builder: (data) {
            final metrics = _flatMetrics(data);
            if (metrics.isEmpty) {
              return const AppCard(
                child: Text('No dashboard metrics were returned.'),
              );
            }
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.25,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: metrics.length,
              itemBuilder: (_, index) => StatCard(
                label: _label(metrics[index].key),
                value: metrics[index].value.toString(),
                icon: _metricIcon(metrics[index].key),
                color: _metricColor(index),
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        const SectionHeader(
          title: 'Injury risk alerts',
          subtitle: 'Users with elevated or high cumulative injury risk.',
        ),
        const SizedBox(height: 10),
        _AsyncView<List<Map<String, dynamic>>>(
          future: _atRisk,
          onRetry: _refreshAll,
          builder: (users) {
            if (users.isEmpty) {
              return const AppCard(
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: AppColors.success),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('No users currently at elevated risk.'),
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: users.map((u) => _AtRiskUserCard(user: u)).toList(),
            );
          },
        ),
      ],
    ),
  );
}

class _AtRiskUserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  const _AtRiskUserCard({required this.user});

  @override
  Widget build(BuildContext context) {
    final overall = _map(user['overall']);
    final band = _text(overall['band'], 'unknown');
    final score = (overall['score'] as num?)?.toInt() ?? 0;
    final trend = _text(overall['trend']);
    final name = _text(user['name'], _text(user['email'], 'Unknown user'));
    final hotRegions = (user['hotRegions'] as List?)
            ?.whereType<Map>()
            .map((r) => _text(r['region']))
            .where((r) => r.isNotEmpty)
            .toList() ??
        [];

    final color = band == 'high'
        ? AppColors.error
        : band == 'elevated'
        ? AppColors.warning
        : AppColors.info;

    final trendIcon = trend == 'up'
        ? Icons.trending_up
        : trend == 'down'
        ? Icons.trending_down
        : Icons.trending_flat;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.warning_amber_rounded, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hotRegions.isEmpty
                        ? '${band[0].toUpperCase()}${band.substring(1)} risk'
                        : hotRegions.join(', '),
                    style: TextStyle(color: color, fontSize: 12),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$score%',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Icon(trendIcon, color: color, size: 14),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();
  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _role = '';
  int _page = 1;
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() => AdminRepository.instance
      .getUsers(page: _page, search: _search.text.trim(), role: _role);

  void _reload({bool resetPage = false}) {
    if (resetPage) _page = 1;
    setState(() => _future = _load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(
                  hintText: 'Search users',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 400),
                    () => _reload(resetPage: true),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'Filter role',
              initialValue: _role,
              onSelected: (value) {
                _role = value;
                _reload(resetPage: true);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: '', child: Text('All roles')),
                PopupMenuItem(value: 'user', child: Text('Users')),
                PopupMenuItem(value: 'coach', child: Text('Coaches')),
                PopupMenuItem(value: 'admin', child: Text('Admins')),
              ],
              icon: const Icon(Icons.filter_list),
            ),
          ],
        ),
      ),
      Expanded(
        child: _AsyncView<List<Map<String, dynamic>>>(
          future: _future,
          onRetry: _reload,
          builder: (users) => users.isEmpty
              ? const Center(child: Text('No users found.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                  itemCount: users.length + 1,
                  itemBuilder: (context, index) {
                    if (index == users.length) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Previous page',
                            onPressed: _page > 1
                                ? () {
                                    _page--;
                                    _reload();
                                  }
                                : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text('Page $_page'),
                          IconButton(
                            tooltip: 'Next page',
                            onPressed: users.length == 20
                                ? () {
                                    _page++;
                                    _reload();
                                  }
                                : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _UserCard(user: users[index], onChanged: _reload),
                    );
                  },
                ),
        ),
      ),
    ],
  );
}

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onChanged;
  const _UserCard({required this.user, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final id = _text(user['id'] ?? user['_id']);
    return AppCard(
      onTap: id.isEmpty
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => _AdminUserDetailsScreen(id: id),
              ),
            ).then((_) => onChanged()),
      child: Row(
        children: [
          CircleAvatar(child: Text(_text(user['name'], 'U')[0].toUpperCase())),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(user['name'], 'Unnamed user'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  _text(user['email']),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Chip(label: Text(_text(user['role'], 'user'))),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _AdminUserDetailsScreen extends StatefulWidget {
  final String id;
  const _AdminUserDetailsScreen({required this.id});
  @override
  State<_AdminUserDetailsScreen> createState() =>
      _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState extends State<_AdminUserDetailsScreen> {
  late Future<Map<String, dynamic>> _future = AdminRepository.instance.getUser(
    widget.id,
  );

  Future<void> _action(Future<void> Function() work, String success) async {
    try {
      await work();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(success)));
      setState(() => _future = AdminRepository.instance.getUser(widget.id));
    } catch (error) {
      if (mounted) _error(context, error, 'The account could not be updated.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('User details')),
    body: _AsyncView<Map<String, dynamic>>(
      future: _future,
      onRetry: () =>
          setState(() => _future = AdminRepository.instance.getUser(widget.id)),
      builder: (user) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(
              children: user.entries
                  .where((entry) => entry.value is! Map && entry.value is! List)
                  .take(14)
                  .map(
                    (entry) => ProfileInfoRow(
                      label: _label(entry.key),
                      value: _text(entry.value, '-'),
                      icon: Icons.person_outline,
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: ['user', 'coach', 'admin'].contains(user['role'])
                ? user['role'].toString()
                : 'user',
            decoration: const InputDecoration(labelText: 'Role'),
            items: const [
              DropdownMenuItem(value: 'user', child: Text('User')),
              DropdownMenuItem(value: 'coach', child: Text('Coach')),
              DropdownMenuItem(value: 'admin', child: Text('Admin')),
            ],
            onChanged: (role) {
              if (role != null) {
                _action(
                  () =>
                      AdminRepository.instance.updateUserRole(widget.id, role),
                  'Role updated.',
                );
              }
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _action(
              () => AdminRepository.instance.updateUserStatus(
                widget.id,
                user['disabled'] != true,
              ),
              user['disabled'] == true
                  ? 'Account enabled.'
                  : 'Account disabled.',
            ),
            icon: Icon(
              user['disabled'] == true ? Icons.lock_open : Icons.block,
            ),
            label: Text(
              user['disabled'] == true ? 'Enable account' : 'Disable account',
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Delete account?'),
                  content: const Text('This action cannot be undone.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              try {
                await AdminRepository.instance.deleteUser(widget.id);
                if (context.mounted) Navigator.pop(context);
              } catch (error) {
                if (context.mounted) {
                  _error(context, error, 'The account could not be deleted.');
                }
              }
            },
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            label: const Text(
              'Delete account',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ApplicationsTab extends StatefulWidget {
  const _ApplicationsTab();
  @override
  State<_ApplicationsTab> createState() => _ApplicationsTabState();
}

class _ApplicationsTabState extends State<_ApplicationsTab> {
  late Future<List<Map<String, dynamic>>> _future = AdminRepository.instance
      .getCoachApplications();

  void _reload() =>
      setState(() => _future = AdminRepository.instance.getCoachApplications());

  Future<void> _decide(Map<String, dynamic> item, String decision) async {
    final id = _text(item['id'] ?? item['_id']);
    if (id.isEmpty) return;
    try {
      await AdminRepository.instance.decideCoachApplication(
        id: id,
        decision: decision,
      );
      _reload();
    } catch (error) {
      if (mounted) _error(context, error, 'Could not update this application.');
    }
  }

  @override
  Widget build(BuildContext context) => _AsyncView<List<Map<String, dynamic>>>(
    future: _future,
    onRetry: _reload,
    builder: (items) => items.isEmpty
        ? const Center(child: Text('No coach applications.'))
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final user = _map(item['user']);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _text(item['name'] ?? user['name'], 'Coach applicant'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 5),
                      Text(_text(item['bio'], 'No bio provided.')),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _decide(item, 'rejected'),
                              child: const Text('Reject'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: () => _decide(item, 'approved'),
                              child: const Text('Approve'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
  );
}

class _ExercisesTab extends StatefulWidget {
  const _ExercisesTab();
  @override
  State<_ExercisesTab> createState() => _ExercisesTabState();
}

class _ExercisesTabState extends State<_ExercisesTab> {
  final Set<String> _updatingIds = <String>{};
  List<Map<String, dynamic>> _items = <Map<String, dynamic>>[];
  late Future<List<Map<String, dynamic>>> _future = _initialLoad();

  Future<List<Map<String, dynamic>>> _initialLoad() async {
    final items = await AdminRepository.instance.getExercises();
    _items = items;
    return items;
  }

  Future<void> _reload({bool preserveCurrent = false}) async {
    final next = AdminRepository.instance.getExercises();
    if (!preserveCurrent) setState(() => _future = next);
    final items = await next;
    if (!mounted) return;
    setState(() {
      _items = items;
      _future = Future.value(items);
    });
  }

  Future<void> _createExercise() async {
    final existingKeys = _items
        .map((item) => AdminExerciseDraft.normalizeKey(_text(item['trackedKey'])))
        .where((key) => key.isNotEmpty)
        .toSet();
    final created = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExerciseForm(
        existingTrackedKeys: existingKeys,
        onSubmit: AdminRepository.instance.createExercise,
      ),
    );
    if (created == null || !mounted) return;

    FitGuardRepository.instance.invalidateExerciseCache();
    setState(() {
      _items = [..._items, created];
      _future = Future.value(_items);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Exercise created successfully')),
    );
    try {
      await _reload(preserveCurrent: true);
    } catch (error) {
      if (kDebugMode) debugPrint('Exercise refresh after create failed: $error');
    }
  }

  Future<void> _toggleActive(
    Map<String, dynamic> item,
    String id,
    bool value,
  ) async {
    if (_updatingIds.contains(id)) return;
    final previous = item['isActive'] != false;
    setState(() {
      item['isActive'] = value;
      _updatingIds.add(id);
      _future = Future.value(_items);
    });
    try {
      await AdminRepository.instance.updateExerciseActive(id, value);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        item['isActive'] = previous;
        _updatingIds.remove(id);
        _future = Future.value(_items);
      });
      _error(context, error, _exerciseErrorMessage(error, update: true));
      return;
    }

    FitGuardRepository.instance.invalidateExerciseCache();
    try {
      await _reload(preserveCurrent: true);
    } catch (error) {
      if (kDebugMode) debugPrint('Exercise refresh after update failed: $error');
    } finally {
      if (mounted) setState(() => _updatingIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => _CrudList(
    future: _future,
    empty: 'No exercises in the catalog.',
    onRetry: _reload,
    onAdd: _createExercise,
    heroTag: 'admin-exercises-add',
    itemBuilder: (item) {
      final id = _text(item['id'] ?? item['_id']);
      final active = item['isActive'] != false;
      final updating = _updatingIds.contains(id);
      return AppCard(
        child: Row(
          children: [
            const Icon(Icons.fitness_center, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text(item['name'], 'Exercise'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    _text(item['trackedKey'] ?? item['type']),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Switch(
              value: active,
              onChanged: id.isEmpty || updating
                  ? null
                  : (value) => _toggleActive(item, id, value),
            ),
          ],
        ),
      );
    },
  );
}

class _MistakesTab extends StatefulWidget {
  const _MistakesTab();
  @override
  State<_MistakesTab> createState() => _MistakesTabState();
}

class _MistakesTabState extends State<_MistakesTab> {
  late Future<List<Map<String, dynamic>>> _future = AdminRepository.instance
      .getMistakes();
  void _reload() =>
      setState(() => _future = AdminRepository.instance.getMistakes());

  @override
  Widget build(BuildContext context) => _CrudList(
    future: _future,
    empty: 'No mistake categories.',
    onRetry: _reload,
    heroTag: 'admin-mistakes-add',
    onAdd: () async {
      final body = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _MistakeForm(),
      );
      if (body == null) return;
      try {
        await AdminRepository.instance.createMistake(body);
        _reload();
      } catch (error) {
        if (!context.mounted) return;
        _error(context, error, 'Could not save mistake category.');
      }
    },
    itemBuilder: (item) => AppCard(
      child: Row(
        children: [
          const Icon(Icons.healing_outlined, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(item['label'] ?? item['key'], 'Mistake'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  _text(item['correctiveCue']),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(_text(item['severityWeight'], '0')),
        ],
      ),
    ),
  );
}

class _CrudList extends StatelessWidget {
  final Future<List<Map<String, dynamic>>> future;
  final String empty;
  final VoidCallback onRetry;
  final Future<void> Function() onAdd;
  final Object heroTag;
  final Widget Function(Map<String, dynamic>) itemBuilder;
  const _CrudList({
    required this.future,
    required this.empty,
    required this.onRetry,
    required this.onAdd,
    required this.heroTag,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      _AsyncView<List<Map<String, dynamic>>>(
        future: future,
        onRetry: onRetry,
        builder: (items) => items.isEmpty
            ? Center(child: Text(empty))
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 9),
                itemBuilder: (_, index) => itemBuilder(items[index]),
              ),
      ),
      Positioned(
        right: 16,
        bottom: 16,
        child: FloatingActionButton(
          heroTag: heroTag,
          onPressed: onAdd,
          child: const Icon(Icons.add),
        ),
      ),
    ],
  );
}

class _ExerciseForm extends StatefulWidget {
  final Set<String> existingTrackedKeys;
  final Future<Map<String, dynamic>?> Function(AdminExerciseDraft draft)
      onSubmit;

  const _ExerciseForm({
    required this.existingTrackedKeys,
    required this.onSubmit,
  });
  @override
  State<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends State<_ExerciseForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _key = TextEditingController();
  final _instructions = TextEditingController();
  final _mistakes = TextEditingController();
  String _type = 'tracked';
  bool _saving = false;
  String? _submitError;

  @override
  void dispose() {
    _name.dispose();
    _key.dispose();
    _instructions.dispose();
    _mistakes.dispose();
    super.dispose();
  }

  List<String>? _parseMistakes() {
    final input = _mistakes.text.trim();
    if (input.isEmpty) return const <String>[];
    final values = <String>[];
    for (final raw in input.split(',')) {
      final value = raw.trim();
      if (value.isEmpty || !RegExp(r'^[A-Za-z0-9_ ]+$').hasMatch(value)) {
        return null;
      }
      final normalized = AdminExerciseDraft.normalizeKey(value);
      if (normalized.isEmpty) return null;
      if (!values.contains(normalized)) values.add(normalized);
    }
    return values;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitError = null);
    if (!_formKey.currentState!.validate()) return;

    final trackedKey = AdminExerciseDraft.normalizeKey(_key.text);
    final mistakes = _parseMistakes();
    if (mistakes == null) return;
    final draft = AdminExerciseDraft(
      name: _name.text.trim(),
      type: _type,
      instructions: _instructions.text.trim(),
      trackedKey: trackedKey,
      supportedMistakes: mistakes,
    );

    setState(() => _saving = true);
    var completed = false;
    try {
      if (kDebugMode) {
        debugPrint('Admin exercise create payload=${draft.toJson()}');
      }
      final response = await widget.onSubmit(draft);
      if (!mounted) return;
      final created = response == null || response.isEmpty
          ? draft.toLocalExercise()
          : response;
      _name.clear();
      _key.clear();
      _instructions.clear();
      _mistakes.clear();
      completed = true;
      Navigator.pop(context, created);
    } catch (error) {
      if (kDebugMode) debugPrint('Admin exercise create failed: $error');
      if (!mounted) return;
      setState(() => _submitError = _exerciseErrorMessage(error));
    } finally {
      if (mounted && !completed) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormSheet(
    title: 'New exercise',
    children: [
      Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _name,
              label: 'Name',
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Exercise name is required'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: 'tracked', child: Text('Tracked')),
                DropdownMenuItem(value: 'guided', child: Text('Guided')),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      setState(() => _type = value ?? 'tracked');
                      _formKey.currentState?.validate();
                    },
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _key,
              label: 'Tracked key',
              hint: 'e.g. goblet_squat',
              validator: (value) {
                final key = AdminExerciseDraft.normalizeKey(value ?? '');
                if (_type == 'tracked' && key.isEmpty) {
                  return 'Tracked key is required for tracked exercises';
                }
                if (key.isNotEmpty &&
                    widget.existingTrackedKeys.contains(key)) {
                  return 'An exercise with this tracked key already exists';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _instructions,
              label: 'Instructions',
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Instructions are required'
                  : null,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _mistakes,
              label: 'Supported mistakes',
              hint: 'knee_valgus, back_rounding',
              validator: (_) => _parseMistakes() == null
                  ? 'Supported mistakes must be a valid list'
                  : null,
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Text(
                _submitError!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            AppButton(
              label: 'Create exercise',
              onPressed: _submit,
              loading: _saving,
            ),
          ],
        ),
      ),
    ],
  );
}

class _MistakeForm extends StatefulWidget {
  const _MistakeForm();
  @override
  State<_MistakeForm> createState() => _MistakeFormState();
}

class _MistakeFormState extends State<_MistakeForm> {
  final _key = TextEditingController();
  final _label = TextEditingController();
  final _applies = TextEditingController();
  final _region = TextEditingController();
  final _weight = TextEditingController(text: '1');
  final _cue = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    _label.dispose();
    _applies.dispose();
    _region.dispose();
    _weight.dispose();
    _cue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormSheet(
    title: 'Mistake category',
    children: [
      AppTextField(controller: _key, label: 'Key'),
      const SizedBox(height: 12),
      AppTextField(controller: _label, label: 'Label'),
      const SizedBox(height: 12),
      AppTextField(
        controller: _applies,
        label: 'Exercise keys',
        hint: 'Comma separated',
      ),
      const SizedBox(height: 12),
      AppTextField(controller: _region, label: 'Body region'),
      const SizedBox(height: 12),
      AppTextField(
        controller: _weight,
        label: 'Severity weight',
        keyboardType: TextInputType.number,
      ),
      const SizedBox(height: 12),
      AppTextField(controller: _cue, label: 'Corrective cue'),
      const SizedBox(height: 18),
      AppButton(
        label: 'Save category',
        onPressed: () {
          final weight = int.tryParse(_weight.text);
          if (_key.text.trim().isEmpty ||
              _label.text.trim().isEmpty ||
              weight == null) {
            return;
          }
          Navigator.pop(context, {
            'key': _key.text.trim(),
            'label': _label.text.trim(),
            'appliesTo': _csv(_applies.text),
            'bodyRegion': _region.text.trim(),
            'severityWeight': weight,
            'correctiveCue': _cue.text.trim(),
          });
        },
      ),
    ],
  );
}

class _FormSheet extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _FormSheet({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

class _AsyncView<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(T) builder;
  final VoidCallback onRetry;
  const _AsyncView({
    required this.future,
    required this.builder,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 44),
                const SizedBox(height: 12),
                Text(
                  snapshot.error is ApiError
                      ? (snapshot.error! as ApiError).message
                      : 'Could not load this page.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      return builder(snapshot.requireData);
    },
  );
}

List<MapEntry<String, dynamic>> _flatMetrics(Map<String, dynamic> data) => data
    .entries
    .where(
      (entry) =>
          entry.value is num || entry.value is String || entry.value is bool,
    )
    .take(8)
    .toList();
Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};
String _text(dynamic value, [String fallback = '']) =>
    value == null || value.toString().trim().isEmpty
    ? fallback
    : value.toString();
String _label(String value) => value
    .replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match.group(1)}')
    .replaceAll('_', ' ')
    .trim();
List<String> _csv(String value) => value
    .split(',')
    .map((item) => item.trim())
    .where((item) => item.isNotEmpty)
    .toList();
IconData _metricIcon(String key) => key.toLowerCase().contains('coach')
    ? Icons.workspace_premium_outlined
    : key.toLowerCase().contains('subscription')
    ? Icons.card_membership_outlined
    : Icons.people_outline;
Color _metricColor(int index) => [
  AppColors.primary,
  AppColors.success,
  AppColors.info,
  AppColors.warning,
][index % 4];

void _error(BuildContext context, Object error, String fallback) {
  if (kDebugMode) debugPrint('Admin action failed: $error');
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(fallback),
      backgroundColor: AppColors.error,
    ),
  );
}

String _exerciseErrorMessage(Object error, {bool update = false}) {
  if (error is ApiError) {
    final value = '${error.code ?? ''} ${error.message}'.toLowerCase();
    if (error.statusCode == 409 ||
        value.contains('duplicate') ||
        value.contains('already exists') ||
        (value.contains('trackedkey') && value.contains('unique'))) {
      return 'An exercise with this tracked key already exists';
    }
    if (error.networkError) {
      return 'No internet connection. Check your connection and try again.';
    }
    if (error.statusCode == 400 || error.statusCode == 422) {
      return 'The exercise details are invalid. Check the fields and try again.';
    }
    if (error.statusCode == 401 || error.statusCode == 403) {
      return 'You do not have permission to manage exercises.';
    }
  }
  return update
      ? 'Could not update the exercise. The previous state was restored.'
      : 'Could not create the exercise. Please try again.';
}
