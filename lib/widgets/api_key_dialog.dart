import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config.dart';
import '../services/memory_store.dart';
import '../services/settings_store.dart';

/// Displays settings dialog for Gemini API Key, Voice selection, Model, and Companion Memory.
Future<bool> showApiKeyDialog(
  BuildContext context,
  SettingsStore store, {
  MemoryStore? memoryStore,
}) async {
  final key = await store.loadApiKey();
  final model = await store.loadModel();
  final voice = await store.loadVoice();
  final memCount = memoryStore != null ? await memoryStore.getMemoryCount() : 0;

  if (!context.mounted) return false;
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _SettingsDialog(
      store: store,
      memoryStore: memoryStore,
      initialKey: key,
      initialModel: model,
      initialVoice: voice,
      initialMemoryCount: memCount,
    ),
  );
  return saved ?? false;
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({
    required this.store,
    required this.memoryStore,
    required this.initialKey,
    required this.initialModel,
    required this.initialVoice,
    required this.initialMemoryCount,
  });

  final SettingsStore store;
  final MemoryStore? memoryStore;
  final String initialKey;
  final String initialModel;
  final String initialVoice;
  final int initialMemoryCount;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late final TextEditingController _key =
      TextEditingController(text: widget.initialKey);
  late final TextEditingController _model = TextEditingController(
    text: widget.initialModel == AppConfig.defaultModel ? '' : widget.initialModel,
  );
  late String _selectedVoice = widget.initialVoice;
  late int _memoryCount = widget.initialMemoryCount;
  bool _obscure = true;

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0x14FFFFFF),
      labelStyle: GoogleFonts.cairo(color: Colors.white60),
      hintStyle: GoogleFonts.cairo(color: Colors.white30, fontSize: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF19F54B), width: 1.2),
      ),
    );
  }

  Future<void> _save() async {
    await widget.store.saveApiKey(_key.text);
    await widget.store.saveModel(_model.text);
    await widget.store.saveVoice(_selectedVoice);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _clearMemory() async {
    if (widget.memoryStore == null) return;
    await widget.memoryStore!.clearMemory();
    if (mounted) {
      setState(() => _memoryCount = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF14091F),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFF4B287A)),
      ),
      title: Text(
        'إعدادات uqsmbrella',
        textDirection: TextDirection.rtl,
        style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'يُحفظ المفتاح والذاكرة على جهازك فقط للاتصال المباشر بخوادم Google.',
              textDirection: TextDirection.rtl,
              style: GoogleFonts.cairo(fontSize: 12.5, color: Colors.white60),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _key,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(color: Colors.white),
              decoration: _decoration(
                'API Key',
                hint: 'AIza...',
                suffix: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                    color: Colors.white54,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: AppConfig.availableVoices.any((v) => v.id == _selectedVoice)
                  ? _selectedVoice
                  : AppConfig.defaultVoice,
              dropdownColor: const Color(0xFF1D0E2E),
              style: GoogleFonts.cairo(color: Colors.white, fontSize: 13.5),
              decoration: _decoration('صوت uqsmbrella (Voice)'),
              items: AppConfig.availableVoices
                  .map(
                    (v) => DropdownMenuItem<String>(
                      value: v.id,
                      child: Text('${v.label} — ${v.style}'),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedVoice = val);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: _decoration(
                'Model (اختياري)',
                hint: AppConfig.defaultModel,
              ),
            ),
            if (widget.memoryStore != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.psychology_rounded,
                        color: Color(0xFF19F54B), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'الذاكرة المحفوظة: $_memoryCount عنصر',
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.cairo(
                            color: Colors.white70, fontSize: 12.5),
                      ),
                    ),
                    if (_memoryCount > 0)
                      TextButton(
                        onPressed: _clearMemory,
                        child: Text(
                          'مسح',
                          style: GoogleFonts.cairo(
                            color: const Color(0xFFFF6B6B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('إلغاء', style: GoogleFonts.cairo(color: Colors.white60)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF19F54B),
            foregroundColor: Colors.black,
          ),
          onPressed: _save,
          child: Text('حفظ', style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
