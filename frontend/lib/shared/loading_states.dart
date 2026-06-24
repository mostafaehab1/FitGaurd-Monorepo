import 'dart:async';

import 'package:fit_guard_app/Core/connectivity/connectivity_controller.dart';
import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:flutter/material.dart';

class ConnectivityBannerHost extends StatefulWidget {
  final Widget child;
  const ConnectivityBannerHost({super.key, required this.child});

  @override
  State<ConnectivityBannerHost> createState() => _ConnectivityBannerHostState();
}

class _ConnectivityBannerHostState extends State<ConnectivityBannerHost> {
  final _connectivity = ConnectivityController.instance;
  Timer? _onlineTimer;
  bool _showOnline = false;
  bool? _wasOffline;

  @override
  void initState() {
    super.initState();
    _wasOffline = _connectivity.isOffline;
    _connectivity.addListener(_handleConnectivity);
  }

  void _handleConnectivity() {
    final offline = _connectivity.isOffline;
    if (_wasOffline == true && !offline) {
      _onlineTimer?.cancel();
      setState(() => _showOnline = true);
      _onlineTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _showOnline = false);
      });
    } else if (offline && mounted) {
      _onlineTimer?.cancel();
      setState(() => _showOnline = false);
    }
    _wasOffline = offline;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _onlineTimer?.cancel();
    _connectivity.removeListener(_handleConnectivity);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offline = _connectivity.isOffline;
    final visible = offline || _showOnline;
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: IgnorePointer(
              ignoring: !visible,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                offset: visible ? Offset.zero : const Offset(0, -1.2),
                child: AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.all(10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: offline ? AppColors.error : AppColors.success,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x26000000),
                            blurRadius: 14,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            offline
                                ? Icons.wifi_off_rounded
                                : Icons.wifi_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            offline ? 'You’re offline' : 'Back online',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AppShimmer extends StatefulWidget {
  final Widget child;
  const AppShimmer({super.key, required this.child});

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) => ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [Color(0xFFE8EBF0), Color(0xFFF7F8FA), Color(0xFFE8EBF0)],
        stops: const [0.25, 0.5, 0.75],
        transform: _SlidingGradientTransform(_controller.value),
      ).createShader(bounds),
      child: child,
    ),
  );
}

class _SlidingGradientTransform extends GradientTransform {
  final double value;
  const _SlidingGradientTransform(this.value);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * (value * 2 - 1), 0, 0);
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE8EBF0),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonPage(
    children: [
      const Row(
        children: [
          SkeletonBox(width: 48, height: 48, radius: 24),
          SizedBox(width: 12),
          Expanded(child: _SkeletonLines(short: true)),
        ],
      ),
      const SizedBox(height: 24),
      const SkeletonBox(height: 150),
      const SizedBox(height: 24),
      const SkeletonBox(width: 130, height: 20),
      const SizedBox(height: 12),
      Row(
        children: List.generate(
          3,
          (index) => const Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: 8),
              child: SkeletonBox(height: 126),
            ),
          ),
        ),
      ),
      const SizedBox(height: 24),
      const Row(
        children: [
          Expanded(child: SkeletonBox(height: 132)),
          SizedBox(width: 10),
          Expanded(child: SkeletonBox(height: 132)),
        ],
      ),
    ],
  );
}

class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonPage(
    children: [
      const SkeletonBox(height: 110),
      const SizedBox(height: 22),
      const SkeletonBox(width: 120, height: 20),
      const SizedBox(height: 12),
      const _ProfileRowsSkeleton(),
      const SizedBox(height: 18),
      const _ProfileRowsSkeleton(rows: 3),
    ],
  );
}

class PlanSkeleton extends StatelessWidget {
  const PlanSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonPage(
    children: [
      const SkeletonBox(height: 150),
      const SizedBox(height: 20),
      ...List.generate(
        4,
        (index) => const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: SkeletonBox(height: 92),
        ),
      ),
    ],
  );
}

