# Backrow

Record a lecture (or import the audio, a PDF of slides, or pasted notes) and get a study pack: structured notes, what the lecturer flagged, a mind map, flashcards, a practice quiz, and "Ask the lecture" chat that answers from what was actually said.

- `ios/` native SwiftUI app, iOS 17+, generated with XcodeGen.
- `server/` small Next.js server that holds the Claude API key. Deploy it to Vercel.

Both run in demo mode with no keys: the app ships two sample lectures and canned answers, and the server returns a sample pack until `ANTHROPIC_API_KEY` is set.

## Run the iPhone app

```
brew install xcodegen
cd ios
xcodegen
open Backrow.xcodeproj
```

Pick your team under Signing & Capabilities, then run on an iPhone (the microphone and speech recognition need a real device; the Simulator works for everything else and falls back to the sample transcript in demo mode).

The scheme uses `Products.storekit`, so subscriptions are local and free in Xcode. If the App Store returns no products (TestFlight before the subscriptions exist), purchases are simulated and the app says "Test mode · nothing is charged".

## How a pack is made

1. Audio is transcribed on the iPhone with Apple's speech recognition, in 50-second chunks (on device when the phone supports it for that language). The recording is never sent to our server.
2. A PDF sends its text layer (up to 60 pages). A scanned PDF with no text is sent as the file itself (up to 30 pages, 3.2 MB).
3. The server makes two Claude calls side by side: notes + key terms + mind map + flagged items, and flashcards + quiz. Structured outputs, low effort.
4. Ask sends the transcript (cached with prompt caching) plus the last 8 turns.

## Turn on real notes

1. Deploy `server/` to Vercel (import the repo, root directory `server`).
2. Add `ANTHROPIC_API_KEY` in the Vercel project's environment variables. Optional: `CLAUDE_MODEL`, `APP_KEY`, `PACK_DAILY_LIMIT` (default 8), `ASK_DAILY_LIMIT` (default 40), and `UPSTASH_REDIS_REST_URL` / `UPSTASH_REDIS_REST_TOKEN` so limits hold across server instances. See `server/.env.example`.
3. Check `https://<your-app>.vercel.app/api/health` says `"mode": "claude"`.
4. Put that address in `ios/Backrow/App/AppConfig.swift` as `apiBaseURL` (and `appKey` if you set `APP_KEY`).

Long lectures can take a couple of minutes; the pack route allows 300 seconds, which needs a Vercel plan that allows that duration.

## Subscriptions

Backrow Pro: weekly $7.99 with a 3-day free trial, yearly $59.99. Free users get 3 packs and 5 Ask questions. Create the two auto-renewable subscriptions in App Store Connect with the ids in `AppConfig.swift` (`com.backrow.pro.weekly`, `com.backrow.pro.yearly`) in one group, and change the bundle id `com.backrow.app` in `project.yml` if it's taken.

Entitlements are checked on the phone with StoreKit 2. The server doesn't check subscriptions; it rate-limits per install and per IP instead. Before launch, consider verifying purchases on the server (App Store Server API) so the daily limit can differ for Pro.

## Before submitting

- Add a privacy policy URL in `AppConfig.privacyURL` (App Store requires one; recordings, transcripts and Claude processing need to be described).
- The app tells students to ask the lecturer before recording. Recording laws differ by place.
- Notes are written by AI and can be wrong; the Me tab says so.

## Not tested yet

Nothing in `ios/` has been compiled; it was written on Linux. Build in Xcode and send any errors. The server builds and was checked against a fake Claude (packs, refusals, cut-off answers, gibberish, rate limits, refunds on failure), but not against the real Claude API.

## Ideas for later

Live captions while recording, YouTube and Zoom links as sources, spaced repetition for the flashcards, sharing a pack with classmates, exam countdowns from the flagged dates.
