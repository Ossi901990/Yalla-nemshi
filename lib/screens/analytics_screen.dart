import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/analytics_summary.dart';
import '../services/analytics_service.dart';
import '../services/friend_profile_service.dart';
import '../services/friends_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  static const routeName = '/analytics';

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final AnalyticsService _analyticsService = AnalyticsService.instance;
  final FriendsService _friendsService = FriendsService();
  final DateFormat _rangeFormat = DateFormat('MMM d, yyyy');

  AnalyticsPreset _preset = AnalyticsPreset.last7Days;
  late DateTimeRange _range;
  Future<MyAnalyticsSummary>? _mySummaryFuture;
  Future<FriendAnalyticsSummary>? _friendSummaryFuture;
  bool _loadingFriends = true;
  List<FriendOption> _friends = const [];
  String? _selectedFriendId;

  @override
  void initState() {
    super.initState();
    _range = _rangeForPreset(_preset);
    _refreshMySummary();
    _loadFriends();
  }

  Future<void> _loadFriends() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        setState(() {
          _friends = const [];
          _loadingFriends = false;
        });
        return;
      }
      final friendIds = await _friendsService.getFriends(uid);
      final options = <FriendOption>[];
      for (final friendId in friendIds) {
        final profile = await FriendProfileService.fetchProfile(friendId);
        final name = profile?.displayName ?? 'Friend';
        options.add(FriendOption(uid: friendId, displayName: name));
      }
      if (!mounted) return;
      setState(() {
        _friends = options;
        _loadingFriends = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _friends = const [];
        _loadingFriends = false;
      });
    }
  }

  void _refreshMySummary() {
    setState(() {
      _mySummaryFuture = _analyticsService.getMyAnalyticsSummary(
        start: _range.start,
        end: _range.end,
      );
    });
    if (_selectedFriendId != null) {
      _refreshFriendSummary(_selectedFriendId!);
    }
  }

  void _refreshFriendSummary(String friendId) {
    setState(() {
      _friendSummaryFuture = _analyticsService.getFriendAnalyticsSummary(
        friendUid: friendId,
        start: _range.start,
        end: _range.end,
      );
    });
  }

  void _onPresetSelected(AnalyticsPreset preset) {
    setState(() {
      _preset = preset;
      _range = _rangeForPreset(preset);
    });
    _refreshMySummary();
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      initialDateRange: _range,
    );
    if (picked == null) return;
    setState(() {
      _preset = AnalyticsPreset.custom;
      _range = picked;
    });
    _refreshMySummary();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppPage(
      title: 'Analytics',
      subtitle:
          '${_rangeFormat.format(_range.start)} – '
          '${_rangeFormat.format(_range.end)}',
      body: FutureBuilder<MyAnalyticsSummary>(
        future: _mySummaryFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.page),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Couldn't load your stats",
                      textAlign: TextAlign.center,
                      textScaler: AppText.headlineScaler(context),
                      style: AppText.display(22, color: p.text),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      'Check your connection and try again.',
                      textAlign: TextAlign.center,
                      style: AppText.body(15, color: p.textMuted),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    PillButton(
                      label: 'Try again',
                      dark: false,
                      onPressed: _refreshMySummary,
                    ),
                  ],
                ),
              ),
            );
          }

          final summary =
              snapshot.data ??
              const MyAnalyticsSummary(
                totalWalks: 0,
                totalDistanceKm: 0,
                totalMinutes: 0,
                dailyBuckets: [],
                averagePaceMinutesPerKm: null,
                averageSpeedKmh: null,
                maxSpeedKmh: null,
              );

          return RefreshIndicator(
            onRefresh: () async => _refreshMySummary(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.xxl,
              ),
              children: [
                _buildDateRangeSection(),
                const SizedBox(height: AppSpace.xl),
                _buildMyStatsCard(summary),
                const SizedBox(height: AppSpace.xl),
                _buildCharts(summary),
                const SizedBox(height: AppSpace.xl),
                _buildComparisonSection(summary),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Presets as chips; "Custom" opens the date-range picker.
  Widget _buildDateRangeSection() {
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final preset in AnalyticsPreset.values)
          ChoiceChip(
            label: Text(_presetLabel(preset)),
            selected: _preset == preset,
            showCheckmark: false,
            onSelected: (_) {
              if (preset == AnalyticsPreset.custom) {
                _pickCustomRange();
              } else {
                _onPresetSelected(preset);
              }
            },
          ),
      ],
    );
  }

  Widget _buildMyStatsCard(MyAnalyticsSummary summary) {
    final tiles = [
      _StatTile(
        label: 'Walks',
        value: summary.totalWalks.toString(),
        color: AppPalette.lime,
      ),
      _StatTile(
        label: 'Distance',
        value: _formatDistance(summary.totalDistanceKm),
        color: AppPalette.coral,
      ),
      _StatTile(
        label: 'Time walking',
        value: _formatMinutes(summary.totalMinutes),
        color: AppPalette.blue,
      ),
      _StatTile(
        label: 'Average pace',
        value: _formatPace(summary.averagePaceMinutesPerKm),
        color: AppPalette.teal,
      ),
      _StatTile(
        label: 'Average speed',
        value: _formatSpeed(summary.averageSpeedKmh),
        color: AppPalette.peach,
      ),
      _StatTile(
        label: 'Top speed',
        value: _formatSpeed(summary.maxSpeedKmh),
        color: AppPalette.blue.withValues(alpha: 0.55),
      ),
    ];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Your stats'),
        LayoutBuilder(
          builder: (context, c) {
            const gap = AppSpace.md;
            var width = (c.maxWidth - gap) / 2;
            if (width < 140 * scale) width = c.maxWidth;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final t in tiles) SizedBox(width: width, child: t),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildCharts(MyAnalyticsSummary summary) {
    final buckets = summary.dailyBuckets;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Distance per day'),
        AppCard(
          child: _AnalyticsBarChart(
            buckets: buckets,
            color: AppPalette.lime,
            valueBuilder: (bucket) => bucket.distanceKm,
            valueFormatter: (v) => v.toStringAsFixed(1),
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        const SectionHeader(title: 'Walks per day'),
        AppCard(
          child: _AnalyticsBarChart(
            buckets: buckets,
            color: AppPalette.blue,
            valueBuilder: (bucket) => bucket.walkCount.toDouble(),
            valueFormatter: (value) => value.toStringAsFixed(0),
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonSection(MyAnalyticsSummary mySummary) {
    final p = AppPalette.of(context);
    String? friendName;
    for (final f in _friends) {
      if (f.uid == _selectedFriendId) friendName = f.displayName;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Compare with a friend'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_loadingFriends)
                const LinearProgressIndicator()
              else if (_friends.isEmpty)
                Text(
                  'Add friends to compare your progress.',
                  style: AppText.body(15, color: p.textMuted),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _selectedFriendId,
                  isExpanded: true,
                  items: _friends
                      .map(
                        (option) => DropdownMenuItem<String>(
                          value: option.uid,
                          child: Text(
                            option.displayName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() => _selectedFriendId = value);
                    if (value != null) _refreshFriendSummary(value);
                  },
                  decoration: const InputDecoration(labelText: 'Friend'),
                ),
              if (_selectedFriendId != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.lg),
                  child: FutureBuilder<FriendAnalyticsSummary>(
                    future: _friendSummaryFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Text(
                          "Couldn't load the comparison right now.",
                          style: AppText.body(15, color: p.textMuted),
                        );
                      }
                      final friendSummary = snapshot.data;
                      if (friendSummary == null || !friendSummary.hasData) {
                        return Text(
                          'No walks to compare for this friend yet.',
                          style: AppText.body(15, color: p.textMuted),
                        );
                      }
                      final them = friendName ?? 'Friend';
                      return Column(
                        children: [
                          _ComparisonRow(
                            label: 'Distance',
                            friendLabel: them,
                            myValue: _formatDistance(mySummary.totalDistanceKm),
                            friendValue: _formatDistance(
                              friendSummary.totalDistanceKm,
                            ),
                          ),
                          _ComparisonRow(
                            label: 'Walks',
                            friendLabel: them,
                            myValue: mySummary.totalWalks.toString(),
                            friendValue: friendSummary.totalWalks.toString(),
                          ),
                          _ComparisonRow(
                            label: 'Average pace',
                            friendLabel: them,
                            myValue: _formatPace(
                              mySummary.averagePaceMinutesPerKm,
                            ),
                            friendValue: _formatPace(
                              friendSummary.averagePaceMinutesPerKm,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  DateTimeRange _rangeForPreset(AnalyticsPreset preset) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case AnalyticsPreset.last7Days:
        return DateTimeRange(
          start: todayStart.subtract(const Duration(days: 6)),
          end: _endOfDay(todayStart),
        );
      case AnalyticsPreset.last30Days:
        return DateTimeRange(
          start: todayStart.subtract(const Duration(days: 29)),
          end: _endOfDay(todayStart),
        );
      case AnalyticsPreset.thisMonth:
        final start = DateTime(now.year, now.month, 1);
        return DateTimeRange(start: start, end: _endOfDay(todayStart));
      case AnalyticsPreset.lastMonth:
        final start = DateTime(now.year, now.month - 1, 1);
        final end = DateTime(now.year, now.month, 0, 23, 59, 59, 999);
        return DateTimeRange(start: start, end: end);
      case AnalyticsPreset.custom:
        return DateTimeRange(
          start: todayStart.subtract(const Duration(days: 6)),
          end: _endOfDay(todayStart),
        );
    }
  }

  String _presetLabel(AnalyticsPreset preset) {
    switch (preset) {
      case AnalyticsPreset.last7Days:
        return 'Last 7 days';
      case AnalyticsPreset.last30Days:
        return 'Last 30 days';
      case AnalyticsPreset.thisMonth:
        return 'This month';
      case AnalyticsPreset.lastMonth:
        return 'Last month';
      case AnalyticsPreset.custom:
        return 'Custom';
    }
  }

  String _formatDistance(double value) => '${value.toStringAsFixed(1)} km';

  String _formatMinutes(double minutes) {
    if (minutes <= 0) return '0 min';
    final hours = minutes ~/ 60;
    final mins = (minutes % 60).round();
    if (hours <= 0) {
      return '$mins min';
    }
    return '${hours}h ${mins}m';
  }

  String _formatPace(double? pace) {
    if (pace == null || pace.isNaN || pace.isInfinite || pace <= 0) {
      return '–';
    }
    var minutes = pace.floor();
    var seconds = ((pace - minutes) * 60).round();
    if (seconds == 60) {
      minutes += 1;
      seconds = 0;
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')} /km';
  }

  String _formatSpeed(double? speed) {
    if (speed == null || speed.isNaN || speed.isInfinite) return '–';
    return '${speed.toStringAsFixed(1)} km/h';
  }

  DateTime _endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59, 999);
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: color,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              textScaler: AppText.headlineScaler(context),
              style: AppText.display(26, color: AppPalette.ink),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.body(
              14,
              color: AppPalette.ink,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsBarChart extends StatelessWidget {
  const _AnalyticsBarChart({
    required this.buckets,
    required this.color,
    required this.valueBuilder,
    required this.valueFormatter,
  });

  final List<DailyAnalyticsBucket> buckets;
  final Color color;
  final double Function(DailyAnalyticsBucket) valueBuilder;
  final String Function(double) valueFormatter;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final values = buckets.map(valueBuilder).toList();
    final maxValue = values.fold<double>(0, math.max);
    if (buckets.isEmpty || maxValue <= 0) {
      return Text(
        'No walks in this period yet.',
        style: AppText.body(15, color: p.textMuted),
      );
    }

    // Label text is kept small and unscaled so the chart keeps its shape.
    final labelStyle = AppText.body(
      11,
      color: p.textMuted,
      weight: FontWeight.w700,
    );
    const chartHeight = 170.0;
    const maxBarHeight = chartHeight - 52; // room for value + day labels
    const barWidth = 24.0;

    return SizedBox(
      height: chartHeight,
      child: MediaQuery.withNoTextScaling(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: buckets.length,
          separatorBuilder: (context, index) =>
              const SizedBox(width: AppSpace.sm),
          itemBuilder: (context, index) {
            final bucket = buckets[index];
            final value = values[index];
            final showLabel = buckets.length <= 10 || index.isEven;
            return SizedBox(
              width: barWidth + 8,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (value > 0)
                    Text(
                      valueFormatter(value),
                      style: labelStyle,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                    ),
                  const SizedBox(height: 4),
                  Container(
                    width: barWidth,
                    height: math.max(4, maxBarHeight * value / maxValue),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: value > 0 ? color : p.surfaceMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    showLabel ? bucket.label : '',
                    style: labelStyle,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.friendLabel,
    required this.myValue,
    required this.friendValue,
  });

  final String label;
  final String friendLabel;
  final String myValue;
  final String friendValue;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppText.body(14, color: p.text, weight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Expanded(
                child: _ComparisonValueTile(
                  label: 'You',
                  value: myValue,
                  color: AppPalette.lime,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: _ComparisonValueTile(
                  label: friendLabel,
                  value: friendValue,
                  color: AppPalette.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComparisonValueTile extends StatelessWidget {
  const _ComparisonValueTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: color,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(
              12,
              color: AppPalette.ink,
              weight: FontWeight.w700,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppText.body(
                17,
                color: AppPalette.ink,
                weight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum AnalyticsPreset { last7Days, last30Days, thisMonth, lastMonth, custom }
