# LiveCap

Real-time bilingual speech translation for macOS. Speak English → see and hear Chinese. Speak Chinese → see and hear English. Automatic language detection, no manual switching.

A floating subtitle window sits over all your apps — like Google Meet captions, but translating across languages live.

## How it works

- **On-device STT** — Apple `SpeechTranscriber` (macOS 26+), two parallel tracks (EN + ZH), streaming partial results
- **On-device translation** — Apple `TranslationSession` for the fast path
- **LLM refinement** — optional Gemini 2.5 Flash Lite via a gateway API for better quality; raced against the local path, first result wins
- **VAD** — energy-based voice activity detection forces early finalization for Chinese (Apple's ZH endpointer is slow)
- **TTS** — `AVSpeechSynthesizer` reads each translated clause as it arrives

## Requirements

- **macOS 26.0 (Sequoia)** or later — `SpeechTranscriber` and `Translation` frameworks require it
- Xcode Command Line Tools 26.5 or later
- Microphone access
- For LLM refinement: a GenAI gateway with Gemini 2.5 Flash Lite, or any OpenAI-compatible API

## Install

```bash
git clone https://github.com/xinzhang/livecap.git
cd livecap
./build.sh
```

That compiles both Swift files, bundles `LiveCap.app`, and ad-hoc codesigns it. No Xcode project needed.

## Run

```bash
./lc          # start (or stop if already running)
./lc start
./lc stop
./lc status
```

A floating subtitle window appears in the top-right of your screen with an ✕ close button.

Logs go to `/tmp/livecap.log`.

## LLM refinement (optional)

LLM refinement improves translation quality, especially for technical terms. Without it the app still works using Apple's on-device translation only.

To enable, set these environment variables **in the shell you run `./lc` from**:

```bash
export ANTHROPIC_BASE_URL=https://your-gateway/api/v2
export ANTHROPIC_AUTH_TOKEN=your-token
```

Or put them in `~/generative-ai-galaxy/.env`:

```
ANTHROPIC_BASE_URL=https://your-gateway/api/v2
ANTHROPIC_AUTH_TOKEN=your-token
```

The app defaults to the `gemini-2.5-flash-lite` model. Change `Refiner.model` in `Engine.swift` to use a different one.

> **Why a gateway URL?** The variable is named after the Anthropic SDK but the app talks to a standard OpenAI-compatible `/chat/completions` endpoint. Any gateway that supports streaming chat completions works.

## Architecture

```
Microphone ──► AVAudioEngine tap
                    │
          ┌─────────┴──────────┐
     EN SpeechTrack      ZH SpeechTrack     ← run in parallel
          │                    │
          └─────────┬──────────┘
                    │  volatile (streaming preview)
                    │  final   (committed utterance)
                    ▼
             LiveCapEngine
                    │
          ┌─────────┴──────────┐
    Apple Translation     Refiner (LLM)      ← raced: first wins
          └─────────┬──────────┘
                    │
               Speaker (TTS)
               CaptionPanel (UI)
```

Language is detected automatically: whichever track produces ideographic characters wins for that utterance.

## Self-test

```bash
./livecap --selftest
```

Runs confidence scoring, language detection, dotenv parsing, LLM round-trip, streaming clause splitting, and adversarial prompt-injection tests.

## Benchmark

```bash
./livecap --bench path/to/audio.wav
```

Measures per-result latency vs audio-end timestamp. Requires a 16 kHz mono WAV file.

## Troubleshooting

**No voice output** — macOS may need TTS voices installed. Go to System Settings → Accessibility → Spoken Content → System Voice and download a voice for the target language.

**Translation not working** — The Apple Translation models need to be downloaded on first use. The app calls `AssetInventory.reserve()` automatically; give it 30 seconds on first launch.

**Microphone not detected** — The app must be granted microphone permission. On first launch macOS will prompt; if you denied it, go to System Settings → Privacy & Security → Microphone.

**CLT version mismatch** — If you see a `swiftlang` version mismatch error, install the matching CLT:
```bash
sudo softwareupdate --install "Command Line Tools for Xcode 26.5-26.5"
```

**Chinese endpointing is slow** — VAD is on by default (500 ms silence, RMS threshold 0.012). If you find it cuts too aggressively, adjust the constants at the top of `LiveCapEngine.distribute()` in `Engine.swift`.

## License

MIT
