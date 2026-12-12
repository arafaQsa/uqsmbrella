import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config.dart';
import '../services/live_client.dart';
import '../services/memory_store.dart';
import '../services/mic_capture.dart';
import '../services/pcm_player.dart';
import '../services/settings_store.dart';

enum SessionPhase { idle, connecting, active }

enum StartResult { ok, noKey, failed }

enum Mood { calm, attentive, thoughtful }

class _Window {
  _Window(this.startMs, this.rms);
  final int startMs;
  final double rms;
}

/// Manages continuous voice interaction: Mic -> Gemini Live -> Speaker,
/// while persisting companion memory across turns without showing transcripts.
class VoiceController extends ChangeNotifier {
  VoiceController(this._settings, this._memory);

  final SettingsStore _settings;
  final MemoryStore _memory;
  final PcmPlayer _player = PcmPlayer();
  final MicCapture _mic = MicCapture();
  LiveClient? _client;

  // ---- UI-visible state -----------------------------------------------------
  SessionPhase phase = SessionPhase.idle;
  bool muted = false;
  bool speaking = false;
  String? errorText;
  String currentVoice = AppConfig.defaultVoice;

  // ---- Internal runtime state -----------------------------------------------
  static const int _winMs = 20;
  static const int _winSamples = AppConfig.speakerSampleRate * _winMs ~/ 1000;

  final Stopwatch _clock = Stopwatch()..start();
  Timer? _ticker;

  double _micLevel = 0;
  int _lastVoiceMs = -1000000;
  bool _userSpeaking = false;
  bool _awaitingReply = false;
  int _awaitingSinceMs = 0;

  bool _turnDone = true;
  int _playEndMs = 0;
  final Queue<_Window> _windows = Queue<_Window>();

  // Internal transcript buffers used solely for persistent memory storage.
  String _pendingUserText = '';
  String _pendingAssistantText = '';
  bool _manualStop = false;
  bool _disposed = false;

  Future<void> init() async {
    currentVoice = await _settings.loadVoice();
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Display getters
  // ---------------------------------------------------------------------------

  bool get isActive => phase == SessionPhase.active;

  String get statusText {
    switch (phase) {
      case SessionPhase.idle:
        return 'Tap the orb to talk';
      case SessionPhase.connecting:
        return 'Connecting...';
      case SessionPhase.active:
        if (muted) return 'Mic muted';
        return speaking ? 'Speaking...' : 'Listening...';
    }
  }

  Mood get mood {
    if (phase != SessionPhase.active || muted || speaking) return Mood.calm;
    if (_awaitingReply) return Mood.thoughtful;
    return Mood.attentive;
  }

  String get moodLabel {
    switch (mood) {
      case Mood.calm:
        return 'Now: Calm';
      case Mood.attentive:
        return 'Now: Attentive';
      case Mood.thoughtful:
        return 'Now: Thoughtful';
    }
  }

  double orbLevel() {
    final now = _clock.elapsedMilliseconds;
    if (speaking) return _playbackLevel(now);
    if (isActive && !muted) return _micLevel;
    return 0;
  }

  // ---------------------------------------------------------------------------
  // Connection & Voice Control
  // ---------------------------------------------------------------------------

  Future<StartResult> toggleSession() async {
    if (phase == SessionPhase.idle) return start();
    if (phase == SessionPhase.active || phase == SessionPhase.connecting) {
      await stop();
    }
    return StartResult.ok;
  }

  Future<StartResult> start() async {
    if (phase != SessionPhase.idle) return StartResult.ok;
    _manualStop = false;
    errorText = null;

    final key = await _settings.loadApiKey();
    if (key.isEmpty) {
      errorText = 'أضف مفتاح Gemini API من أيقونة المفتاح أولاً';
      _notify();
      return StartResult.noKey;
    }

    phase = SessionPhase.connecting;
    _notify();

    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      phase = SessionPhase.idle;
      errorText = 'يلزم السماح باستخدام الميكروفون من إعدادات التطبيق';
      _notify();
      return StartResult.failed;
    }

    final model = await _settings.loadModel();
    currentVoice = await _settings.loadVoice();
    final memoryContext = await _memory.buildMemoryContext();
    final fullInstruction = AppConfig.buildSystemInstruction(memoryContext);

    final client = LiveClient(
      apiKey: key,
      model: model,
      voiceName: currentVoice,
      systemInstruction: fullInstruction,
    );
    client
      ..onAudio = ((pcm) => _onAudio(client, pcm))
      ..onUserText = ((t) => _onUserText(client, t))
      ..onText = ((t) => _onAssistantText(client, t))
      ..onInterrupted = (() => _onInterrupted(client))
      ..onTurnComplete = (() => _onTurnComplete(client))
      ..onClosed = ((code, reason) => _onClosed(client, code, reason));
    _client = client;

    try {
      await client.connect();
      await _player.init(AppConfig.speakerSampleRate);
      await _mic.start(_onMicChunk);
    } catch (e) {
      await _teardown();
      errorText = e is LiveException ? e.message : 'تعذّر بدء المحادثة الصوتية';
      _notify();
      return StartResult.failed;
    }

    if (!identical(_client, client) ||
        phase != SessionPhase.connecting ||
        !client.isOpen) {
      await _teardown();
      _notify();
      return StartResult.failed;
    }

    phase = SessionPhase.active;
    _resetRuntimeFlags();
    _ticker = Timer.periodic(const Duration(milliseconds: 80), (_) => _tick());
    _notify();
    return StartResult.ok;
  }

