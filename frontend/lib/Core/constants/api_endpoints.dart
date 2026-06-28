class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl = 'https://fitguard-api.fly.dev/api/';
  static const String health = 'health';
  static const String register = 'auth/register';
  static const String login = 'auth/login';
  static const String refresh = 'auth/refresh';
  static const String logout = 'auth/logout';
  static const String forgotPassword = 'auth/forgot-password';
  static const String resetPassword = 'auth/reset-password';
  static const String myAccount = 'users/me';
  static const String profile = 'users/me/profile';
  static const String onboarding = 'users/me/onboarding';
  static const String aiPlan = 'users/me/ai-plan';
  static const String bloodWork = 'users/me/blood-work';
  static const String myPlan = 'plans/me';
  static const String exercises = 'exercises';
  static const String cvConfig = 'exercises/cv-config';
  static const String sessions = 'workouts/sessions';
  static const String progressSummary = 'progress/summary';
  static const String progressRisk = 'progress/risk';
  static const String progressTrends = 'progress/trends';
  static const String coaches = 'coaches';
  static const String subscriptions = 'subscriptions';
  static const String mySubscription = 'subscriptions/me';
  static const String media = 'media';
  static const String coachApplications = 'coaches/applications';
  static const String notifications = 'notifications';
  static const String coachPlan = 'plans/coach';
  static const String myCoachProfile = 'coaches/me/profile';
  static const String myCoachSubscribers = 'coaches/me/subscribers';
  static const String myCoachTransformations = 'coaches/me/transformations';
  static const String adminDashboard = 'admin/dashboard';
  static const String adminAtRiskUsers = 'admin/at-risk-users';
  static const String adminUsers = 'admin/users';
  static const String adminCoachApplications = 'admin/coach-applications';
  static const String adminMistakes = 'admin/mistake-categories';
}
