# LiveCap

Real-time two-way speech translation for macOS. Pick any two languages; speak either one and see and hear the other. Direction is detected per utterance — you never switch manually mid-conversation.

A floating subtitle window sits over all your apps — like Google Meet captions, but translating across languages live.

## Languages

English · 中文 · Deutsch · Español · Français · 日本語 · 한국어

Any pair of the seven. These are the languages where macOS 26 has all three pieces on-device: a transcriber, a translation model, and a system voice. Click the badge on the caption window to change the pair.

Persian/Farsi is **not** supported and cannot be added the same way — Apple ships no transcriber locale, no translation model, and no voice for it. It would need a cloud transcriber and a cloud synthesizer, i.e. a second pipeline.

## How it works

- **On-device STT** — Apple `SpeechTranscriber` (macOS 26+), one track per language running in parallel, streaming partial results
- **Language detection** — non-Latin script is decisive when the pair spans scripts; between two Latin-script languages (English↔German) `NLLanguageRecognizer` judges each track's hypothesis, sticky when the evidence is thin
- **On-device translation** — Apple `TranslationSession` for the fast path
- **LLM refinement** — optional Gemini 2.5 Flash Lite via a gateway API for better quality; raced against the local path, first result wins
- **Push to talk** — the mic tap is gated on the right ⌥ key, so nothing is transcribed unless you meant it, and the release marks the end of the sentence
- **VAD** — energy-based voice activity detection, forcing early finalization by watching for silence. Superseded by push-to-talk and only active in continuous mode, where it is still required: the Chinese and German endpointers otherwise run a whole paragraph together. Guessing the end of a sentence from silence is also what duplicated words at the seam, which releasing a key does not do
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

A floating subtitle window appears near the bottom of your screen.

**Push to talk** — hold the **right ⌥ Option** key while you speak; release when you are done. The microphone is shut the rest of the time, so room noise, typing and other people never reach the transcript.

Releasing also ends the sentence at once instead of inferring it from silence. Measured at 118 ms from release to a finalized transcript, against seconds of waiting for the endpointer to make up its own mind. Translation then takes a further 400–900 ms before the voice starts, and that part is a floor: nothing can be translated until it has been heard.

**Moving the window** — drag the ⤧ grip in the corner. Everything else stays click-through, so the captions never intercept a click meant for the app behind them. The position is remembered, and clamped back onto a visible screen if the display it was saved against is gone.

The indicator in the corner of the caption window shows whether the mic is open. Turn the mode off from the menu bar if you would rather it listen continuously.

macOS will ask for **Accessibility** permission the first time — it is needed to see the key while another app is focused. Grant it in System Settings → Privacy & Security → Accessibility; the app picks it up within a couple of seconds, no restart. Until then it stays in continuous mode rather than gating a microphone you have no way to open.

> Right Option rather than the spacebar on purpose. A global key monitor can observe but not swallow, so a printable key would still type into whatever app has focus — holding space to talk would also spray spaces into the meeting chat. Holding a lone modifier types nothing, and the left ⌥ stays free for composing characters.

**Switching languages** — click either badge in the corner of the caption window (`EN ⇄ 中`) and pick a language for that side. The choice is remembered across restarts. The same menu is in the menu bar icon.

The first time you pick a language, its speech model downloads (about 30 seconds, a few hundred MB); the caption says so while it works. After that it is local and offline.

You can also set the pair at launch:

```bash
LIVECAP_PAIR=en-de ./lc start
```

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
    SpeechTrack(a)       SpeechTrack(b)      ← one per language, in parallel
          │                    │
          └─────────┬──────────┘
                    │  volatile (streaming preview)
                    │  final   (committed utterance)
                    ▼
             pickLanguage()                  ← which track heard it right
                    │
             LiveCapEngine
                    │
          ┌─────────┴──────────┐
    Apple Translation     Refiner (LLM)      ← raced: first wins
          └─────────┬──────────┘
                    │
               Speaker (TTS)
               CaptionPanel (UI)
```

Both tracks transcribe every utterance; the one whose language is wrong emits phonetic nonsense (fed English, the Chinese transcriber produces `W should rolut`). `pickLanguage` decides which one to believe, before the caption is drawn.

## Self-test

```bash
./livecap --selftest
```

Runs confidence scoring, script counting, language detection against real captured transcriber output, pair encoding, voice availability, dotenv parsing, LLM round-trip, streaming clause splitting, and adversarial prompt-injection tests. The LLM sections need gateway credentials; everything else runs offline.

## Benchmark

```bash
./livecap --bench path/to/audio.wav
LIVECAP_PAIR=en-de ./livecap --bench path/to/audio.wav
```

Measures per-result latency vs audio-end timestamp. Requires a 16 kHz mono WAV file. `say` makes a usable one:

```bash
say -v Anna -o /tmp/de.wav --data-format=LEI16@16000 "Wir müssen die neue Funktion in Produktion bringen."
```

To exercise the whole engine rather than just the transcribers, replay through it. `--ptt` treats the recording as one press of the talk key, held throughout and released at the end, which is the only way to reach the push-to-talk path without a keyboard:

```bash
LIVECAP_PAIR=en-de ./livecap --headless --replay /tmp/de.wav
LIVECAP_TRACE=1 ./livecap --headless --ptt --replay /tmp/de.wav
```

## Troubleshooting

**No voice output** — macOS may need TTS voices installed. Go to System Settings → Accessibility → Spoken Content → System Voice and download a voice for the target language.

**Translation not working** — The Apple Translation models need to be downloaded on first use. The app calls `AssetInventory.reserve()` automatically; give it 30 seconds on first launch.

**Microphone not detected** — The app must be granted microphone permission. On first launch macOS will prompt; if you denied it, go to System Settings → Privacy & Security → Microphone.

**CLT version mismatch** — If you see a `swiftlang` version mismatch error, install the matching CLT:
```bash
sudo softwareupdate --install "Command Line Tools for Xcode 26.5-26.5"
```

**Chinese or German endpointing is slow** — use push-to-talk; releasing the key ends the sentence outright. In continuous mode this falls to VAD (500 ms silence, RMS threshold 0.012); if that cuts you off mid-word, raise `silenceHold` or `silenceThreshold` in `LiveCapEngine`.

**The window is off-screen** — it clamps itself back onto a visible display at launch. `/tmp/livecap.log` records the frame it settled on. To reset the position outright: `defaults delete com.xinzhang.livecap livecap.panelOrigin`

**Nothing is transcribed at all** — push-to-talk is on by default. Hold the right ⌥ key, or turn the mode off in the menu bar. `/tmp/livecap.log` says on startup whether it is armed and whether Accessibility was granted.

**The key stopped working after a rebuild** — ad-hoc code signing gives the binary a new identity each build, and Accessibility grants are tied to that identity. Remove LiveCap from System Settings → Privacy & Security → Accessibility and add it again.

**A language is missing from the menu** — only languages with a transcriber, a translation model, and a system voice can be offered. `--selftest` asserts the voice half of that.

## License

MIT