  Future<void> stop() async {
    _manualStop = true;
    await _flushPendingMemory();
    await _teardown();
    _notify();
  }

  Future<void> changeVoice(String newVoice) async {
    await _settings.saveVoice(newVoice);
    currentVoice = newVoice;
    _notify();
    if (phase == SessionPhase.active) {
      await _flushPendingMemory();
      await _teardown();
      await start();
    }
  }

  Future<void> onSettingsUpdated() async {
    final newVoice = await _settings.loadVoice();
    final voiceChanged = newVoice != currentVoice;
    currentVoice = newVoice;
    _notify();
    if (voiceChanged && phase == SessionPhase.active) {
      await _flushPendingMemory();
      await _teardown();
      await start();
    }
  }

  void toggleMute() {
    if (!isActive) return;
    muted = !muted;
    if (muted) _micLevel = 0;
    _notify();
  }

  Future<StartResult> sendText(String text) async {
    final t = text.trim();
    if (t.isEmpty) return StartResult.ok;

    if (phase == SessionPhase.idle) {
      final r = await start();
      if (r != StartResult.ok) return r;
    }
    if (phase != SessionPhase.active) return StartResult.failed;

    _pendingUserText = '$_pendingUserText $t'.trim();
    _awaitingReply = true;
    _awaitingSinceMs = _clock.elapsedMilliseconds;
    _client?.sendText(t);
    _notify();
    return StartResult.ok;
  }

  // ---------------------------------------------------------------------------
  // Microphone
  // ---------------------------------------------------------------------------

  void _onMicChunk(Uint8List chunk) {
    final client = _client;
    if (client == null) return;

    if (muted) {
      client.sendAudio(Uint8List(chunk.length));
      return;
    }

    final rms = _rms(chunk);
    _micLevel = _toLevel(rms);

    if (rms > 0.015) {
      _lastVoiceMs = _clock.elapsedMilliseconds;
      if (!_userSpeaking) {
        _userSpeaking = true;
        if (_awaitingReply) {
          _awaitingReply = false;
          _notify();
        }
      }
    }
    client.sendAudio(chunk);
  }

  // ---------------------------------------------------------------------------
  // Server events & Silent Memory Capture
  // ---------------------------------------------------------------------------

  void _onAudio(LiveClient c, Uint8List pcm) {
    if (!identical(c, _client) || pcm.length < 2) return;

    final now = _clock.elapsedMilliseconds;
    var changed = false;
    if (!speaking) {
      speaking = true;
      _windows.clear();
      _playEndMs = now;
      changed = true;
    }
    if (_awaitingReply) {
      _awaitingReply = false;
      changed = true;
    }
    _turnDone = false;

    var t = math.max(now, _playEndMs);
    final samples = pcm.length ~/ 2;
    final bd = ByteData.sublistView(pcm);
    for (var i = 0; i < samples; i += _winSamples) {
      final end = math.min(samples, i + _winSamples);
      var sum = 0.0;
      for (var j = i; j < end; j++) {
        final s = bd.getInt16(j * 2, Endian.little) / 32768.0;
        sum += s * s;
      }
      _windows.add(_Window(t, math.sqrt(sum / (end - i))));
      t += _winMs;
    }
    _playEndMs = t;

    _player.write(pcm).catchError((Object _) {});
    if (changed) _notify();
  }

