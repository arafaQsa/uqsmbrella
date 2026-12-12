# ☂️ uqsmbrella — Real-Time Personal AI Voice Companion

A calm, distraction-free Android voice companion built with **Flutter** and powered by the **Gemini Live Multimodal API** (`BidiGenerateContent` WebSocket). Designed as a personal confidant for **Arafa**, featuring pure voice interaction, customizable voices, a reactive 3D organic orb, and persistent on-device companion memory.

---

## ✨ Key Features

- 🎙️ **Pure Human-Like Voice Conversation:** Full-duplex, low-latency audio streaming (`16kHz` PCM capture → `24kHz` native `AudioTrack` playback) with no distracting on-screen reply subtitles.
- 🧠 **Continuous Companion Memory:** Automatically remembers past conversations and key details locally on your device (`SharedPreferences`), seamlessly carrying context across days without feeling like isolated sessions.
- 🗣️ **Switchable Voices:** Choose between 8 natural Gemini Live voices (`Aoede`, `Kore`, `Leda`, `Zephyr`, `Charon`, `Puck`, `Fenrir`, `Orus`) directly from the top bar or settings dialog.
- 🟢 **Reactive Organic Orb:** Custom-painted 3D glowing sphere with exact circular touch detection, tactile press feedback, breathing idle animation, and real-time RMS audio morphing.
- ⚡ **Instant Barge-In Support:** Interrupt `uqsmbrella` naturally mid-sentence—the native Kotlin `AudioTrack` buffer flushes immediately when you speak.
- 🔒 **Private & Local-First:** Your Gemini API key, voice preference, and conversation memory stay exclusively on your device.

---

## 🚀 Quick Build via GitHub Actions

1. **Push to GitHub:** Upload the contents of this repository to your `main` branch.
2. **Automatic APK Build:** Open **Actions → Build uqsmbrella APK** (triggers automatically on push, or manually via **Run workflow**).
3. **Download & Install:** Once the build turns green ✅, download **`uqsmbrella-release-apk`** from the **Artifacts** section, extract `app-release.apk`, and install it on your Android device.
4. **Configure & Talk:**
   - Tap the **🔑 Key Icon** (top-left) and paste your API key from [Google AI Studio](https://aistudio.google.com/apikey).
   - Tap the **🗣️ Voice Icon** (top-left) anytime to switch voices.
   - Tap directly on the **🟢 Green Orb** to start talking.

---

## 🛠️ Local Development Build

```bash
# 1. Sync Android Gradle templates with your local Flutter SDK (run once)
python3 tool/sync_android_template.py

# 2. Fetch Dart dependencies
flutter pub get

# 3. Build release APK
flutter build apk --release
```

---

## 📂 Project Architecture

```text
uqsmbrella/
├── 📄 pubspec.yaml                              # Dependencies & SDK constraints
├── 📄 README.md                                 # Project documentation
├── ⚙️ .github/workflows/build_apk.yml           # Automated CI/CD APK builder
├── 🐍 tool/sync_android_template.py             # Gradle & Android SDK 35/36 template syncer
├── 🤖 android/app/src/main/kotlin/com/arafa/uqsmbrella/
│   ├── MainActivity.kt                          # Flutter MethodChannel bridge
│   └── PcmPlayer.kt                             # Low-latency 24kHz PCM AudioTrack player
└── 🎯 lib/
    ├── main.dart                                # App entry point & dark theme setup
    ├── config.dart                              # Endpoint, default model, voices & persona
    ├── controllers/
    │   └── voice_controller.dart                # Audio lifecycle, auto-reconnect & memory sync
    ├── screens/
    │   └── home_screen.dart                     # Main pure-voice UI & quick voice selector
    ├── services/
    │   ├── live_client.dart                     # Gemini Live WebSocket client
    │   ├── memory_store.dart                    # Persistent on-device companion memory
    │   ├── mic_capture.dart                     # 16kHz mono PCM microphone stream
    │   ├── pcm_player.dart                      # Dart interface to native PcmPlayer.kt
    │   └── settings_store.dart                  # Local storage for API key, model & voice
    └── widgets/
        ├── organic_orb.dart                     # Reactive CustomPainter orb & circular hit target
        └── api_key_dialog.dart                  # Settings dialog (API Key, Voice, Model, Memory)
```

---

## 🔧 Technical Notes

- **Default Model:** Uses `models/gemini-3.1-flash-live-preview` by default and can be overridden anytime in the Settings dialog without rebuilding the APK.
- **Echo & Barge-In:** For the best hands-free interruption experience, use earphones or keep speaker volume moderate so the microphone does not pick up its own playback.
- **Android SDK Compatibility:** `tool/sync_android_template.py` automatically aligns AGP/Gradle/Kotlin versions with the installed Flutter SDK and enforces `compileSdk = 35` (with automatic `36` fallback) and `minSdk = 24`.
