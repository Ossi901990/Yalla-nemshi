import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/walk_event.dart';
import '../services/review_service.dart';
import '../services/crash_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_frame.dart' show AuthError;
import '../widgets/ui/ui_kit.dart';

/// Custom exception for timeout errors
class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);

  @override
  String toString() => message;
}

class ReviewWalkScreen extends StatefulWidget {
  static const routeName = '/review-walk';

  final WalkEvent walk;
  final String? userId;
  final String? userName;

  const ReviewWalkScreen({
    super.key,
    required this.walk,
    this.userId,
    this.userName,
  });

  @override
  State<ReviewWalkScreen> createState() => _ReviewWalkScreenState();
}

class _ReviewWalkScreenState extends State<ReviewWalkScreen> {
  final _reviewController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  double _rating = 5.0;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      final userId = widget.userId ?? currentUser.uid;
      final userName =
          widget.userName ?? currentUser.displayName ?? 'Anonymous';

      final walkId = widget.walk.firestoreId.isNotEmpty
          ? widget.walk.firestoreId
          : widget.walk.id;
      final isHostReviewer = widget.walk.hostUid == userId;

      // Prevent duplicate reviews per user per walk
      final hasReviewed = await ReviewService.userAlreadyReviewed(
        walkId,
        userId,
      ).timeout(const Duration(seconds: 10));
      if (hasReviewed) {
        setState(() {
          _errorMessage = 'You have already reviewed this walk.';
          _isLoading = false;
        });
        return;
      }

      await ReviewService.addReview(
        walkId: walkId,
        hostUid: widget.walk.hostUid,
        userId: userId,
        userName: userName,
        userProfileUrl: currentUser.photoURL,
        walkRating: _rating,
        hostRating: isHostReviewer ? null : _rating,
        reviewText: _reviewController.text.trim(),
        leftEarly: false,
        reviewerIsHost: isHostReviewer,
      ).timeout(const Duration(seconds: 15));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Thank you for your review!'),
          duration: Duration(seconds: 2),
        ),
      );

      Navigator.of(
        context,
      ).pop(true); // Return true to indicate review was added
    } catch (e) {
      String message = 'Failed to submit review. Please try again.';

      if (e is TimeoutException) {
        message = 'Request timed out. Please check your internet connection.';
      }

      setState(() {
        _errorMessage = message;
        _isLoading = false;
      });

      CrashService.recordError(
        e,
        StackTrace.current,
        reason: 'ReviewWalkScreen._submitReview',
      );
    }
  }

  String? _validateReview(String? value) {
    // Text is optional (the rules allow none); just keep it short.
    if (value != null && value.length > 500) {
      return 'Please keep it under 500 characters';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final walk = widget.walk;
    final place = (walk.meetingPlaceName ?? walk.city ?? '').trim();
    final isHost = walk.hostUid == (widget.userId ?? _currentUidOrNull());

    return AppPage(
      title: 'Review walk',
      bottomBar: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.md,
          AppSpace.page,
          AppSpace.md,
        ),
        decoration: BoxDecoration(
          color: p.background,
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: PillButton(
          label: 'Submit review',
          expand: true,
          dark: false,
          busy: _isLoading,
          onPressed: _isLoading ? null : _submitReview,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.sm,
            AppSpace.page,
            AppSpace.xxl,
          ),
          children: [
            // ---- Which walk
            AppCard(
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: AppPalette.lime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.directions_walk_rounded,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          walk.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(
                            16,
                            color: p.text,
                            weight: FontWeight.w800,
                          ),
                        ),
                        if (place.isNotEmpty)
                          Text(
                            place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(13, color: p.textMuted),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),

            // ---- Stars
            Text(
              'How was the walk?',
              textScaler: AppText.headlineScaler(context),
              style: AppText.display(26, color: p.text),
            ),
            if (!isHost) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                'Your rating also counts towards the host’s rating.',
                style: AppText.body(14, color: p.textMuted),
              ),
            ],
            const SizedBox(height: AppSpace.lg),
            AppCard(
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var star = 1; star <= 5; star++)
                          Semantics(
                            button: true,
                            selected: star <= _rating,
                            label: '$star star${star == 1 ? '' : 's'}',
                            excludeSemantics: true,
                            child: IconButton(
                              iconSize: 44,
                              onPressed: _isLoading
                                  ? null
                                  : () => setState(
                                      () => _rating = star.toDouble(),
                                    ),
                              icon: Icon(
                                star <= _rating
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: star <= _rating
                                    ? AppPalette.coral
                                    : p.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  PillLabel(
                    text: _getRatingLabel(_rating.toInt()).toUpperCase(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),

            // ---- Words
            const SectionHeader(title: 'Anything to add?'),
            TextFormField(
              controller: _reviewController,
              enabled: !_isLoading,
              validator: _validateReview,
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.body(16, color: p.text),
              decoration: const InputDecoration(
                hintText: 'What did you like? Anything the host could improve?',
              ),
            ),
            Text(
              'Optional. Other walkers can read your review.',
              style: AppText.body(13, color: p.textMuted),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpace.lg),
              AuthError(_errorMessage!),
            ],
          ],
        ),
      ),
    );
  }

  /// Signed-in user, or null in tests (no Firebase).
  String? _currentUidOrNull() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  String _getRatingLabel(int rating) {
    switch (rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very good';
      case 5:
        return 'Excellent';
      default:
        return '';
    }
  }
}
