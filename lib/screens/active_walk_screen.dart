import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/walk_event.dart';
import '../services/crash_service.dart';
import '../services/gps_tracking_service.dart';
import '../services/walk_control_service.dart';
import '../services/walk_history_service.dart';
import '../utils/error_handler.dart';
import 'walk_summary_screen.dart';
import 'walk_chat_screen.dart';
import '../widgets/user_avatar.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';

class ActiveWalkScreen extends StatefulWidget {
  final String walkId;
  final WalkEvent? initialWalk;

  const ActiveWalkScreen({super.key, required this.walkId, this.initialWalk});

  @override
  State<ActiveWalkScreen> createState() => _ActiveWalkScreenState();
}

class _ActiveWalkScreenState extends State<ActiveWalkScreen>
    with SingleTickerProviderStateMixin {
  late final Stream<WalkEvent?> _walkStream;
  WalkEvent? _latestWalk;
  AnimationController? _waveController;
  Timer? _ticker;
  Timer? _trackingPoller;
  late final ValueNotifier<bool> _trackingStatus;

  bool _isEnding = false;
  bool _isConfirming = false;
  bool _isDeclining = false;
  bool _isLeaving = false;
  bool _summaryOpened = false;
  bool _summaryErrorShown = false;
  bool _trackingStartInProgress =
      false; // Lock to prevent duplicate GPS subscriptions

  void _debug(String message) {
    if (kDebugMode) {
      debugPrint('[ActiveWalkScreen:${widget.walkId}] $message');
    }
  }

  @override
  void initState() {
    super.initState();
    _walkStream = WalkControlService.instance.watchWalk(widget.walkId);
    _latestWalk = widget.initialWalk;
    _trackingStatus = ValueNotifier<bool>(
      GPSTrackingService.instance.isTracking(widget.walkId),
    );
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _trackingPoller = Timer.periodic(const Duration(seconds: 2), (_) {
      final isTracking = GPSTrackingService.instance.isTracking(widget.walkId);
      if (_trackingStatus.value != isTracking) {
        _trackingStatus.value = isTracking;
      }
    });
    _ensureTrackingForInitialState();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _trackingPoller?.cancel();
    _trackingStatus.dispose();
    _waveController?.dispose();
    super.dispose();
  }

  void _ensureTicker(WalkEvent? walk) {
    final shouldRun =
        walk != null && walk.status == 'active' && walk.startedAt != null;
    if (!shouldRun) {
      _ticker?.cancel();
      _ticker = null;
      if (walk != null &&
          (walk.status == 'ended' || walk.status == 'cancelled')) {
        _stopTrackingIfNeeded(force: true);
      }
      return;
    }
    if (_ticker != null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
    });
    _startTrackingIfNeeded(walk);
  }

  void _ensureTrackingForInitialState() {
    final walk = _latestWalk;
    if (walk == null) return;
    if (walk.status == 'active') {
      _debug('Initial walk snapshot is active; ensuring tracking is running');
      _startTrackingIfNeeded(walk);
    } else if (walk.status == 'ended' || walk.status == 'cancelled') {
      _debug('Initial walk snapshot is ${walk.status}; forcing tracking stop');
      _stopTrackingIfNeeded(force: true);
    }
  }

  void _startTrackingIfNeeded([WalkEvent? walk]) async {
    // Lock check: prevent concurrent calls
    if (_trackingStartInProgress) {
      _debug('startTrackingIfNeeded skipped - already starting tracking');
      return;
    }

    final resolved = walk ?? _latestWalk;
    if (resolved == null) {
      _debug('startTrackingIfNeeded skipped - walk snapshot unavailable');
      return;
    }
    final isHost = FirebaseAuth.instance.currentUser?.uid == resolved.hostUid;
    if (!isHost) {
      _debug('startTrackingIfNeeded skipped - current user is not the host');
      return;
    }
    if (GPSTrackingService.instance.isTracking(widget.walkId)) {
      _debug('startTrackingIfNeeded skipped - already tracking this walk');
      return;
    }

    // Acquire lock
    _trackingStartInProgress = true;
    _debug('Host is starting GPS tracking for status ${resolved.status}');

    try {
      await GPSTrackingService.instance.startTracking(widget.walkId);
      _debug('GPS tracking started successfully');
    } catch (e) {
      _debug('Error starting GPS tracking: $e');
    } finally {
      // Release lock
      _trackingStartInProgress = false;
    }
  }

  void _stopTrackingIfNeeded({bool force = false}) {
    final walk = _latestWalk;
    final shouldStopForStatus =
        walk != null && (walk.status == 'ended' || walk.status == 'cancelled');
    if (!force && !shouldStopForStatus) {
      return;
    }
    final statusLabel = walk?.status ?? 'unknown';
    _debug('stopTrackingIfNeeded invoked (force=$force, status=$statusLabel)');
    if (GPSTrackingService.instance.isTracking(widget.walkId)) {
      unawaited(GPSTrackingService.instance.stopTracking(widget.walkId));
    } else {
      _debug('stopTrackingIfNeeded skipped - already stopped');
    }
  }

  void _openSummaryIfPossible({WalkEvent? walk, String? overrideWalkId}) {
    if (_summaryOpened) return;
    final resolvedWalk = walk ?? _latestWalk ?? widget.initialWalk;
    String candidateId = '';
    if (overrideWalkId != null && overrideWalkId.isNotEmpty) {
      candidateId = overrideWalkId;
    } else if (resolvedWalk?.firestoreId.isNotEmpty == true) {
      candidateId = resolvedWalk!.firestoreId;
    } else if (resolvedWalk?.id.isNotEmpty == true) {
      candidateId = resolvedWalk!.id;
    } else if (widget.walkId.isNotEmpty) {
      candidateId = widget.walkId;
    }

    if (candidateId.isEmpty) {
      if (!_summaryErrorShown && mounted) {
        _summaryErrorShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Walk summary unavailable right now.')),
        );
      }
      return;
    }

    final summaryId = candidateId;
    final seedWalk = resolvedWalk;
    _summaryOpened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              WalkSummaryScreen(walkId: summaryId, initialWalk: seedWalk),
        ),
      );
    });
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return '\u2014';
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final hours = duration.inHours;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  Future<void> _endWalk() async {
    if (_isEnding) return;
    setState(() => _isEnding = true);
    try {
      _debug(
        'Host requested to end walk; stopping tracking after control update',
      );
      await WalkControlService.instance.endWalk(widget.walkId);
      await GPSTrackingService.instance.stopTracking(widget.walkId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Walk ended. Collecting stats...')),
      );
      _openSummaryIfPossible(
        walk: _latestWalk ?? widget.initialWalk,
        overrideWalkId: widget.walkId,
      );
    } catch (e, st) {
      CrashService.recordError(e, st);
      if (mounted) {
        ErrorHandler.showErrorSnackBar(context, 'Failed to end walk: $e');
      }
    } finally {
      if (mounted) setState(() => _isEnding = false);
    }
  }

  Future<void> _confirmParticipation() async {
    if (_isConfirming) return;
    setState(() => _isConfirming = true);
    try {
      await WalkHistoryService.instance.confirmParticipation(widget.walkId);
      if (GPSTrackingService.instance.isTracking(widget.walkId)) {
        _debug('Participant confirm completed but tracking already active');
      } else {
        _debug('Participant confirmed; starting personal GPS tracking');
        await GPSTrackingService.instance.startTracking(widget.walkId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Great! You\'re marked as walking.')),
      );
    } catch (e, st) {
      CrashService.recordError(e, st);
      if (mounted) {
        ErrorHandler.showErrorSnackBar(
          context,
          'Could not confirm participation: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  Future<void> _declineParticipation() async {
    if (_isDeclining) return;
    setState(() => _isDeclining = true);
    try {
      await WalkHistoryService.instance.declineParticipation(widget.walkId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No worries - we\'ll see you next time.')),
      );
    } catch (e, st) {
      CrashService.recordError(e, st);
      if (mounted) {
        ErrorHandler.showErrorSnackBar(
          context,
          'Unable to decline right now: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _isDeclining = false);
    }
  }

  Future<void> _leaveWalkEarly() async {
    if (_isLeaving) return;
    setState(() => _isLeaving = true);
    try {
      await WalkHistoryService.instance.leaveWalkEarly(widget.walkId);
      if (GPSTrackingService.instance.isTracking(widget.walkId)) {
        _debug('Participant leaving early; stopping personal tracking');
        await GPSTrackingService.instance.stopTracking(widget.walkId);
      } else {
        _debug('Participant leaving early but tracking already stopped');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('You left the walk.')));
    } catch (e, st) {
      CrashService.recordError(e, st);
      if (mounted) {
        ErrorHandler.showErrorSnackBar(context, 'Could not leave walk: $e');
      }
    } finally {
      if (mounted) setState(() => _isLeaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.ink,
      body: StreamBuilder<WalkEvent?>(
        stream: _walkStream,
        initialData: _latestWalk,
        builder: (context, snapshot) {
          final walk = snapshot.data ?? _latestWalk;
          _ensureTicker(walk);
          if (walk != null) {
            _latestWalk = walk;
          }

          if (walk == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final status = walk.status;
          final isEnded = status == 'ended' || status == 'completed';
          if (isEnded) {
            _openSummaryIfPossible(walk: walk);
          }

          final isHost = FirebaseAuth.instance.currentUser?.uid == walk.hostUid;
          final participantState = _participantStateFor(walk);
          final elapsed = _elapsedDuration(walk);
          final showCancelledFallback = status == 'cancelled';

          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _waveController!,
                  builder: (context, _) => CustomPaint(
                    painter: _WavePainter(_waveController!.value),
                  ),
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0x000D171B), Color(0x660D171B)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.md,
                    AppSpace.page,
                    AppSpace.lg,
                  ),
                  child: Column(
                    children: [
                      _buildTopBar(context, walk, status),
                      const SizedBox(height: 16),
                      Expanded(
                        child: showCancelledFallback
                            ? _buildFallback(context, status)
                            : isEnded
                            ? _buildSummaryTransition()
                            : _buildScrollContent(
                                context,
                                walk,
                                elapsed,
                                participantState,
                                isHost,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, WalkEvent walk, String status) {
    final live = status == 'active';
    return Row(
      children: [
        RoundIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Back',
          size: 44,
          background: Colors.white.withValues(alpha: 0.08),
          foreground: Colors.white,
          onTap: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        RoundIconButton(
          icon: Icons.forum_outlined,
          tooltip: 'Open chat',
          size: 44,
          background: Colors.white.withValues(alpha: 0.08),
          foreground: Colors.white,
          onTap: () {
            final resolvedId = walk.firestoreId.isNotEmpty
                ? walk.firestoreId
                : walk.id;
            if (resolvedId.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Unable to open chat right now.')),
              );
              return;
            }
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => WalkChatScreen(
                  walkId: resolvedId,
                  walkTitle: walk.title,
                  memberNames: WalkChatScreen.namesOf(walk),
                ),
              ),
            );
          },
        ),
        const SizedBox(width: AppSpace.sm),
        PillLabel(
          text: live ? '● LIVE' : status.toUpperCase(),
          background: live
              ? AppPalette.lime
              : Colors.white.withValues(alpha: 0.12),
          foreground: live ? AppPalette.ink : Colors.white,
        ),
      ],
    );
  }

  Widget _buildScrollContent(
    BuildContext context,
    WalkEvent walk,
    Duration? elapsed,
    String? participantState,
    bool isHost,
  ) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            walk.title,
            textScaler: AppText.headlineScaler(context),
            style: AppText.display(32, color: Colors.white),
          ),
          const SizedBox(height: 12),
          _buildTrackingChips(context, walk),
          const SizedBox(height: 12),
          _buildMetricsCard(context, walk, elapsed),
          const SizedBox(height: AppSpace.xl),
          _buildParticipantsSection(context, walk),
          const SizedBox(height: AppSpace.xl),
          if (isHost)
            _buildHostControls(context, walk)
          else
            _buildParticipantControls(context, walk, participantState),
        ],
      ),
    );
  }

  Widget _buildTrackingChips(BuildContext context, WalkEvent walk) {
    final isHost = FirebaseAuth.instance.currentUser?.uid == walk.hostUid;
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: _trackingStatus,
          builder: (context, isTracking, _) {
            return _StatusChip(
              icon: Icons.gps_fixed,
              label: isTracking ? 'Recording route' : 'Route not recording',
              description: isTracking
                  ? 'Your walk is being tracked'
                  : isHost
                  ? 'Starts when the walk starts'
                  : 'Starts when you check in',
            );
          },
        ),
        _StatusChip(
          icon: Icons.timer_outlined,
          label: walk.startedAt != null
              ? 'Started ${TimeOfDay.fromDateTime(walk.startedAt!).format(context)}'
              : 'Waiting for start',
          description: walk.startedAt != null
              ? 'Timer running'
              : 'The host starts the walk',
        ),
      ],
    );
  }

  double? _resolveDistanceKm(WalkEvent walk) {
    final storedDistance = walk.actualDistanceKm;
    if (storedDistance != null && storedDistance > 0) {
      return storedDistance;
    }
    final liveRoute = GPSTrackingService.instance.getCurrentRoute(
      widget.walkId,
    );
    if (liveRoute.length < 2) {
      return null;
    }
    return _distanceFromRoute(liveRoute);
  }

  double? _distanceFromRoute(List<Map<String, dynamic>> route) {
    double meters = 0;
    for (var i = 1; i < route.length; i++) {
      final prev = route[i - 1];
      final curr = route[i];
      final prevLat = (prev['latitude'] as num?)?.toDouble();
      final prevLng = (prev['longitude'] as num?)?.toDouble();
      final currLat = (curr['latitude'] as num?)?.toDouble();
      final currLng = (curr['longitude'] as num?)?.toDouble();
      if (prevLat == null ||
          prevLng == null ||
          currLat == null ||
          currLng == null) {
        continue;
      }
      meters += _haversineMeters(prevLat, prevLng, currLat, currLng);
    }
    if (meters <= 0) {
      return null;
    }
    return meters / 1000;
  }

  double _haversineMeters(double lat1, double lng1, double lat2, double lng2) {
    const earthRadius = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * (math.pi / 180);

  String _paceDisplay(WalkEvent walk) {
    final averageSpeed = walk.averageSpeed;
    if (averageSpeed == null || averageSpeed <= 0) {
      return '\u2014';
    }
    final speedKmh = averageSpeed * 1.60934;
    if (speedKmh <= 0) {
      return '\u2014';
    }
    final minutesPerKm = 60 / speedKmh;
    var minutes = minutesPerKm.floor();
    var seconds = ((minutesPerKm - minutes) * 60).round();
    if (seconds == 60) {
      minutes += 1;
      seconds = 0;
    }
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss /km';
  }

  Duration? _elapsedDuration(WalkEvent walk) {
    final started = walk.startedAt;
    if (started == null) return null;
    final hasEnded = walk.status == 'ended' || walk.status == 'cancelled';
    final comparisonPoint = hasEnded && walk.completedAt != null
        ? walk.completedAt!
        : DateTime.now();
    final elapsed = comparisonPoint.difference(started);
    if (elapsed.isNegative) {
      return null;
    }
    return elapsed;
  }

  Widget _buildMetricsCard(
    BuildContext context,
    WalkEvent walk,
    Duration? elapsed,
  ) {
    final distanceKm = _resolveDistanceKm(walk);
    final distanceDisplay = (distanceKm != null && distanceKm > 0)
        ? distanceKm.toStringAsFixed(2)
        : '\u2014';
    final durationText = _formatDuration(elapsed);
    final paceDisplay = _paceDisplay(walk);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpace.radiusCard),
        color: AppPalette.lime,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DISTANCE',
            style: AppText.body(
              13,
              color: AppPalette.ink,
              weight: FontWeight.w800,
            ).copyWith(letterSpacing: 0.8),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  distanceDisplay,
                  textScaler: AppText.headlineScaler(context),
                  style: AppText.display(64, color: AppPalette.ink),
                ),
                const SizedBox(width: AppSpace.sm),
                Text(
                  'km',
                  style: AppText.body(
                    20,
                    color: AppPalette.ink,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              _MetricChip(label: 'Time', value: durationText),
              _MetricChip(label: 'Pace', value: paceDisplay),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantsSection(BuildContext context, WalkEvent walk) {
    final data = _buildParticipantTiles(walk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Walkers',
              textScaler: AppText.headlineScaler(context),
              style: AppText.display(24, color: Colors.white),
            ),
            Text(
              '${data.length} here',
              style: AppText.body(14, color: Colors.white70),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (data.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(AppSpace.radiusCard),
            ),
            child: Text(
              'No one has joined yet. Invite friends or wait for walkers to check in.',
              style: AppText.body(14, color: Colors.white70),
            ),
          )
        else
          Column(
            children: data.map((tile) => _ParticipantTile(tile: tile)).toList(),
          ),
      ],
    );
  }

  Widget _buildHostControls(BuildContext context, WalkEvent walk) {
    final isActive = walk.status == 'active';
    return PillButton(
      label: _isEnding ? 'Ending…' : 'End walk',
      icon: Icons.flag_rounded,
      expand: true,
      dark: false,
      busy: _isEnding,
      onPressed: isActive && !_isEnding ? _endWalk : null,
    );
  }

  Widget _buildParticipantControls(
    BuildContext context,
    WalkEvent walk,
    String? participantState,
  ) {
    final isActive = walk.status == 'active';
    final needsConfirmation = isActive && participantState == 'joined';
    final canLeave = isActive && participantState == 'confirmed';

    if (!needsConfirmation && !canLeave) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (needsConfirmation) ...[
          PillButton(
            label: _isConfirming ? 'Checking in…' : "I'm here",
            icon: Icons.check_circle_rounded,
            expand: true,
            dark: false,
            busy: _isConfirming,
            onPressed: _isConfirming ? null : _confirmParticipation,
          ),
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
            ),
            onPressed: _isDeclining ? null : _declineParticipation,
            icon: const Icon(Icons.close_rounded),
            label: Text(_isDeclining ? 'Declining…' : "I can't make it"),
          ),
        ],
        if (canLeave)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.coral,
              side: const BorderSide(color: AppPalette.coral),
            ),
            onPressed: _isLeaving ? null : _leaveWalkEarly,
            icon: const Icon(Icons.exit_to_app_rounded),
            label: Text(_isLeaving ? 'Leaving…' : 'Leave walk'),
          ),
      ],
    );
  }

  Widget _buildFallback(BuildContext context, String status) {
    final message = status == 'cancelled'
        ? 'This walk was cancelled by the host.'
        : 'Walk completed! Summary will be available shortly.';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: status == 'cancelled' ? AppPalette.coral : AppPalette.lime,
              shape: BoxShape.circle,
            ),
            child: Icon(
              status == 'cancelled'
                  ? Icons.event_busy_rounded
                  : Icons.celebration_rounded,
              color: AppPalette.ink,
              size: 34,
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            message,
            textAlign: TextAlign.center,
            textScaler: AppText.headlineScaler(context),
            style: AppText.display(24, color: Colors.white),
          ),
          const SizedBox(height: AppSpace.xl),
          PillButton(
            label: 'Back to home',
            dark: false,
            onPressed: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryTransition() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          CircularProgressIndicator(color: AppPalette.lime),
          SizedBox(height: 16),
          Text(
            'Preparing your walk summary…',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<_ParticipantTileData> _buildParticipantTiles(WalkEvent walk) {
    final map = walk.participantStates;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final joinedPhotos = <String, String>{};
    final joinedNames = <String, String>{};
    for (var i = 0; i < walk.joinedUserUids.length; i++) {
      final userId = walk.joinedUserUids[i];
      final name = i < walk.joinedUserNames.length
          ? walk.joinedUserNames[i]
          : null;
      final photo = i < walk.joinedUserPhotoUrls.length
          ? walk.joinedUserPhotoUrls[i]
          : null;
      if (userId.isNotEmpty && name != null && name.trim().isNotEmpty) {
        joinedNames[userId] = name;
      }
      if (userId.isNotEmpty && photo != null) {
        joinedPhotos[userId] = photo;
      }
    }

    final List<_ParticipantTileData> tiles = [];
    final hostState = map[walk.hostUid] ?? 'confirmed';
    tiles.add(
      _ParticipantTileData(
        userId: walk.hostUid,
        displayName: walk.hostName ?? 'Host',
        state: hostState,
        photoUrl: walk.hostPhotoUrl,
        isHost: true,
        isCurrentUser: uid == walk.hostUid,
      ),
    );

    map.forEach((userId, state) {
      if (userId == walk.hostUid) return;
      tiles.add(
        _ParticipantTileData(
          userId: userId,
          displayName: joinedNames[userId] ?? _friendlyName(userId),
          state: state,
          photoUrl: joinedPhotos[userId],
          isCurrentUser: uid == userId,
        ),
      );
    });

    for (final userId in walk.joinedUserUids) {
      if (userId == walk.hostUid) continue;
      if (map.containsKey(userId)) continue;
      tiles.add(
        _ParticipantTileData(
          userId: userId,
          displayName: joinedNames[userId] ?? _friendlyName(userId),
          state: 'joined',
          photoUrl: joinedPhotos[userId],
          isCurrentUser: uid == userId,
        ),
      );
    }

    return tiles;
  }

  String _friendlyName(String userId) {
    if (userId.length <= 6) return userId;
    return 'User ${userId.substring(0, 6)}';
  }

  String? _participantStateFor(WalkEvent walk) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return walk.participantStates[uid];
  }
}

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;

  const _StatusChip({
    required this.icon,
    required this.label,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: 0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppPalette.lime, size: 20),
          const SizedBox(width: AppSpace.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppText.body(
                    14,
                    color: Colors.white,
                    weight: FontWeight.w800,
                  ),
                ),
                Text(
                  description,
                  style: AppText.body(12, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _MetricChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpace.radiusPill),
        color: AppPalette.ink.withValues(alpha: 0.1),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: AppText.body(14, color: AppPalette.ink),
            ),
            TextSpan(
              text: value,
              style: AppText.body(
                14,
                color: AppPalette.ink,
                weight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParticipantTileData {
  final String userId;
  final String displayName;
  final String state;
  final String? photoUrl;
  final bool isHost;
  final bool isCurrentUser;

  _ParticipantTileData({
    required this.userId,
    required this.displayName,
    required this.state,
    this.photoUrl,
    this.isHost = false,
    this.isCurrentUser = false,
  });
}

class _ParticipantTile extends StatelessWidget {
  final _ParticipantTileData tile;

  const _ParticipantTile({required this.tile});

  Color _badgeColor(String state) {
    switch (state) {
      case 'confirmed':
        return AppPalette.lime;
      case 'joined':
        return AppPalette.blue;
      case 'left':
      case 'declined':
        return AppPalette.coral;
      default:
        return Colors.white24;
    }
  }

  String _badgeLabel(String state) {
    switch (state) {
      case 'confirmed':
        return 'Here';
      case 'joined':
        return 'On the way';
      case 'left':
        return 'Left';
      case 'declined':
        return 'Declined';
      case 'invited':
        return 'Invited';
      default:
        return state;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badge = _badgeColor(tile.state);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: 0.06),
      ),
      child: Row(
        children: [
          UserAvatar(
            radius: 22,
            name: tile.displayName,
            photoUrl: tile.photoUrl,
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(
                    15,
                    color: Colors.white,
                    weight: FontWeight.w800,
                  ),
                ),
                Text(
                  [
                    if (tile.isHost) 'Host',
                    if (tile.isCurrentUser) 'You',
                  ].join(' · '),
                  style: AppText.body(12, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: badge,
              borderRadius: BorderRadius.circular(AppSpace.radiusPill),
            ),
            child: Text(
              _badgeLabel(tile.state),
              style: AppText.body(
                12,
                color: badge == Colors.white24 ? Colors.white : AppPalette.ink,
                weight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final double progress;

  _WavePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        colors: [Color(0xFF142228), Color(0xFF1B2E35)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final path = Path();
    final waveHeight = 18.0;
    final yOffset = size.height * 0.35;
    path.moveTo(0, size.height);
    path.lineTo(0, yOffset);

    for (double x = 0; x <= size.width; x++) {
      final radians = (x / size.width * 2 * math.pi) + (progress * 2 * math.pi);
      final y = waveHeight * math.sin(radians) + yOffset;
      path.lineTo(x, y);
    }

    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
