// lib/config/app_features.dart

/// Switches for features that need the paid Firebase **Blaze** plan.
///
/// The app currently runs on the free Spark plan, which has no Cloud Storage
/// and no Cloud Functions. Features that depend on them are hidden so users
/// don't hit buttons that always fail.
///
/// When the project moves to Blaze, follow "When upgrading to the paid Blaze
/// plan" in docs/HANDOFF.md (deploy Storage rules + functions first), then set
/// [paidPlanFeatures] to `true`.
class AppFeatures {
  AppFeatures._();

  /// Master switch: true once the project is on Blaze with Storage and
  /// functions deployed.
  static const bool paidPlanFeatures = false;

  /// Photo uploads (walk photos, walk chat images, DM images, review photos).
  /// Needs Firebase Storage.
  static const bool photoUploads = paidPlanFeatures;

  /// Walk completion (history, lifetime stats, badges) done by the Cloud
  /// Functions in functions/cp4_walk_completion.js. While false, each user's
  /// app counts their own finished walks (WalkCompletionService).
  static const bool serverWalkCompletion = paidPlanFeatures;

  /// Badge leaderboards. The rankings (`leaderboards/*/rankings`) are written
  /// only by the Cloud Function in functions/cp4_walk_completion.js, so on
  /// Spark they're always empty; the buttons and the "Hide from
  /// leaderboards" setting stay hidden until then.
  static const bool leaderboards = paidPlanFeatures;
}
