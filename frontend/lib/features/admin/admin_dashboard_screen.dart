import 'dart:async';

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/admin/admin_repository.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/auth_repo.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/login_screen.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:fit_guard_app/shared/authenticated_media_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _index = 0;
  int _pendingApps = 0;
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

  @override
  void initState() {
    super.initState();
    _refreshPending();
  }

  // Pending coach applications drive the badge on the Requests tab — the
  // admin's "you have something to review" signal.
  Future<void> _refreshPending() async {
    try {
      final apps = await AdminRepository.instance.getCoachApplications();
      if (mounted) setState(() => _pendingApps = apps.length);
    } catch (_) {}
  }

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
        _OverviewTab(onNavigate: (i) => setState(() => _index = i)),
        const _UsersTab(),
        _ApplicationsTab(onDecided: _refreshPending),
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
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              label: 'Overview',
            ),
            const NavigationDestination(
              icon: Icon(Icons.people_outline),
              label: 'Users',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: _pendingApps > 0,
                label: Text('$_pendingApps'),
                child: const Icon(Icons.badge_outlined),
              ),
              label: 'Requests',
            ),
            const NavigationDestination(
              icon: Icon(Icons.fitness_center),
              label: 'Exercises',
            ),
            const NavigationDestination(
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
  final void Function(int tabIndex) onNavigate;
  const _OverviewTab({required this.onNavigate});
  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  String _band = 'elevated';
  late Future<Map<String, dynamic>> _future = AdminRepository.instance
      .getDashboard();
  late Future<List<Map<String, dynamic>>> _atRisk = AdminRepository.instance
      .getAtRiskUsers(band: _band);

  Future<void> _refreshAll() async {
    final d = AdminRepository.instance.getDashboard();
    final r = AdminRepository.instance.getAtRiskUsers(band: _band);
    setState(() {
      _future = d;
      _atRisk = r;
    });
    await Future.wait([d, r]);
  }

  void _reloadAtRisk() => setState(
    () => _atRisk = AdminRepository.instance.getAtRiskUsers(band: _band),
  );

  // Stat tiles deep-link into the management tab that owns them.
  int? _tabForMetric(String key) {
    switch (key) {
      case 'users':
      case 'coaches':
        return 1;
      case 'pendingCoachApplications':
        return 2;
      case 'activeExercises':
        return 3;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refreshAll,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const SectionHeader(
          title: 'FitGuard operations',
          subtitle: 'Tap a tile to jump straight into managing that area.',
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
              itemBuilder: (_, index) {
                final key = metrics[index].key;
                final tab = _tabForMetric(key);
                return StatCard(
                  label: _label(key),
                  value: metrics[index].value.toString(),
                  icon: _metricIcon(key),
                  color: _metricColor(index),
                  onTap: tab == null ? null : () => widget.onNavigate(tab),
                );
              },
            );
          },
        ),
        const SizedBox(height: 20),
        const SectionHeader(
          title: 'Injury risk alerts',
          subtitle: 'Review at-risk members and reach out before injuries '
              'happen.',
        ),
        const SizedBox(height: 12),
        _BandFilter(
          band: _band,
          onChanged: (value) {
            setState(() => _band = value);
            _reloadAtRisk();
          },
        ),
        const SizedBox(height: 12),
        _AsyncView<List<Map<String, dynamic>>>(
          future: _atRisk,
          onRetry: _reloadAtRisk,
          builder: (users) {
            if (users.isEmpty) {
              return const AppCard(
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: AppColors.success),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('No members at this risk level right now.'),
                    ),
                  ],
                ),
              );
            }
            // Unreviewed members float to the top; reviewed ones sink down.
            final sorted = [...users]..sort((a, b) {
              final aAck = _text(a['acknowledgedAt']).isEmpty ? 0 : 1;
              final bAck = _text(b['acknowledgedAt']).isEmpty ? 0 : 1;
              return aAck - bAck;
            });
            return Column(
              children: sorted
                  .map(
                    (u) => _AtRiskUserCard(user: u, onChanged: _refreshAll),
                  )
                  .toList(),
            );
          },
        ),
      ],
    ),
  );
}

class _BandFilter extends StatelessWidget {
  final String band;
  final ValueChanged<String> onChanged;
  const _BandFilter({required this.band, required this.onChanged});

  @override
  Widget build(BuildContext context) => SegmentedButton<String>(
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    segments: const [
      ButtonSegment(value: 'moderate', label: Text('Moderate')),
      ButtonSegment(value: 'elevated', label: Text('Elevated')),
      ButtonSegment(value: 'high', label: Text('High')),
    ],
    selected: {band},
    onSelectionChanged: (selection) => onChanged(selection.first),
  );
}

