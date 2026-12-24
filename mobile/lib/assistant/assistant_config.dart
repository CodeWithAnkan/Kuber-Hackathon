final class AssistantConfig {
  const AssistantConfig._(this.origin);
  final Uri origin;

  static AssistantConfig? resolve({
    bool enabled = false,
    String url = const String.fromEnvironment('AI_PROXY_URL'),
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
