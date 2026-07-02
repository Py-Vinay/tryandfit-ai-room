# TryandFit AI Room — Project Context

## What this is
A Flutter virtual try-on MVP app. User uploads/takes a photo of themselves,
picks an outfit (from catalog, camera, gallery, or AI-described text), and
gets an AI-generated image of themselves wearing it. Monetized via credits.

## Identity
- App name: TryandFit AI Room
- Package/bundle ID: `com.nextgenapp.tryandfitairoom`
- Firebase project ID: `tryandfit-ai-room`

## Tech stack
- Flutter (Windows dev machine, Flutter SDK at `C:\src\flutter`, Android Studio)
- State management: Riverpod (`flutter_riverpod`)
- Navigation: `go_router`
- Backend: Firebase — Auth, Firestore, Storage (all enabled and working)
- AI try-on engine: Gemini via `firebase_ai` package (Vertex AI backend)

## Firebase status — IMPORTANT
- Firebase Auth (Google Sign-In): enabled and fully wired.
- **Firestore and Storage: ENABLED** — billing was sorted, both are live.
  Firestore rules are currently in **test mode** (open read/write). Production
  rules have NOT been configured yet — do not assume they are locked down.
- `lib/firebase_options.dart` is **hand-written**, not generated via
  `flutterfire configure` (the Firebase CLI login is broken on this machine —
  known bug, Node v24 + Firebase CLI v13+ on Windows, firebase-tools #10681).
  Only the **web** platform config is filled in. Android/iOS platform blocks
  will throw `UnsupportedError` — don't attempt to run on Android/iOS.
- `lib/main.dart` calls `Firebase.initializeApp()` using
  `DefaultFirebaseOptions.currentPlatform` — working (tested via
  `flutter run -d chrome`).
- Do NOT attempt `flutterfire configure` or `firebase login` again — known
  broken. Prefer hand-editing `firebase_options.dart` from Firebase Console.
- **Vertex AI** is enabled in the Firebase Console (required for Firebase AI
  Logic / `firebase_ai` package with `FirebaseAI.vertexAI()` backend).

## Build philosophy (user's explicit preference)
Sequenced, methodical build order — foundational decisions (data models,
schema, auth) before UI binding. Don't jump ahead to features the user
hasn't asked for yet.

## Current state of the app (as of 2026-07-01)
All 12 screens exist as real, working Flutter/Dart code and the app runs
successfully via `flutter run -d chrome`. The full AI try-on pipeline is
wired end-to-end:

1. Splash
2. Onboarding — Google Sign-In fully wired (real Firebase auth call)
3. Home
4. Camera — uses `image_picker`
5. Outfit Source Picker — Camera / Gallery / "Describe with AI" + catalog link
6. AI Describe Outfit — 8 category text inputs
7. Outfit Catalog — placeholder data (no Firestore stream yet)
8. Processing — **real AI pipeline**: uploads photos → Gemini generates
   try-on → uploads result → navigates to result screen
9. Result — displays Gemini-generated image via `Image.memory()` (bytes
   stored in Riverpod to avoid Firebase Storage CORS issues on Flutter Web)
10. Credits / store — purchase handler is placeholder (no real IAP yet)
11. Profile — shows real Google name/photo/email; Sign Out works
12. History — placeholder data (no Firestore stream yet)

## AI Try-On implementation — IMPORTANT details

### Package
`firebase_ai: 2.3.0` in pubspec.yaml.

### Critical: use vertexAI() backend, NOT googleAI()
`FirebaseAI.googleAI()` uses `DeveloperSerialization` which throws
`UnimplementedError('inlineData content part not yet supported')` when
Gemini returns an image in the response. This is an unimplemented feature
in v2.3.0. Always use `FirebaseAI.vertexAI()` which uses `VertexSerialization`
and correctly parses image response parts.

### Model and config
```dart
_model = FirebaseAI.vertexAI().generativeModel(
  model: 'gemini-2.5-flash-image',
  generationConfig: GenerationConfig(
    responseModalities: [ResponseModalities.image, ResponseModalities.text],
  ),
);
```
Note: the enum is `ResponseModalities` (plural) — `ResponseModality` (singular)
does not exist in this SDK version.

### Prompt structure (lib/shared/services/gemini_service.dart)
Two variants depending on outfit source:

- **Photo outfit (camera/gallery)** — images are interleaved with short
  labels: `TextPart('Image 1 (...)')` → `InlineDataPart(userPhotoBytes)`
  → `TextPart('Image 2 (...)')` → `InlineDataPart(outfitPhotoBytes)` →
  a single imperative instruction (`_buildSwapPrompt()`). Current version
  (2026-07-03) is a 4-paragraph prose block: (1) keep identity/pose from
  Image 1, (2) completely remove the current garment incl. sleeves/collar
  and replace with Image 2's garment matching color/pattern/sleeve-length
  exactly, draping realistically over the pose, (3) **fill any
  newly-exposed skin (e.g. bare arms if new garment has shorter sleeves)
  with matching natural skin tone — don't leave old garment fragments
  visible**, (4) keep original lighting/background, seamless anatomically
  correct skin-to-garment transition. Point (3) was adapted from a prompt
  the user got directly from Gemini, in response to a real symptom (see
  history below).
  History of fixes, in order, each addressing a distinct real symptom
  (don't re-try earlier ones blind — check terminal `[GeminiService] ...`
  debug logs first):
  1. Pre-2026-07-02: single TextPart before two unlabeled images — model
     conflated which image was which.
  2. 2026-07-02: added labels + long numbered rule list — model echoed
     the ORIGINAL photo back almost unchanged (rule list diluted the
     actual edit instruction).
  3. 2026-07-02: replaced rule list with one short imperative sentence —
     ruled out via debug logs that this was a safety block
     (`finishReason=stop`, no `blockReason`, no `safetyRatings`), so
     Gemini was completing normally and just choosing not to edit much.
  4. 2026-07-03: found the *actual* root cause of #3 — `image_picker`'s
     `imageQuality` param is a no-op on Flutter Web, so picked files keep
     their real format (e.g. PNG for product-mockup outfit photos), but
     the code was hardcoding `InlineDataPart('image/jpeg', ...)`
     regardless. Fixed by threading the real `XFile.mimeType` (only
     available at pick time, lost if you reconstruct `XFile(path)` later)
     through `TryOnSessionState.userPhotoMimeType` /
     `outfitPhotoMimeType` from `camera_screen.dart` /
     `outfit_source_picker_screen.dart` → `processing_screen.dart` →
     `GeminiService.generateTryOn()`. This alone got the swap working.
  5. 2026-07-03: with mimeType fixed, swap worked but old garment's
     sleeves stayed visible under the new (shorter-sleeve) garment —
     added the "fill newly-exposed skin" paragraph above to fix.
  Also added (2026-07-03): `safetySettings` on the model set to
  `HarmBlockThreshold.none` for all 4 categories — added while chasing
  symptom #3, turned out not to be the cause, but left in since it's low
  risk and rules out safety filtering as a variable going forward.
- **Described outfit (AI Describe flow)** — `_buildDescriptionPrompt()`:
  unchanged, still the older numbered-rule style with a single person
  image + text description built from `AiOutfitDescription.toPrompt()`.
  Not yet updated to the current prose style — worth revisiting if it
  shows the same symptoms (no-op echo, or old-garment remnants).

### Image display on Flutter Web (CORS workaround)
Firebase Storage download URLs cannot be loaded via `Image.network()` on
Flutter Web due to CORS headers on the Storage bucket. Fix: store the raw
`Uint8List` result bytes in `TryOnSessionState.resultImageBytes` and display
using `Image.memory()`. The Storage URL is still uploaded for persistence
but is NOT used for the immediate result display.

### Processing flow (lib/features/processing/screens/processing_screen.dart)
1. Upload user photo → Storage → userPhotoUrl
2. Upload outfit photo (camera/gallery only) → Storage → outfitPhotoUrl
3. Read local bytes via `XFile.readAsBytes()` — do NOT fetch from Storage
   URLs (CORS issue on Flutter Web)
4. Call `GeminiService.generateTryOn()` → resultBytes (Uint8List)
5. `setResultImageBytes(resultBytes)` → stored in Riverpod for display
6. `uploadGeneratedImage(resultBytes, sessionId)` → Storage → resultImageUrl
7. `setResultImageUrl(resultImageUrl)` + `completeTryOn(docId, url)` in Firestore
8. Navigate to result screen

## Firestore schema (all collections live)
- `users/{uid}` — email, displayName, photoUrl, credits, createdAt,
  isSubscribed, subscriptionExpiresAt
- `tryOnHistory/{docId}` — userId, sessionId, userPhotoUrl, outfitSource,
  outfitPhotoUrl, outfitId, outfitName, aiPromptUsed, status, resultImageUrl,
  errorMessage, creditsCost, createdAt, completedAt
- `creditLedger/{docId}` — userId, type, creditsDelta, productId,
  priceInSmallestUnit, currencyCode, relatedTryOnId, createdAt
- Models in `lib/shared/models/` map to/from these docs.

## Design system — DO NOT change without explicit user request
- Vibrant violet dark theme. Background `#15131C`, accent `#7C3AED`,
  lighter accent `#A855F7`, lavender `#C9A6FF`. Defined in
  `lib/core/constants/app_constants.dart` (AppColors) and
  `lib/core/theme/app_theme.dart`.
- Fonts: Manrope (headlines), Inter (body) — via `google_fonts`.
- AI Describe Outfit screen inputs use a specific "shiny gradient sheen"
  treatment (diagonal violet gradient, lavender border) — iterated
  deliberately. See `AppTheme.outfitDescribeInputDecoration` and
  `lib/shared/widgets/category_input_field.dart`.
- Category label text (13px/600-weight) is intentionally LARGER than
  input/typed text (12px) — deliberate premium hierarchy, not a bug.
- The 8 outfit categories in this exact order are final: Top wear, Bottom
  wear, Footwear, Jacket/coat, Headwear, Eyewear, Accessories, Jewelry.

## Known gaps / pending work (priority order)
1. **Outfit swap quality** — prompt improved with explicit image labels +
   numbered rules; needs real-world testing to confirm Gemini is actually
   replacing clothing correctly.
2. **Firestore rules** — currently test mode (open). Production rules needed
   before any real launch.
3. **History screen** — placeholder data. Needs `tryOnHistoryStream(uid)`
   from `FirestoreService` wired into the screen.
4. **Outfit Catalog** — placeholder data. Needs real Firestore
   `outfitCatalog` collection + screen wired.
5. **Firebase Functions + Nano Banana AI** — placeholder only.
6. **In-app purchases** — 4 product IDs defined in `AppConfig.allProductIds`;
   purchase handler is a no-op placeholder.
7. **Save photo** button on result screen — currently a no-op.

## Environment quirks already discovered (avoid re-debugging these)
- `dart`/`flutter` need `C:\src\flutter\bin` on PATH — already fixed.
- npm script execution was blocked by PowerShell execution policy — fixed
  via `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned`.
- A stray 32-bit PowerShell shortcut caused early install failures — use
  64-bit "Windows PowerShell" (`$env:PROCESSOR_ARCHITECTURE` = `AMD64`).
- `flutter create .` will overwrite `lib/main.dart` — if that happens,
  restore the version with Firebase init + ProviderScope router.
- Firebase CLI login is broken on this machine — do not retry it.
- `firebase_ai` v3.x requires `firebase_core ^4.0.0` which is incompatible
  with current `firebase_core ^3.6.0` constraints — do not try to upgrade
  `firebase_ai` past `^2.3.0` without also upgrading all Firebase packages.

## How to talk to this user
- Keep explanations short, simple, step-by-step. Don't jump ahead.
- Always state the exact folder path before any terminal command.
- This user is a non-technical-background founder learning as they build —
  confirm one step worked before moving to the next.