class _AtRiskUserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final Future<void> Function() onChanged;
  const _AtRiskUserCard({required this.user, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final overall = _map(user['overall']);
    final band = _text(overall['band'], 'unknown');
    final score = (overall['score'] as num?)?.toInt() ?? 0;
    final trend = _text(overall['trend']);
    final name = _text(user['name'], _text(user['email'], 'Unknown user'));
    final acknowledged = _text(user['acknowledgedAt']).isNotEmpty;
    final hotRegions = _hotRegions(user);
    final color = _bandColor(band);

    final trendIcon = trend == 'up'
        ? Icons.trending_up
        : trend == 'down'
        ? Icons.trending_down
        : Icons.trending_flat;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => _showAtRiskActions(context, user, onChanged),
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
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: Theme.of(context).textTheme.titleSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (acknowledged) ...[
                        const SizedBox(width: 6),
                        const _ReviewedChip(),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hotRegions.isEmpty
                        ? '${_cap(band)} risk'
                        : hotRegions
                            .map((r) => _label(_text(r['region'])))
                            .join(', '),
                    style: TextStyle(color: color, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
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
            const Icon(Icons.chevron_right, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _ReviewedChip extends StatelessWidget {
  const _ReviewedChip();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.success.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check, size: 11, color: AppColors.success),
        SizedBox(width: 3),
        Text(
          'Reviewed',
          style: TextStyle(
            color: AppColors.success,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Future<void> _showAtRiskActions(
  BuildContext context,
  Map<String, dynamic> user,
  Future<void> Function() onChanged,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _AtRiskActionSheet(user: user, onChanged: onChanged),
);

// Drill-down sheet: explains WHY a member is flagged and gives the admin
// real actions (message, mark reviewed, open profile).
class _AtRiskActionSheet extends StatefulWidget {
  final Map<String, dynamic> user;
  final Future<void> Function() onChanged;
  const _AtRiskActionSheet({required this.user, required this.onChanged});
  @override
  State<_AtRiskActionSheet> createState() => _AtRiskActionSheetState();
}

class _AtRiskActionSheetState extends State<_AtRiskActionSheet> {
  bool _busy = false;
  late bool _acknowledged = _text(widget.user['acknowledgedAt']).isNotEmpty;

  String get _userId => _text(widget.user['userId'] ?? widget.user['id']);

  Future<void> _toggleAck() async {
    if (_userId.isEmpty) return;
    final next = !_acknowledged;
    setState(() => _busy = true);
    try {
      await AdminRepository.instance.acknowledgeAtRiskUser(
        _userId,
        acknowledged: next,
      );
      await widget.onChanged();
      if (!mounted) return;
      setState(() {
        _acknowledged = next;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(next ? 'Marked as reviewed.' : 'Marked as unreviewed.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _error(context, error, 'Could not update the review state.');
    }
  }

  Future<void> _message() async {
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => _MessageMemberDialog(user: widget.user),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message sent to the member.')),
      );
    }
  }

  void _openProfile() {
    if (_userId.isEmpty) return;
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _AdminUserDetailsScreen(id: _userId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overall = _map(widget.user['overall']);
    final band = _text(overall['band'], 'unknown');
    final score = (overall['score'] as num?)?.toInt() ?? 0;
    final color = _bandColor(band);
    final name = _text(
      widget.user['name'],
      _text(widget.user['email'], 'Member'),
    );
    final email = _text(widget.user['email']);
    final hotRegions = _hotRegions(widget.user);
    final sessions = (widget.user['sessionsConsidered'] as num?)?.toInt() ?? 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(Icons.warning_amber_rounded, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (email.isNotEmpty)
                        Text(
                          email,
                          style: Theme.of(context).textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_cap(band)} · $score%',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Why this member is flagged',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            if (hotRegions.isEmpty)
              Text(
                'Overall injury risk is $band ($score%).',
                style: const TextStyle(color: AppColors.textSecondary),
              )
            else
              ...hotRegions.map((r) => _RegionRow(region: r)),
            const SizedBox(height: 8),
            Text(
              'Based on $sessions recent session${sessions == 1 ? '' : 's'}.',
              style: const TextStyle(
                color: AppColors.textTertiary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _message,
              icon: const Icon(Icons.send_outlined),
              label: const Text('Message member'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _toggleAck,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_acknowledged ? Icons.undo : Icons.check),
              label: Text(
                _acknowledged ? 'Mark as unreviewed' : 'Mark as reviewed',
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _openProfile,
              icon: const Icon(Icons.person_outline),
              label: const Text('Open full profile'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegionRow extends StatelessWidget {
  final Map<String, dynamic> region;
  const _RegionRow({required this.region});
  @override
  Widget build(BuildContext context) {
    final band = _text(region['band'], 'low');
    final score = (region['score'] as num?)?.toInt() ?? 0;
    final trend = _text(region['trend']);
    final color = _bandColor(band);
    final trendIcon = trend == 'up'
        ? Icons.trending_up
        : trend == 'down'
        ? Icons.trending_down
        : Icons.trending_flat;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _label(_text(region['region'])),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Icon(trendIcon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            '${_cap(band)} · $score%',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageMemberDialog extends StatefulWidget {
  final Map<String, dynamic> user;
  const _MessageMemberDialog({required this.user});
  @override
  State<_MessageMemberDialog> createState() => _MessageMemberDialogState();
}

class _MessageMemberDialogState extends State<_MessageMemberDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: _template(),
  );
  bool _sending = false;

  String _firstName() {
    final name = _text(widget.user['name']);
    if (name.isEmpty) return 'there';
    return name.split(' ').first;
  }

  String _template() {
    final hot = _hotRegions(widget.user);
    final region = hot.isEmpty
        ? ''
        : _label(_text(hot.first['region'])).toLowerCase();
    if (region.isNotEmpty) {
      return 'Hi ${_firstName()}, your recent FitGuard sessions show $region '
          'strain building up. Please ease off the load on those movements and '
          'consider booking a session with a coach to check your form.';
    }
    return 'Hi ${_firstName()}, your recent FitGuard sessions show your injury '
        'risk trending up. Please ease off the load and consider booking a '
        'session with a coach to review your form.';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final userId = _text(widget.user['userId'] ?? widget.user['id']);
    if (text.isEmpty || userId.isEmpty) return;
    setState(() => _sending = true);
    try {
      await AdminRepository.instance.notifyAtRiskUser(userId, text);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      _error(context, error, 'Could not send the message.');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Message member'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Sent as an in-app safety note from the gym.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _sending ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _sending ? null : _send,
        child: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Send'),
      ),
    ],
  );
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
  final Future<void> Function()? onDecided;
  const _ApplicationsTab({this.onDecided});
  @override
  State<_ApplicationsTab> createState() => _ApplicationsTabState();
}

class _ApplicationsTabState extends State<_ApplicationsTab> {
  late Future<List<Map<String, dynamic>>> _future = AdminRepository.instance
      .getCoachApplications();

  void _reload() {
    setState(() => _future = AdminRepository.instance.getCoachApplications());
    widget.onDecided?.call();
  }

  Future<void> _openReview(Map<String, dynamic> item) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _ApplicationReviewScreen(application: item),
      ),
    );
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) => _AsyncView<List<Map<String, dynamic>>>(
    future: _future,
    onRetry: _reload,
    builder: (items) => items.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 48,
                    color: AppColors.textTertiary,
                  ),
                  SizedBox(height: 12),
                  Text('No pending coach applications.'),
                ],
              ),
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: items.length,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ApplicationCard(
                application: items[index],
                onTap: () => _openReview(items[index]),
              ),
            ),
          ),
  );
}

class _ApplicationCard extends StatelessWidget {
  final Map<String, dynamic> application;
  final VoidCallback onTap;
  const _ApplicationCard({required this.application, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final user = _map(application['userId']);
    final profile = _map(user['profile']);
    final name = _text(
      application['fullName'],
      _text(profile['name'], _text(user['email'], 'Coach applicant')),
    );
    final email = _text(user['email']);
    final years = (application['yearsExperience'] as num?)?.toInt() ?? 0;
    final specialties = ((application['specialties'] as List?) ?? const [])
        .map((e) => _text(e))
        .where((e) => e.isNotEmpty)
        .toList();
    final certCount =
        ((application['certificationMediaIds'] as List?) ?? const []).length;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primarySoft,
            child: Text(
              (name.isNotEmpty ? name[0] : '?').toUpperCase(),
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Theme.of(context).textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                if (email.isNotEmpty)
                  Text(
                    email,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _MiniTag(
                      icon: Icons.timeline,
                      label: '$years yr${years == 1 ? '' : 's'}',
                    ),
                    if (specialties.isNotEmpty)
                      _MiniTag(
                        icon: Icons.fitness_center,
                        label: specialties.length == 1
                            ? specialties.first
                            : '${specialties.length} specialties',
                      ),
                    _MiniTag(
                      icon: Icons.workspace_premium_outlined,
                      label: '$certCount cert${certCount == 1 ? '' : 's'}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textTertiary),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MiniTag({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}

class _ApplicationReviewScreen extends StatefulWidget {
  final Map<String, dynamic> application;
  const _ApplicationReviewScreen({required this.application});
  @override
  State<_ApplicationReviewScreen> createState() =>
      _ApplicationReviewScreenState();
}

class _ApplicationReviewScreenState extends State<_ApplicationReviewScreen> {
  bool _busy = false;

  String get _id =>
      _text(widget.application['id'] ?? widget.application['_id']);

  Future<void> _approve() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Approve coach?'),
        content: const Text(
          'This makes their coach profile public and grants coach access.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (ok == true) _decide('approved', '');
  }

  Future<void> _reject() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reject application'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(
            hintText: 'Reason (shared with the applicant)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason != null) _decide('rejected', reason);
  }

  Future<void> _decide(String decision, String note) async {
    if (_id.isEmpty) return;
    setState(() => _busy = true);
    try {
      await AdminRepository.instance.decideCoachApplication(
        id: _id,
        decision: decision,
        note: note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == 'approved'
                ? 'Coach approved.'
                : 'Application rejected.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _error(context, error, 'Could not update this application.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.application;
    final user = _map(app['userId']);
    final profile = _map(user['profile']);
    final name = _text(app['fullName'], _text(profile['name'], 'Coach applicant'));
    final email = _text(user['email']);
    final phone = _text(app['phone']);
    final nationalId = _text(app['nationalIdNumber']);
    final years = (app['yearsExperience'] as num?)?.toInt() ?? 0;
    final bio = _text(app['bio'], 'No bio provided.');
    final note = _text(app['applicantNote']);
    final specialties = ((app['specialties'] as List?) ?? const [])
        .map((e) => _text(e))
        .where((e) => e.isNotEmpty)
        .toList();
    final idMediaId = _text(app['governmentIdMediaId']);
    final certIds = ((app['certificationMediaIds'] as List?) ?? const [])
        .map((e) => _text(e))
        .where((e) => e.isNotEmpty)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Review application')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primarySoft,
                child: Text(
                  (name.isNotEmpty ? name[0] : '?').toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (email.isNotEmpty)
                      Text(email, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _ReviewSection(
            title: 'Contact & identity',
            children: [
              _InfoRow(
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: phone.isEmpty ? '—' : phone,
              ),
              _InfoRow(
                icon: Icons.fingerprint,
                label: 'National ID',
                value: nationalId.isEmpty ? '—' : nationalId,
              ),
              if (_text(profile['gender']).isNotEmpty)
                _InfoRow(
                  icon: Icons.person_outline,
                  label: 'Gender',
                  value: _text(profile['gender']),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _ReviewSection(
            title: 'Experience',
            children: [
              _InfoRow(
                icon: Icons.timeline,
                label: 'Years',
                value: '$years',
              ),
              if (specialties.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: specialties
                        .map((s) => Chip(label: Text(s)))
                        .toList(),
                  ),
                ),
              const SizedBox(height: 10),
              Text(bio, style: const TextStyle(height: 1.4)),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Note from applicant',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          _ReviewSection(
            title: 'Government ID',
            children: [
              if (idMediaId.isEmpty)
                const Text(
                  'No ID uploaded.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              else
                _DocImage(mediaId: idMediaId, label: 'Government ID'),
            ],
          ),
          const SizedBox(height: 14),
          _ReviewSection(
            title: 'Certificates (${certIds.length})',
            children: [
              if (certIds.isEmpty)
                const Text(
                  'No certificates provided.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: certIds
                      .map(
                        (id) =>
                            _DocImage(mediaId: id, label: 'Certificate', size: 100),
                      )
                      .toList(),
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _reject,
                  icon: const Icon(Icons.close, color: AppColors.error),
                  label: const Text(
                    'Reject',
                    style: TextStyle(color: AppColors.error),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _approve,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _ReviewSection({required this.title, required this.children});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _DocImage extends StatelessWidget {
  final String mediaId;
  final String label;
  final double size;
  const _DocImage({required this.mediaId, required this.label, this.size = 0});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MediaViewerScreen(mediaId: mediaId, title: label),
      ),
    ),
    child: size > 0
        ? AuthenticatedMediaImage(
            mediaId: mediaId,
            width: size,
            height: size,
            borderRadius: BorderRadius.circular(10),
          )
        : AuthenticatedMediaImage(
            mediaId: mediaId,
            width: double.infinity,
            height: 200,
            borderRadius: BorderRadius.circular(10),
          ),
  );
}

class _MediaViewerScreen extends StatelessWidget {
  final String mediaId;
  final String title;
  const _MediaViewerScreen({required this.mediaId, required this.title});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(title),
    ),
    body: Center(
      child: InteractiveViewer(
        minScale: 0.5,
        maxScale: 4,
        child: AuthenticatedMediaImage(mediaId: mediaId, fit: BoxFit.contain),
      ),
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
String _cap(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
Color _bandColor(String band) => band == 'high'
    ? AppColors.error
    : band == 'elevated'
    ? AppColors.warning
    : AppColors.info;
List<Map<String, dynamic>> _hotRegions(Map<String, dynamic> user) =>
    (user['hotRegions'] as List?)
        ?.whereType<Map>()
        .map((r) => Map<String, dynamic>.from(r))
        .toList() ??
    const [];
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
