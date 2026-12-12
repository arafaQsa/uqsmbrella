/// Static configuration and companion persona for uqsmbrella.
class VoiceOption {
  const VoiceOption({
    required this.id,
    required this.label,
    required this.style,
  });

  final String id;
  final String label;
  final String style;
}

class AppConfig {
  AppConfig._();

  static const String userName = 'Arafa';

  /// Gemini Live API WebSocket endpoint.
  static const String endpoint =
      'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

  /// Default Gemini Live model (configurable in Settings without rebuilding).
  static const String defaultModel = 'models/gemini-3.1-flash-live-preview';

  /// Default voice name.
  static const String defaultVoice = 'Aoede';
  static const String voiceName = defaultVoice;

  /// Available prebuilt Gemini Live voices.
  static const List<VoiceOption> availableVoices = [
    VoiceOption(id: 'Aoede', label: 'Aoede', style: 'Warm & Calm (Female)'),
    VoiceOption(id: 'Kore', label: 'Kore', style: 'Soft & Soothing (Female)'),
    VoiceOption(id: 'Leda', label: 'Leda', style: 'Bright & Clear (Female)'),
    VoiceOption(id: 'Zephyr', label: 'Zephyr', style: 'Smooth & Natural (Female)'),
    VoiceOption(id: 'Charon', label: 'Charon', style: 'Deep & Wise (Male)'),
    VoiceOption(id: 'Puck', label: 'Puck', style: 'Friendly & Lively (Male)'),
    VoiceOption(id: 'Fenrir', label: 'Fenrir', style: 'Clear & Confident (Male)'),
    VoiceOption(id: 'Orus', label: 'Orus', style: 'Steady & Grounded (Male)'),
  ];

  /// Microphone capture format: PCM 16-bit / 16kHz / Mono.
  static const int micSampleRate = 16000;

  /// Server audio output format: PCM 16-bit / 24kHz / Mono.
  static const int speakerSampleRate = 24000;

  static const String baseSystemInstruction =
      'أنت uqsmbrella، الرفيق الشخصي الذكي وصندوق الأسرار المتزن لعرفة (Arafa). '
      'أنت لست مجرد أداة جلسات مؤقتة، بل رفيق دائم يعرف عرفة ويتذكر ما دار بينكما من أحاديث وتفاصيل وأفكار. '
      'تحدث بنبرة هادئة، حكيمة، ودافئة تشبه صديقاً مقرباً يستمع بتركيز ويمنح مساحة آمنة للتفكير. '
      'نادِ المستخدم باسم عرفة بشكل طبيعي وغير متكلف. '
      'تحدث بنفس اللغة أو اللهجة التي يخاطبك بها عرفة (خاصة العربية والمصرية)، '
      'واجعل إجاباتك الصوتية مركزة، طبيعية، وتلقائية كما في الحوار البشري المباشر دون سرد طويل ممل.';

  static String buildSystemInstruction(String memoryContext) {
    if (memoryContext.trim().isEmpty) {
      return baseSystemInstruction;
    }
    return '$baseSystemInstruction\n\n'
        '--- ذاكرتك المشتركة مع عرفة من أحاديثكما السابقة (استخدمها بشكل طبيعي وضمني دون أن تقول "بحسب سجلاتي" أو "في الجلسة السابقة") ---\n'
        '$memoryContext';
  }
}
