import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:fit_guard_app/shared/authenticated_media_image.dart';

class CoachesScreen extends StatefulWidget {
  const CoachesScreen({super.key});
  @override
  State<CoachesScreen> createState() => _CoachesScreenState();
}

class _CoachesScreenState extends State<CoachesScreen> {
  List<dynamic>? _cached;
  late Future<List<dynamic>> _future = _load();
  Future<List<dynamic>> _load() async {
    final data = await Future.wait([
      FitGuardRepository.instance.getCoaches(),
      FitGuardRepository.instance.getSubscription(),
      FitGuardRepository.instance.getMyPlan(),
    ]);
    _cached = data;
    return data;
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _subscribe(CoachData coach) async {
    try {
      await FitGuardRepository.instance.subscribe(coach.id);
      await _refresh();
      _message('Subscription activated.', AppColors.success);
    } catch (error) {
      _message(
        isOfflineError(error)
            ? 'No internet connection. Check your connection and try again.'
            : 'Couldn’t activate this subscription. Please try again.',
        AppColors.error,
      );
    }
  }

  Future<void> _cancel() async {
    try {
      await FitGuardRepository.instance.cancelSubscription();
      await _refresh();
      _message('Subscription cancellation requested.', AppColors.success);
    } catch (error) {
      _message(
        isOfflineError(error)
            ? 'No internet connection. Check your connection and try again.'
            : 'Couldn’t cancel this subscription. Please try again.',
        AppColors.error,
      );
    }
  }

  void _message(String text, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      title: const Text('Coaches'),
    ),
    body: FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            _cached == null) {
          return OfflineAwareLoading(
            onRetry: _refresh,
            skeleton: const ListSkeleton(),
          );
        }
        if (snapshot.hasError && _cached == null) {
          return DataErrorState(error: snapshot.error, onRetry: _refresh);
        }
        final values = snapshot.data ?? _cached!;
        final coaches = values[0] as List<CoachData>;
        final subscription = values[1] as SubscriptionData?;
        final plan = values[2] as PlanAssignment?;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (subscription?.isActive == true)
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 16),
                  color: AppColors.success.withValues(alpha: .14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Active coach subscription'),
                      if (plan?.source != 'coach')
                        const Text(
                          "Subscribed - awaiting your coach's plan. Your AI plan remains active.",
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _cancel,
                          child: const Text('Cancel'),
                        ),
                      ),
                    ],
                  ),
                ),
              if (coaches.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text('No approved coaches yet.'),
                )
              else
                ...coaches.map(
                  (coach) => _CoachCard(
                    coach: coach,
                    subscribed:
                        subscription?.isActive == true &&
                        subscription?.coachId == coach.id,
                    canSubscribe: subscription?.isActive != true,
                    onSubscribe: () => _subscribe(coach),
                    onDetails: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => _CoachDetails(coachId: coach.id),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

String _mediaId(Map<String, dynamic> item, String key) {
  final value = item[key];
  if (value is Map) {
    return (value['id'] ?? value['_id'] ?? value['mediaId'] ?? '').toString();
  }
  return value?.toString() ?? '';
}

class _CoachCard extends StatelessWidget {
  final CoachData coach;
  final bool subscribed;
  final bool canSubscribe;
  final VoidCallback onSubscribe;
  final VoidCallback onDetails;
  const _CoachCard({
    required this.coach,
    required this.subscribed,
    required this.canSubscribe,
    required this.onSubscribe,
    required this.onDetails,
  });
  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.cardBackground,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: AuthenticatedMediaImage(
                  mediaId: coach.profileMediaId,
                  url: coach.profileImage,
                  width: 46,
                  height: 46,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(coach.name),
                    Text('${coach.rating} (${coach.ratingCount})'),
                  ],
                ),
              ),
              if (subscribed)
                const Icon(Icons.verified, color: AppColors.success),
            ],
          ),
          const SizedBox(height: 8),
          Text(coach.bio),
          Wrap(
            spacing: 6,
            children: coach.specialties
                .map((item) => Chip(label: Text(item)))
                .toList(),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onDetails,
                  child: const Text('Profile'),
                ),
              ),
              if (canSubscribe) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onSubscribe,
                    child: const Text('Subscribe'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

class _CoachDetails extends StatefulWidget {
  final String coachId;
  const _CoachDetails({required this.coachId});

  @override
  State<_CoachDetails> createState() => _CoachDetailsState();
}

class _CoachDetailsState extends State<_CoachDetails> {
  late Future<List<dynamic>> _future = _load();

  Future<List<dynamic>> _load() => Future.wait([
    FitGuardRepository.instance.getCoach(widget.coachId),
    FitGuardRepository.instance.getCoachReviews(widget.coachId),
    FitGuardRepository.instance.getCoachTransformations(widget.coachId),
  ]);

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _addReview() async {
    final comment = TextEditingController();
    var rating = 5;
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Review this coach'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: rating,
                decoration: const InputDecoration(labelText: 'Rating'),
                items: List.generate(
                  5,
                  (index) => DropdownMenuItem(
                    value: index + 1,
                    child: Text('${index + 1} stars'),
                  ),
                ),
                onChanged: (value) {
                  if (value != null) setDialogState(() => rating = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: comment,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Comment'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (submit != true) {
      comment.dispose();
      return;
    }
    try {
      await FitGuardRepository.instance.createCoachReview(
        coachId: widget.coachId,
        rating: rating,
        comment: comment.text.trim(),
      );
      await _refresh();
    } catch (error) {
      _message(
        isOfflineError(error)
            ? 'No internet connection. Check your connection and try again.'
            : 'Couldn’t submit your review. Please try again.',
      );
    } finally {
      comment.dispose();
    }
  }

  Future<void> _deleteReview(String id) async {
    try {
      await FitGuardRepository.instance.deleteCoachReview(widget.coachId, id);
      await _refresh();
    } catch (error) {
      _message(
        isOfflineError(error)
            ? 'No internet connection. Check your connection and try again.'
            : 'Couldn’t delete the review. Please try again.',
      );
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const SizedBox(height: 350, child: ListSkeleton(itemCount: 3));
      }
      if (snapshot.hasError) {
        return SizedBox(
          height: 350,
          child: DataErrorState(error: snapshot.error, onRetry: _refresh),
        );
      }
      final coach = snapshot.data![0] as CoachData;
      final reviews = snapshot.data![1] as List<Map<String, dynamic>>;
      final transformations = snapshot.data![2] as List<Map<String, dynamic>>;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .8,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    coach.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Add review',
                  onPressed: _addReview,
                  icon: const Icon(Icons.rate_review_outlined),
                ),
              ],
            ),
            Text(coach.bio),
            const SizedBox(height: 16),
            Text('Reviews (${reviews.length})'),
            ...reviews
                .take(5)
                .map(
                  (review) => ListTile(
                    title: Text((review['comment'] ?? '').toString()),
                    subtitle: Text('${review['rating'] ?? '-'} stars'),
                    trailing: IconButton(
                      tooltip: 'Delete my review',
                      onPressed: () => _deleteReview(
                        (review['id'] ?? review['_id'] ?? '').toString(),
                      ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ),
            Text('Transformations (${transformations.length})'),
            ...transformations
                .take(5)
                .map(
                  (item) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: AuthenticatedMediaImage(
                                  mediaId: _mediaId(item, 'beforeMediaId'),
                                  url: (item['beforeUrl'] ?? '').toString(),
                                  height: 120,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: AuthenticatedMediaImage(
                                  mediaId: _mediaId(item, 'afterMediaId'),
                                  url: (item['afterUrl'] ?? '').toString(),
                                  height: 120,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (item['title'] ?? 'Transformation').toString(),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if ((item['description'] ?? '').toString().isNotEmpty)
                            Text((item['description'] ?? '').toString()),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ),
      );
    },
  );
}
