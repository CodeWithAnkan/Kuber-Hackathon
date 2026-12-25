import 'assistant_models.dart';

/// One instance per controller. The credential provider is injected by the host.
/// The controller persists the returned session and clears it on disable/revoke.
abstract interface class AssistantTransport {
  Future<AssistantSession> redeemSession(String accessCode);
  Future<void> revokeSession();
  Future<Transcript> transcribe(VoiceClip clip, String language);
  Future<AssistantReply> chat(ChatTurn request);
  Future<SpeechAudio> speak(String text, String language);
  void cancel();
}