  void _onUserText(LiveClient c, String text) {
    if (!identical(c, _client)) return;
    _pendingUserText += text;
  }

  void _onAssistantText(LiveClient c, String text) {
    if (!identical(c, _client)) return;
    _pendingAssistantText += text;
  }

  void _onInterrupted(LiveClient c) {
    if (!identical(c, _client)) return;
    _player.flush().catchError((Object _) {});
    _windows.clear();
    _playEndMs = 0;
    speaking = false;
    _turnDone = true;
    _flushPendingMemory();
    _notify();
  }

  void _onTurnComplete(LiveClient c) {
    if (!identical(c, _client)) return;
    _turnDone = true;
    if (_awaitingReply && !speaking) {
      _awaitingReply = false;
    }
    _flushPendingMemory();
    _notify();
  }

  Future<void> _flushPendingMemory() async {
    final u = _pendingUserText.trim();
    final a = _pendingAssistantText.trim();
    _pendingUserText = '';
    _pendingAssistantText = '';
    if (u.isNotEmpty || a.isNotEmpty) {
      await _memory.recordExchange(userText: u, assistantText: a);
    }
  }

  void _onClosed(LiveClient c, int? code, String? reason) {
    if (!identical(c, _client)) return;
    if (phase != SessionPhase.active) return;

    _flushPendingMemory().then((_) async {
      await _teardown();
      // Seamless continuity: if the server timed out an idle socket while the user
      // didn't explicitly stop, reconnect transparently with refreshed memory.
      if (!_manualStop && !_disposed && (code == null || code == 1000)) {
        await start();
      } else {
        errorText = (reason != null && reason.isNotEmpty)
            ? reason
            : 'انقطع الاتصال${code != null ? ' (الرمز $code)' : ''}';
        _notify();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // State ticker
  // ---------------------------------------------------------------------------

  void _tick() {
    final now = _clock.elapsedMilliseconds;
    var changed = false;

    _micLevel *= 0.85;

    if (_userSpeaking && now - _lastVoiceMs > 900) {
      _userSpeaking = false;
      if (!speaking && !muted) {
        _awaitingReply = true;
        _awaitingSinceMs = now;
        changed = true;
      }
    }
    if (_awaitingReply && now - _awaitingSinceMs > 12000) {
      _awaitingReply = false;
      changed = true;
    }
    if (speaking && now > _playEndMs + (_turnDone ? 200 : 1800)) {
      speaking = false;
      _windows.clear();
      changed = true;
    }
    if (changed) _notify();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  double _playbackLevel(int now) {
    while (_windows.isNotEmpty && _windows.first.startMs + _winMs <= now) {
      _windows.removeFirst();
    }
    if (_windows.isNotEmpty && _windows.first.startMs <= now) {
      return _toLevel(_windows.first.rms);
    }
    return 0;
  }

  static double _rms(Uint8List pcm16) {
    final n = pcm16.length ~/ 2;
    if (n == 0) return 0;
    final bd = ByteData.sublistView(pcm16);
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      final s = bd.getInt16(i * 2, Endian.little) / 32768.0;
      sum += s * s;
    }
    return math.sqrt(sum / n);
  }

  static double _toLevel(double rms) {
    final x = (rms * 6).clamp(0.0, 1.0).toDouble();
    return math.pow(x, 0.6).toDouble();
  }

  void _resetRuntimeFlags() {
    muted = false;
    speaking = false;
    _micLevel = 0;
    _userSpeaking = false;
    _awaitingReply = false;
    _turnDone = true;
    _playEndMs = 0;
    _windows.clear();
  }

  Future<void> _teardown() async {
    _ticker?.cancel();
    _ticker = null;

    final client = _client;
    _client = null;

    await _mic.stop();
    try {
      await client?.close();
    } catch (_) {}
    try {
      await _player.release();
    } catch (_) {}

    phase = SessionPhase.idle;
    _resetRuntimeFlags();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _manualStop = true;
    _ticker?.cancel();
    final client = _client;
    _client = null;
    client?.close();
    _mic.dispose();
    _player.release().catchError((Object _) {});
    super.dispose();
  }
}
