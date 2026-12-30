class Environment {
  // Authorize.Net API Configuration
  static const String authorizeNetApiKey = "4mNjzz97BQu";
  static const String authorizeNetClientKey = "8djK6RWMagJd5t3s2hhVfp29vUG2yk2A5kF6Uu8n753p6Es36Sbv2LteMk47Yb5c";
  static const String authorizeNetUrl = "https://api2.authorize.net/xml/v1/request.api";
  
  // Subscription API Configuration
  static const String subscriptionApiUrl = "https://us-central1-truagain-54d2b.cloudfunctions.net/api/create-subscription";
  
  // OpenAI API Configuration (server-side proxy is used for The Wizard; optional compile-time override only)
  static const String openAiApiKey = String.fromEnvironment('OPENAI_API_KEY');
  static const String openAiBaseUrl = "https://api.openai.com/v1";
  
  // Firebase Configuration (from existing firebase_options.dart)
  static const String firebaseProjectId = "truagain-54d2b";
  static const String firebaseStorageBucket = "truagain-54d2b.firebasestorage.app";
  
  // API Base URLs
  static const String apiBaseUrl = "https://us-central1-truagain-54d2b.cloudfunctions.net/api";
  
  // Development flags
  static const bool isDevelopment = true;
  static const bool enableLogging = true;
  
  // Environment-specific settings
  static String get environment => isDevelopment ? 'development' : 'production';
  
  // Helper method to check if we're in development
  static bool get isDebugMode => isDevelopment;
} 