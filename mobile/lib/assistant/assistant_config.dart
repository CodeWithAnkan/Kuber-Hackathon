/// The app selects a reply language independently of speech detection.
enum AssistantLanguage {
  english('en-IN', 'English'),
  hindi('hi-IN', 'हिन्दी'),
  bengali('bn-IN', 'বাংলা'),
  tamil('ta-IN', 'தமிழ்'),
  telugu('te-IN', 'తెలుగు'),
  marathi('mr-IN', 'मराठी'),
  gujarati('gu-IN', 'ગુજરાતી'),
  kannada('kn-IN', 'ಕನ್ನಡ'),
  malayalam('ml-IN', 'മലയാളം'),
  punjabi('pa-IN', 'ਪੰਜਾਬੀ'),
  odia('od-IN', 'ଓଡ଼ିଆ');

  const AssistantLanguage(this.code, this.label);
  final String code, label;
  static const detectSpeech = 'unknown';

  static AssistantLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

final class AssistantConfig {
  const AssistantConfig._(this.origin);
  final Uri origin;

  static const renderOrigin = 'https://kuber-assistant-gateway.onrender.com';

  // Build settings contain public configuration only. The host supplies the
  // user's runtime opt-in before AssistantDevice opens a session.
  static AssistantConfig? resolve({
    bool enabled = const bool.fromEnvironment('KUBER_AI_ENABLED'),
    String url = const String.fromEnvironment(
      'AI_PROXY_URL',
      defaultValue: renderOrigin,
    ),
  }) {
    if (!enabled) return null;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.port < 1 ||
        uri.port > 65535)
      return null;
    return AssistantConfig._(uri);
  }
}