class ListSkeleton extends StatelessWidget {
  final int itemCount;
  final bool showHeader;
  const ListSkeleton({super.key, this.itemCount = 6, this.showHeader = false});

  @override
  Widget build(BuildContext context) => _SkeletonPage(
    children: [
      if (showHeader) ...[
        const SkeletonBox(height: 48),
        const SizedBox(height: 18),
      ],
      ...List.generate(
        itemCount,
        (index) => const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: SkeletonBox(height: 82),
        ),
      ),
    ],
  );
}

class OfflineAwareLoading extends StatefulWidget {
  final Widget skeleton;
  final Future<void> Function() onRetry;
  const OfflineAwareLoading({
    super.key,
    required this.skeleton,
    required this.onRetry,
  });

  @override
  State<OfflineAwareLoading> createState() => _OfflineAwareLoadingState();
}

class _OfflineAwareLoadingState extends State<OfflineAwareLoading> {
  final _connectivity = ConnectivityController.instance;
  Timer? _timer;
  bool _delayElapsed = false;

  @override
  void initState() {
    super.initState();
    _connectivity.addListener(_changed);
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _delayElapsed = true);
    });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    _connectivity.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_delayElapsed && _connectivity.isOffline) {
      return NoInternetState(onRetry: widget.onRetry);
    }
    return widget.skeleton;
  }
}

class _SkeletonPage extends StatelessWidget {
  final List<Widget> children;
  const _SkeletonPage({required this.children});

  @override
  Widget build(BuildContext context) => AppShimmer(
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: children,
    ),
  );
}

class _SkeletonLines extends StatelessWidget {
  final bool short;
  const _SkeletonLines({this.short = false});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SkeletonBox(width: short ? 150 : null, height: 18),
      const SizedBox(height: 8),
      SkeletonBox(width: short ? 100 : null, height: 12),
    ],
  );
}

class _ProfileRowsSkeleton extends StatelessWidget {
  final int rows;
  const _ProfileRowsSkeleton({this.rows = 5});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE8EBF0)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: List.generate(
        rows,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: index == rows - 1 ? 0 : 18),
          child: const Row(
            children: [
              SkeletonBox(width: 22, height: 22),
              SizedBox(width: 12),
              Expanded(child: SkeletonBox(height: 14)),
              SizedBox(width: 30),
              SkeletonBox(width: 72, height: 14),
            ],
          ),
        ),
      ),
    ),
  );
}

class NoInternetState extends StatefulWidget {
  final Future<void> Function() onRetry;
  const NoInternetState({super.key, required this.onRetry});

  @override
  State<NoInternetState> createState() => _NoInternetStateState();
}

class _NoInternetStateState extends State<NoInternetState> {
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    await ConnectivityController.instance.recheck();
    try {
      await widget.onRetry();
    } catch (_) {
      // The parent error state remains visible and offers another retry.
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              size: 31,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'No internet connection',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 7),
          const Text(
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _retrying ? null : _retry,
            icon: _retrying
                ? const SizedBox.square(
                    dimension: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class DataErrorState extends StatelessWidget {
  final Object? error;
  final Future<void> Function() onRetry;
  final String title;
  const DataErrorState({
    super.key,
    required this.error,
    required this.onRetry,
    this.title = 'Couldn’t load this page',
  });

  @override
  Widget build(BuildContext context) {
    if (isOfflineError(error)) return NoInternetState(onRetry: onRetry);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sync_problem_rounded, size: 44),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text(
              'Please try again in a moment.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                try {
                  await onRetry();
                } catch (_) {
                  // FutureBuilder keeps this state visible for another retry.
                }
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class InlineOfflineError extends StatelessWidget {
  const InlineOfflineError({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.08),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.28)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Row(
      children: [
        Icon(Icons.wifi_off_rounded, color: AppColors.error, size: 20),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'No internet connection. Check your connection and try again.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

bool isOfflineError(Object? error) =>
    ConnectivityController.instance.isOffline ||
    error is ApiError && error.networkError;
