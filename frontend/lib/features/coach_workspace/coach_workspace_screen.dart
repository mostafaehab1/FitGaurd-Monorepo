import 'dart:io';

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/coach_workspace/coach_plan_editor_screen.dart';
import 'package:fit_guard_app/features/coach_workspace/coach_workspace_repository.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:fit_guard_app/shared/authenticated_media_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class CoachWorkspaceScreen extends StatefulWidget {
  const CoachWorkspaceScreen({super.key});

  @override
  State<CoachWorkspaceScreen> createState() => _CoachWorkspaceScreenState();
}

class _CoachWorkspaceScreenState extends State<CoachWorkspaceScreen> {
  final _repository = CoachWorkspaceRepository.instance;
  late Future<_CoachWorkspaceData> _future = _load();

  Future<_CoachWorkspaceData> _load() async {
    final role = await PrefHelper.getUserRole();
    if (role != 'coach') {
      throw ApiError(message: 'This workspace is available to coaches only.');
    }
    final values = await Future.wait([
      _repository.getProfile(),
      _repository.getSubscribers(),
    ]);
    return _CoachWorkspaceData(
      profile: values[0] as Map<String, dynamic>,
      subscribers: values[1] as List<Map<String, dynamic>>,
    );
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Coach workspace')),
    body: FutureBuilder<_CoachWorkspaceData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final message = snapshot.error is ApiError
              ? (snapshot.error! as ApiError).message
              : 'Could not load the coach workspace.';
          return _WorkspaceError(message: message, onRetry: _refresh);
        }
        final data = snapshot.requireData;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _ProfilePanel(profile: data.profile, onSaved: _refresh),
              const SizedBox(height: 24),
              SectionHeader(
                title: 'Subscribers',
                subtitle: '${data.subscribers.length} athletes assigned to you',
              ),
              const SizedBox(height: 10),
              if (data.subscribers.isEmpty)
                const AppCard(child: Text('No active subscribers yet.'))
              else
                ...data.subscribers.map(
                  (subscriber) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SubscriberCard(subscriber: subscriber),
                  ),
                ),
              const SizedBox(height: 14),
              _TransformationsPanel(profile: data.profile, onChanged: _refresh),
            ],
          ),
        );
      },
    ),
  );
}

class _ProfilePanel extends StatelessWidget {
  final Map<String, dynamic> profile;
  final Future<void> Function() onSaved;

  const _ProfilePanel({required this.profile, required this.onSaved});

  @override
  Widget build(BuildContext context) {
    final specialties = _strings(profile['specialties']);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: AuthenticatedMediaImage(
                  mediaId: _profileMediaId(profile),
                  url: _text(profile['profileImage']),
                  width: 44,
                  height: 44,
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _text(
                        profile['name'] ?? _map(profile['user'])['name'],
                        'Coach',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      specialties.isEmpty
                          ? 'Add your specialties'
                          : specialties.join(' • '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit coach profile',
                onPressed: () async {
                  final changed = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _EditCoachProfileSheet(profile: profile),
                  );
                  if (changed == true) await onSaved();
                },
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          if (_text(profile['bio']).isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(_text(profile['bio'])),
          ],
        ],
      ),
    );
  }
}

class _EditCoachProfileSheet extends StatefulWidget {
  final Map<String, dynamic> profile;
  const _EditCoachProfileSheet({required this.profile});

  @override
  State<_EditCoachProfileSheet> createState() => _EditCoachProfileSheetState();
}

class _EditCoachProfileSheetState extends State<_EditCoachProfileSheet> {
  late final _bio = TextEditingController(text: _text(widget.profile['bio']));
  late final _specialties = TextEditingController(
    text: _strings(widget.profile['specialties']).join(', '),
  );
  late final _expertise = TextEditingController(
    text: _strings(widget.profile['areasOfExpertise']).join(', '),
  );
  XFile? _profileImage;
  bool _saving = false;

  @override
  void dispose() {
    _bio.dispose();
    _specialties.dispose();
    _expertise.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    String? uploadedMediaId;
    try {
      if (_profileImage != null) {
        uploadedMediaId = await FitGuardRepository.instance.uploadMedia(
          _profileImage!.path,
          'profile_image',
        );
      }
      await CoachWorkspaceRepository.instance.updateProfile(
        bio: _bio.text.trim(),
        specialties: _csv(_specialties.text),
        areasOfExpertise: _csv(_expertise.text),
        profileImageId: uploadedMediaId,
      );
      final previousMediaId = _profileMediaId(widget.profile);
      if (uploadedMediaId != null &&
          previousMediaId.isNotEmpty &&
          previousMediaId != uploadedMediaId) {
        try {
          await FitGuardRepository.instance.deleteMedia(previousMediaId);
        } catch (_) {
          // The new profile image is already linked; stale-media cleanup is best effort.
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (uploadedMediaId != null) {
        try {
          await FitGuardRepository.instance.deleteMedia(uploadedMediaId);
        } catch (_) {
          // Preserve the original update error shown to the coach.
        }
      }
      if (mounted) {
        _showError(context, error, 'Could not update your coach profile.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
          Text('Coach profile', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ClipOval(
                  child: _profileImage == null
                      ? AuthenticatedMediaImage(
                          mediaId: _profileMediaId(widget.profile),
                          url: _text(widget.profile['profileImage']),
                          width: 88,
                          height: 88,
                          borderRadius: BorderRadius.circular(44),
                        )
                      : Image.file(
                          File(_profileImage!.path),
                          width: 88,
                          height: 88,
                          fit: BoxFit.cover,
                        ),
                ),
                Positioned(
                  right: -8,
                  bottom: -8,
                  child: IconButton.filled(
                    tooltip: 'Choose profile photo',
                    onPressed: _saving
                        ? null
                        : () async {
                            final image = await ImagePicker().pickImage(
                              source: ImageSource.gallery,
                              imageQuality: 88,
                              maxWidth: 1600,
                            );
                            if (image != null && mounted) {
                              setState(() => _profileImage = image);
                            }
                          },
                    icon: const Icon(Icons.photo_camera_outlined),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AppTextField(controller: _bio, label: 'Bio'),
          const SizedBox(height: 12),
          AppTextField(
            controller: _specialties,
            label: 'Specialties',
            hint: 'Strength, mobility, weight loss',
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _expertise,
            label: 'Areas of expertise',
            hint: 'Comma separated',
          ),
          const SizedBox(height: 18),
          AppButton(label: 'Save profile', onPressed: _save, loading: _saving),
        ],
      ),
    ),
  );
}

class _SubscriberCard extends StatelessWidget {
  final Map<String, dynamic> subscriber;
  const _SubscriberCard({required this.subscriber});

  @override
  Widget build(BuildContext context) {
    final user = _map(subscriber['user']);
    final id = _text(subscriber['userId'] ?? user['id'] ?? user['_id']);
    final name = _text(subscriber['name'] ?? user['name'], 'Athlete');
    return AppCard(
      onTap: id.isEmpty
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    _SubscriberProgressScreen(userId: id, name: name),
              ),
            ),
      child: Row(
        children: [
          const CircleAvatar(child: Icon(Icons.person_outline)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  _text(subscriber['status'], 'Active subscription'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _SubscriberProgressScreen extends StatefulWidget {
  final String userId;
  final String name;
  const _SubscriberProgressScreen({required this.userId, required this.name});

  @override
  State<_SubscriberProgressScreen> createState() =>
      _SubscriberProgressScreenState();
}

class _SubscriberProgressScreenState extends State<_SubscriberProgressScreen> {
  late Future<Map<String, dynamic>> _future = CoachWorkspaceRepository.instance
      .getSubscriberProgress(widget.userId);

  Future<void> _editPlanNotes(Map<String, dynamic> plan) async {
    final id = _text(plan['id'] ?? plan['_id']);
    if (id.isEmpty) return;
    var draft = _text(plan['notes']);
    final notes = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update plan notes'),
        content: TextFormField(
          initialValue: draft,
          onChanged: (value) => draft = value,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Notes'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, draft.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (notes == null) return;
    try {
      await CoachWorkspaceRepository.instance.updatePlan(id, {'notes': notes});
      if (!mounted) return;
      setState(() {
        _future = CoachWorkspaceRepository.instance.getSubscriberProgress(
          widget.userId,
        );
      });
    } catch (error) {
      if (mounted) _showError(context, error, 'Could not update the plan.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () =>
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CoachPlanEditorScreen(
                userId: widget.userId,
                subscriberName: widget.name,
              ),
            ),
          ).then(
            (_) => setState(() {
              _future = CoachWorkspaceRepository.instance.getSubscriberProgress(
                widget.userId,
              );
            }),
          ),
      icon: const Icon(Icons.assignment_add),
      label: const Text('Assign plan'),
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _WorkspaceError(
            message: snapshot.error is ApiError
                ? (snapshot.error! as ApiError).message
                : 'Could not load athlete progress.',
            onRetry: () async => setState(() {
              _future = CoachWorkspaceRepository.instance.getSubscriberProgress(
                widget.userId,
              );
            }),
          );
        }
        final data = snapshot.requireData;
        final summary = _map(data['summary'] ?? data['progress'] ?? data);
        final plan = _map(data['plan'] ?? data['planAssignment']);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.35,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              children: [
                StatCard(
                  label: 'Workouts',
                  value: _text(
                    summary['completedWorkouts'] ?? summary['sessions'],
                    '0',
                  ),
                  icon: Icons.fitness_center,
                  color: AppColors.primary,
                ),
                StatCard(
                  label: 'Accuracy',
                  value: '${_percent(summary['accuracy'])}%',
                  icon: Icons.track_changes,
                  color: AppColors.success,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (plan.isNotEmpty) ...[
              AppCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.assignment_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assigned plan',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            _text(plan['notes'], 'No coach notes'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit plan notes',
                      onPressed: () => _editPlanNotes(plan),
                      icon: const Icon(Icons.edit_note),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Progress data',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  ...summary.entries
                      .take(8)
                      .map(
                        (entry) => ProfileInfoRow(
                          label: _label(entry.key),
                          value: _display(entry.value),
                          icon: Icons.analytics_outlined,
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _TransformationsPanel extends StatelessWidget {
  final Map<String, dynamic> profile;
  final Future<void> Function() onChanged;
  const _TransformationsPanel({required this.profile, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final transformations = _maps(profile['transformations']);
    return Column(
      children: [
        SectionHeader(
          title: 'Transformations',
          subtitle: 'Before and after stories for your public profile',
          trailing: IconButton(
            tooltip: 'Add transformation',
            onPressed: () async {
              final changed = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const _TransformationSheet(),
              );
              if (changed == true) await onChanged();
            },
            icon: const Icon(Icons.add_photo_alternate_outlined),
          ),
        ),
        const SizedBox(height: 10),
        if (transformations.isEmpty)
          const AppCard(child: Text('No transformation stories yet.'))
        else
          ...transformations.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AuthenticatedMediaImage(
                            mediaId: _transformationMediaId(
                              item,
                              'beforeMediaId',
                            ),
                            url: _text(item['beforeUrl']),
                            height: 110,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AuthenticatedMediaImage(
                            mediaId: _transformationMediaId(
                              item,
                              'afterMediaId',
                            ),
                            url: _text(item['afterUrl']),
                            height: 110,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.auto_graph, color: AppColors.success),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_text(item['title'], 'Transformation')),
                              Text(
                                '${_text(item['durationWeeks'], '0')} weeks',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete transformation',
                          onPressed: () async {
                            final id = _text(item['id'] ?? item['_id']);
                            if (id.isEmpty) return;
                            final mediaIds = {
                              _transformationMediaId(item, 'beforeMediaId'),
                              _transformationMediaId(item, 'afterMediaId'),
                            }.where((value) => value.isNotEmpty);
                            try {
                              await FitGuardRepository.instance
                                  .deleteTransformation(id);
                              for (final mediaId in mediaIds) {
                                await FitGuardRepository.instance
                                    .deleteMedia(mediaId)
                                    .catchError((_) {});
                              }
                              await onChanged();
                            } catch (error) {
                              if (context.mounted) {
                                _showError(
                                  context,
                                  error,
                                  'Could not delete transformation.',
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TransformationSheet extends StatefulWidget {
  const _TransformationSheet();

  @override
  State<_TransformationSheet> createState() => _TransformationSheetState();
}

class _TransformationSheetState extends State<_TransformationSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _weeks = TextEditingController();
  XFile? _before;
  XFile? _after;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _weeks.dispose();
    super.dispose();
  }

  Future<void> _pick(bool before) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file != null && mounted) {
      setState(() => before ? _before = file : _after = file);
    }
  }

  Future<void> _save() async {
    final weeks = int.tryParse(_weeks.text);
    if (_title.text.trim().isEmpty ||
        _before == null ||
        _after == null ||
        weeks == null ||
        weeks <= 0) {
      _showError(
        context,
        null,
        'Add a title, duration, before image and after image.',
      );
      return;
    }
    setState(() => _saving = true);
    String? beforeId;
    String? afterId;
    try {
      final repo = FitGuardRepository.instance;
      beforeId = await repo.uploadMedia(_before!.path, 'transformation_before');
      afterId = await repo.uploadMedia(_after!.path, 'transformation_after');
      await repo.addTransformation(
        title: _title.text.trim(),
        description: _description.text.trim(),
        beforeMediaId: beforeId,
        afterMediaId: afterId,
        durationWeeks: weeks,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (beforeId != null) {
        await FitGuardRepository.instance
            .deleteMedia(beforeId)
            .catchError((_) {});
      }
      if (afterId != null) {
        await FitGuardRepository.instance
            .deleteMedia(afterId)
            .catchError((_) {});
      }
      if (mounted) {
        _showError(context, error, 'Could not publish transformation.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
          Text(
            'Add transformation',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          AppTextField(controller: _title, label: 'Title'),
          const SizedBox(height: 12),
          AppTextField(controller: _description, label: 'Description'),
          const SizedBox(height: 12),
          AppTextField(
            controller: _weeks,
            label: 'Duration in weeks',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(true),
                  icon: Icon(
                    _before == null
                        ? Icons.add_photo_alternate_outlined
                        : Icons.check_circle,
                  ),
                  label: Text(
                    _before == null ? 'Before photo' : 'Before selected',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(false),
                  icon: Icon(
                    _after == null
                        ? Icons.add_photo_alternate_outlined
                        : Icons.check_circle,
                  ),
                  label: Text(
                    _after == null ? 'After photo' : 'After selected',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AppButton(label: 'Publish', onPressed: _save, loading: _saving),
        ],
      ),
    ),
  );
}

class _WorkspaceError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _WorkspaceError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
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

class _CoachWorkspaceData {
  final Map<String, dynamic> profile;
  final List<Map<String, dynamic>> subscribers;
  const _CoachWorkspaceData({required this.profile, required this.subscribers});
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};
List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : const [];
List<String> _strings(dynamic value) => value is List
    ? value
          .map((item) => item.toString())
          .where((item) => item.trim().isNotEmpty)
          .toList()
    : const [];
List<String> _csv(String value) => value
    .split(',')
    .map((item) => item.trim())
    .where((item) => item.isNotEmpty)
    .toList();
String _text(dynamic value, [String fallback = '']) =>
    value == null || value.toString().trim().isEmpty
    ? fallback
    : value.toString();
String _transformationMediaId(Map<String, dynamic> item, String key) {
  final value = item[key];
  if (value is Map) {
    return _text(value['id'] ?? value['_id'] ?? value['mediaId']);
  }
  return _text(value);
}

String _profileMediaId(Map<String, dynamic> profile) {
  final value = profile['profileImageId'] ?? profile['profileMediaId'];
  if (value is Map) {
    return _text(value['id'] ?? value['_id'] ?? value['mediaId']);
  }
  final direct = _text(value);
  if (direct.isNotEmpty) return direct;
  final profileImage = _text(profile['profileImage']);
  return profileImage.startsWith('http://') ||
          profileImage.startsWith('https://')
      ? ''
      : profileImage;
}

String _label(String value) => value
    .replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match.group(1)}')
    .replaceAll('_', ' ')
    .trim();
String _display(dynamic value) => value is List
    ? '${value.length} items'
    : value is Map
    ? '${value.length} values'
    : _text(value, '-');
int _percent(dynamic value) {
  final number = value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;
  return (number <= 1 ? number * 100 : number).round().clamp(0, 100);
}

void _showError(BuildContext context, Object? error, String fallback) {
  final message = error is ApiError ? error.message : fallback;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: AppColors.error),
  );
}
