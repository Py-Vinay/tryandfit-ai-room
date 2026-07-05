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
  **Firestore rules are locked down** (as of 2026-07-04) — no longer test
  mode. Source of truth is [firestore.rules](firestore.rules) at the repo
  root; deployed manually by pasting into Firebase Console → Firestore
  Database → Rules tab (Firebase CLI is broken, see below, so no
  `firebase deploy`). Users can only read/write their own `users`,
  `tryOnHistory`, and `creditLedger` documents, and only the fields the
  app's code actually writes. **Known gap**: credit purchases (`addCredits`
  in `firestore_service.dart`) have no server-side receipt verification —
  rules only bound the credits delta to known pack amounts
  (10/50/150/999), they can't verify a purchase actually happened. Closing
  that fully needs the Cloud Functions work (see Known gaps below).
  **Storage rules are also locked down** (as of 2026-07-04) — source of
  truth is [storage.rules](storage.rules), deployed the same manual way
  via Firebase Console → Storage → Rules tab. Uploads live at
  `tryons/{uid}/{sessionId}/{fileName}`; a user can only read/write their
  own `uid` folder, capped at 15MB, images only. **Related gap, now
  fixed** (2026-07-04): the app previously had no router guard forcing
  sign-in before reaching camera/processing screens — see the router
  auth guard note in "Resolved" at the end of Known gaps below.
- `lib/firebase_options.dart` is **hand-written**, not generated via
  `flutterfire configure` (the Firebase CLI login is broken on this machine —
  known bug, Node v24 + Firebase CLI v13+ on Windows, firebase-tools #10681).
  **web** and **android** platform config are filled in (as of 2026-07-03).
  **iOS** platform block still throws `UnsupportedError` — don't attempt to
  run on iOS until that's added the same way.
- Android platform scaffold (`android/` folder) was added 2026-07-03 via
  `flutter create --platforms=android .`, then hand-corrected: Flutter's
  default template uses a placeholder `com.example.tryandfit_ai_room`
  package — this was fixed to the real `com.nextgenapp.tryandfitairoom` in
  `android/app/build.gradle.kts` (`namespace`/`applicationId`) and by
  moving `MainActivity.kt` into the matching `com/nextgenapp/tryandfitairoom`
  folder with an updated `package` declaration. The Android Firebase app
  values in `firebase_options.dart` came from a `google-services.json`
  downloaded from Firebase Console (an Android app for this package was
  already registered there from an earlier attempt) — that file itself was
  NOT added to the project; only the values were hand-copied into the
  `android` FirebaseOptions block, consistent with this project's
  options-in-Dart-code approach (no Google Services Gradle plugin needed).
- **Google Sign-In on Android: confirmed working end-to-end as of
  2026-07-04.** Needed two separate fixes, not just one: (1) code —
  `AuthService.signInWithGoogle()` in `auth_provider.dart` was calling
  `signInWithPopup`, a **web-only** Firebase Auth API that fails
  immediately on Android with "popup is only supported for web based
  application" — fixed with a `kIsWeb` branch using the `google_sign_in`
  package + `signInWithCredential` for native platforms; (2) config — the
  debug keystore's SHA-1 fingerprint
  (`9F:B6:79:8A:BC:73:2E:D4:5C:74:F6:1C:67:3B:D9:60:F4:93:B5:4F`) had to
  be added to the Android app's settings in Firebase Console. If Android
  sign-in ever breaks again, check the code path first, not just the
  fingerprint.
- `lib/main.dart` calls `Firebase.initializeApp()` using
  `DefaultFirebaseOptions.currentPlatform` — confirmed working on both web
  (`flutter run -d chrome`) and Android (`flutter run -d <deviceId>`).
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
3. Home — "New try-on" goes to Camera; unchanged by the Outfit Collection
   redesign below (deliberately left alone, see that section)
4. Camera — reached only from Home's "New try-on" now. Restyled
   (2026-07-05) to a card-list ("Take a photo" / "Choose from gallery"),
   matching Add an Outfit's look — no longer a viewfinder-style capture UI.
5. Outfit Collection (`my_outfits_screen.dart`) — the Outfits tab.
   "My outfits" / "Catalog" tab switcher, see "Outfit Collection redesign"
   section below for the full picture. Replaces the old direct-to-generate
   Outfit Source Picker flow.
6. Add an Outfit (`outfit_source_picker_screen.dart`) — Camera / Gallery /
   "Describe with AI", reached from the Outfits tab's "+" tile. Repurposed
   (2026-07-05): now *saves* into the personal collection, does not
   generate a try-on.
7. AI Describe Outfit — 8 category text inputs; "Save outfit" now saves
   into the collection instead of generating (2026-07-05).
8. Outfit Detail (`outfit_detail_screen.dart`) — new screen. The **only**
   place a try-on can be started from now (see redesign section below).
9. Processing — **real AI pipeline**: uploads photos → Gemini generates
   try-on → uploads result → navigates to result screen
10. Result — displays Gemini-generated image via `Image.memory()` (bytes
    stored in Riverpod to avoid Firebase Storage CORS issues on Flutter Web)
11. Credits / store — purchase handler is placeholder (no real IAP yet)
12. Profile — shows real Google name/photo/email; Sign Out works
13. History — real Firestore stream, working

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
  6. 2026-07-04: swap worked for a plain solid-color t-shirt but failed
     (output identical to input, no edit) for a plaid/checkered
     long-sleeve button-up — notably, the person's own photo is *also*
     wearing a plaid button-up shirt. Debug logs showed no error/safety
     block/explanatory text either time — Gemini just silently returned
     an unedited image for the plaid case. Hypothesis: the model
     under-edits when the new garment looks structurally/visually
     similar to what's already worn, and/or struggles to commit to
     faithfully reproducing a complex pattern. Added an explicit clause
     to `_buildSwapPrompt()`: perform a full replacement even if the new
     garment looks similar in style to the current one, and faithfully
     reproduce complex patterns (plaid/checkered/striped/printed) rather
     than simplifying them. **Confirmed working** by the user — plaid
     shirt swap succeeded after this fix.
  7. 2026-07-04: with an outfit-source photo of a *model wearing* the
     garment (rather than a flat product shot), the swap succeeded but
     added a structural detail that wasn't there (an extra pocket) —
     likely the model guessing at ambiguous/partially-occluded detail
     from the model-wearing angle rather than replicating exactly what's
     visible. Added a clause: only include structural details (pockets,
     buttons, zippers, seams, logos) that are clearly visible in Image 2,
     don't invent or duplicate anything, and keep partially-hidden areas
     plain rather than guessing. **Confirmed working** — pocket count
     matched the source after this fix, and the user separately confirmed
     color fidelity is also correct. As of 2026-07-04 the photo-swap
     prompt is confirmed working across solid-color, complex-pattern,
     and model-worn-photo outfit sources — no known open issues with it.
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
- `myOutfits/{docId}` — userId, name, source (camera/gallery/aiDescribed),
  photoBase64 (null for aiDescribed), aiDescriptionMap (null otherwise),
  createdAt. Added 2026-07-05, see "Outfit Collection redesign" below.
- `outfitCatalog/{docId}` — name, category, imageUrl, affiliateLink,
  tags, isFeatured, createdAt. Now a REAL collection (added 2026-07-05,
  see "Developer Mode" below) — write-restricted to
  `AppConfig.developerEmail` only, public read.
- `appConfig/analytics` — single doc, `estimatedCostPerGenerationUsd`.
  Read/write restricted to `AppConfig.developerEmail`.
- Models in `lib/shared/models/` map to/from these docs.

## Developer Mode (2026-07-05)

Hidden section for `AppConfig.developerEmail` only
(`vinayverma6230@gmail.com`) — Profile screen shows a "Developer" menu
item only for this signed-in email, and both the go_router redirect and
Firestore rules independently enforce the same restriction server-side
(the hidden menu item is not the real security boundary).

- **Catalog tab** (`lib/features/developer/screens/developer_screen.dart`
  + `catalog_editor_screen.dart`) — add/edit/delete real `outfitCatalog`
  entries by hand: name, category, a pasted product image URL (not an
  upload — keeps full retailer-CDN quality and avoids Firestore's 1MB
  doc limit), optional affiliate link. This is the real implementation
  of the outfit catalog — `my_outfits_screen.dart`'s Catalog tab now
  streams from this collection instead of a hardcoded placeholder list.
- **Analytics tab** (`lib/features/developer/screens/analytics_screen.dart`)
  — real-data usage metrics: total/completed try-ons, signups, credits
  given away, try-ons/signups by day (last 7), most tried-on outfits.
  One editable "estimated cost per generation" (USD) — explicitly a
  manual estimate, multiplied by try-on count. **No real Google Cloud
  Billing integration exists** — showing actual Storage/Gemini API costs
  was discussed and explicitly deferred (needs Cloud Billing Export to
  BigQuery + a secure backend, blocked on the same broken-CLI/no-Cloud-
  Functions gap as purchase verification). Revenue/margin/profit are
  deliberately not shown — in-app purchases are still a no-op placeholder.
- **Amazon Associates affiliate links** — user has a real Amazon
  Associates account (`tryandfitapp-20`), gets affiliate links via the
  SiteStripe "Get Link" toolbar on any product page, pastes them into the
  Catalog editor's affiliate-link field. An earlier plan to use Admitad +
  a Myntra product feed was superseded by this simpler manual-entry
  approach — Admitad/live-feed integration is a possible future upgrade,
  not an active task.
- **Real pipeline bug found via catalog testing**: `processing_screen.dart`
  never sent a catalog outfit's actual photo to Gemini — only its name as
  text (fine when catalog was placeholder-only, wrong once real product
  photos existed, since the swap prompt is far more accurate than the
  text-description fallback). Fixed by fetching the image's bytes via
  `http.get()` and routing through the same swap prompt as camera/gallery
  outfits. **Any new outfit source with a real photo URL must use this
  same bytes-fetch pattern** — easy to regress back to the weak
  text-only path if skipped.
- `_buildSwapPrompt()` now also explicitly preserves left-right placement
  of logos/pockets (a mirrored-logo symptom appeared once the photo swap
  above started actually running for catalog items).
- **Flutter Web gotchas hit while building this** (all confined to the
  Developer screens, watch for the same patterns elsewhere): mutating a
  `TextEditingController.text` inside `build()` can cascade into
  mouse-tracker assertion storms — use a plain dialog with its own
  controller instead; a `GridView` nested inside a `ListView` can throw
  layout assertions on web — prefer plain `Row`/`Expanded` for small
  fixed-count grids; a `ListTile` wrapped in a colored `Container`
  (`DecoratedBox`) throws an assertion — wrap it in `Material` instead,
  since `ListTile` paints its ink/background onto the nearest `Material`.

## Outfit Collection redesign (2026-07-05)

The Outfits tab used to jump straight into "pick a source → Generate",
which never required the user to have their own photo set first —
reachable without ever visiting Camera, causing a wasted credit + crash.
Replaced with a proper collection model:

- **Outfits tab → `MyOutfitsScreen`**: a "My outfits" / "Catalog" tab
  switcher (user's explicit choice over two other mockup layouts shown).
  "My outfits" has an in-grid "+" tile (the only add entry point — an
  appbar "+" button was tried and removed as redundant). Long-press a
  personal outfit for **Rename** / **Remove from collection**.
- **Add an Outfit** (`outfit_source_picker_screen.dart`) now *saves* into
  `myOutfits` instead of generating — reached via the "+" tile. New
  outfits get an immediate default name ("My outfit"), no naming dialog.
- **`OutfitDetailScreen`** is the only place a try-on can start from now.
  Tapping "Try on":
  - If the photo was just captured via Home's "New try-on" button, it's
    used directly — no prompt (the user just deliberately provided it).
  - Otherwise (came straight to the Outfits tab), it **always** shows a
    2-option sheet: "Take a photo" / "Choose from gallery". A "Continue
    with default photo" option existed briefly but was explicitly removed
    per user feedback — don't re-add without asking.
  - The "just came from New try-on" signal is `TryOnSessionState.
    justCapturedUserPhoto`, a one-shot flag set by `setFreshUserPhoto()`
    and implicitly cleared the moment any outfit is picked (see
    `_withFreshOutfit()` in `tryon_session_provider.dart`). An earlier
    version used "is there a photo in session state at all" instead,
    which was buggy — a photo left over from an earlier *completed*
    try-on in the same session incorrectly skipped the prompt for later
    outfits too.
  - `UserModel.defaultPhotoBase64` / `FirestoreService.setDefaultPhoto()`
    still exist (model field + Firestore rule) but are now **unused** —
    left in place rather than doing a bigger removal sweep.
- **Real bug fixed**: `TryOnSessionState.copyWith()` only overwrites
  fields it's explicitly given, so switching between outfit types
  (catalog → photo-based → AI-described) left the *previous* type's
  fields sitting in state — e.g. a stale `aiDescription` could silently
  override a freshly-picked photo outfit, since `GeminiService.
  generateTryOn()` prefers `aiDescription` over `outfitName` whenever
  it's non-null. Fixed by `selectCatalogOutfit`/`updateAiDescription`/
  `setOutfitPhotoBytes` all building a wholly fresh state via
  `_withFreshOutfit()` instead of merging. **If a "wrong outfit in
  result" bug ever resurfaces, check this class of issue first** —
  easy to reintroduce if a new outfit-selection method skips
  `_withFreshOutfit()`.
- `camera_screen.dart` restyled to the same card-list look as Add an
  Outfit (shared `lib/shared/widgets/source_card.dart`).
- New `lib/shared/widgets/upload_progress_overlay.dart` (spinner + step
  text like "Preparing your photo…" → "Saving…") added to all three
  photo-picking flows — no real byte-level progress exists for these
  steps (image compression, Firestore writes), so this uses discrete
  step messages rather than a fake percentage, matching how the
  Processing screen already communicates multi-step async work.
- `outfit_catalog_screen.dart` deleted (merged into `MyOutfitsScreen`'s
  Catalog tab). `TryOnSessionNotifier.setOutfitPhoto()` (path-based, dead
  code) removed during the state-management fix.
- **`myOutfits` Firestore rules were added and the user confirmed
  republishing them** 2026-07-05. A composite index (`myOutfits`: userId
  Asc + createdAt Desc) was flagged as needed — not explicitly confirmed
  created, but no index errors surfaced during testing.
- **Tested on web only so far** (via the user's own separate browser
  session — Google Sign-In's popup can't complete inside the automated
  Claude Code preview browser, so that tool could only be used for
  pre-auth screens / static checks). **Not yet tested on Android.**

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
1. **Resume Android testing (in progress as of 2026-07-05)** — the earlier
   "USB device malfunctioned" hardware issue resolved itself on a later
   reconnect (same cable), `adb devices -l` now shows `RZ8R41FZ1FZ`
   cleanly. App built and installed successfully via `flutter run -d
   RZ8R41FZ1FZ`; user signed in and started testing New Try-On → Outfit
   Collection → Try On on-device, but disconnected before finishing.
   Resume here: re-run `flutter run -d RZ8R41FZ1FZ` (device id may have
   changed, re-check with `flutter devices`) and continue the test pass,
   including native "Save to phone" (still never tested natively) and a
   general check of the whole Outfit Collection redesign on Android
   (web-only confirmed so far).
2. **Google Cloud Billing integration + timeseries chart** — discussed
   2026-07-05, explicitly deferred by the user ("keep it aside for
   later"). Real Storage/Gemini API cost data needs Cloud Billing Export
   to BigQuery plus a secure backend to query it (calling Billing APIs
   directly from the Flutter client would expose sensitive billing
   access) — blocked on the same broken-CLI/no-Cloud-Functions gap as
   purchase verification below. A real timeseries chart of already-
   tracked usage data (try-ons/day, estimated cost/day) would need a new
   charting library dependency — also not yet added.
3. **Firebase Functions for purchase verification** — the credits-purchase
   flow (`addCredits` in `firestore_service.dart`) has no server-side
   receipt verification; Firestore rules only bound the credits delta to
   known pack amounts, they can't confirm a real purchase happened. Would
   also unblock #2 above.
4. **In-app purchases** — 4 product IDs defined in `AppConfig.allProductIds`;
   purchase handler is a no-op placeholder (client writes credits directly
   in "test mode" — see gap #3 above).
5. **Verify Purchase History screen** — code is written (see Resolved
   section below), Firestore index created, but the user hasn't yet
   explicitly confirmed the screen renders correctly end-to-end. Don't
   assume done — ask/check before building on top of it.
6. **Settings menu item** — the only remaining no-op `_MenuRow` on the
   Profile screen (`onTap: () {}`); scope undefined — no decisions made
   yet about what settings this app should even have.
7. **Compress/resize uploaded photos before sending to Gemini/Storage** —
   discussed 2026-07-04, deferred. `image_picker`'s `imageQuality` is a
   no-op on Flutter Web (see AI Try-On mimeType bug above), so this needs
   its own resize/re-encode step (e.g. `image` package or canvas-based
   resize) that works on both web and Android — not just flipping a flag.
   Benefit: faster uploads, lower Storage/bandwidth cost; Gemini's image
   models work at fixed internal resolutions anyway so raw multi-MP
   photos don't add fidelity.

Resolved: outfit swap quality (confirmed working 2026-07-03, see AI Try-On
section above), Firestore rules, Storage rules (both locked down
2026-07-04), and the router auth guard (2026-07-04 — `appRouter` in
`app_router.dart` now redirects signed-out users to onboarding for every
route except splash/onboarding itself; the previously-fake "Continue as
guest" button was removed and "Continue with Apple" now shows a
"not available yet" message instead of faking success, since neither
performed real Firebase sign-in and would have been immediately bounced
back by the new guard).

Also resolved: **History screen** (2026-07-04) — was never actually
placeholder data (already used the real `tryOnHistoryStream(uid)`; that
old note was stale). Fixed two real, separate bugs found along the way:
(1) a crash in `TryOnResult.fromMap` casting an already-converted
`DateTime` back to `String` — see `_parseDate` helper in
`tryon_result.dart`; (2) the `tryOnHistoryStream` query (`where('userId')`
+ `orderBy('createdAt')`) needs a Firestore composite index, which didn't
exist — created manually via Firebase Console (Firestore → Indexes),
fields `userId` Ascending + `createdAt` Descending, scope Collection.
Also added a base64-thumbnail feature (`lib/shared/utils/image_utils.dart`,
`userPhotoThumbnailBase64` field on `tryOnHistory` docs) to work around
Storage-URL CORS on Flutter Web — confirmed showing correctly for new
entries; older entries (created before this field existed) correctly fall
back to a generic icon, which is expected, not a bug.

Also resolved (2026-07-04): 3 of 6 Profile screen placeholder items
(originally).
- **"Try-ons" stat** — was hardcoded `'24'`; see live-stream note below.
- **Help & support** — opens a `mailto:` link to `AppConfig.supportEmail`
  via the new `url_launcher` package dependency.
- **Privacy policy** — `AppConfig.privacyPolicyUrl` points to
  `tryandfitairoom.app`, a domain that isn't actually registered
  (confirmed via `DNS_PROBE_FINISHED_NXDOMAIN` when tested) — rather than
  link out to a broken page, or fabricate placeholder legal text, it now
  shows an honest in-app dialog ("coming soon" + support email contact).
  Swap in a real `launchUrl` call once a real privacy policy page exists.

Also resolved: **Purchase History screen** (2026-07-04) — new screen
`lib/features/credits/screens/purchase_history_screen.dart`, route
`AppRoutes.purchaseHistory`, reads the existing live `creditLedger`
collection via new `FirestoreService.creditLedgerStream(uid)`. Needed the
same fix pattern as History: (1) pre-emptively fixed the same
`createdAt`-cast-as-String bug in `CreditTransaction.fromMap` before it
ever crashed, (2) needed its own new Firestore composite index (collection
`creditLedger`, fields `userId` Ascending + `createdAt` Descending, scope
Collection) since Firestore doesn't share indexes across collections even
for the identical query shape.

Also resolved: **Saved Looks feature** (2026-07-04) — the last of the big
Profile placeholders. New `isSaved` boolean field added directly to
existing `tryOnHistory` docs (no new collection) via
`FirestoreService.setSaved(docId, bool)`. Heart/favorite toggle buttons
added to History tiles, Saved Looks tiles, and the Result screen's app
bar. New screen `lib/features/profile/screens/saved_looks_screen.dart`
(route `AppRoutes.savedLooks`) filters on `userId` + `isSaved` via
`FirestoreService.savedLooksStream(uid)` — another new composite index
needed (collection `tryOnHistory`, fields `userId` Ascending, `isSaved`
Ascending, `createdAt` Descending). Each Firestore rules change (`isSaved`
field, later `resultThumbnailBase64` field — see below) required a fresh
manual republish in Firebase Console; forgetting this produces
`permission-denied` errors that look like the generation itself failed.
The Result screen's own `resultDocId` is threaded through
`TryOnSessionState` so it knows which Firestore doc to toggle without a
live stream.

Also resolved: **History/Saved Looks thumbnails showed the wrong image**
(2026-07-04) — they were showing `userPhotoThumbnailBase64` (the
*original uploaded* photo), not the actual generated result. Fixed by
generating a second thumbnail from the Gemini result bytes
(`resultThumbnailBase64`, generated in `processing_screen.dart` right
after generation completes, passed to `completeTryOn()`) and having
`TryOnThumbnail` (`lib/shared/widgets/tryon_thumbnail.dart`) prefer it
over the original-photo thumbnail. Older entries from before this field
existed correctly fall back to the old thumbnail — expected, not a bug.

Also resolved: **View/download the result image** (2026-07-04) — the
Result screen's "Save photo" button was a no-op, and tapping a
History/Saved Looks tile did nothing. Fixed with a platform-aware
`viewOrDownloadImage()` helper (`lib/shared/utils/image_utils.dart`): on
Flutter Web, opens the Storage URL directly in a new tab via
`url_launcher` — this is plain browser navigation, not a script-mediated
fetch, so unlike `Image.network()` it isn't blocked by Storage's CORS
restriction, and the user can right-click "Save image as". On
Android/iOS, pushes a new `PhotoViewerScreen`
(`lib/shared/widgets/photo_viewer_screen.dart`) that displays the image
in-app and has a real "Save to phone" button using the new `gal` package
dependency (`Gal.putImageBytes()`) to save directly to the device photo
gallery — required adding
`android.permission.WRITE_EXTERNAL_STORAGE` (maxSdkVersion 29) to
`AndroidManifest.xml`. **Confirmed working on web; NOT yet tested on
Android** — see Known gaps above.

Also resolved: **Profile stat counts didn't update live** (2026-07-04) —
"Try-ons" and "Saved" counts used one-time `.count().get()` aggregation
queries (`FutureProvider`s), which only refetch on a fresh provider
instance (i.e. a full page reload), not when the underlying data changes
via `setSaved()` or a new generation elsewhere in the app. The installed
`cloud_firestore` version only supports one-time aggregate fetches, not
live listeners for `.count()`. Fixed by switching both to plain (uncapped)
snapshot-listener streams (`FirestoreService.tryOnCountStream()` /
`savedLooksCountStream()`, both `StreamProvider`s) that derive the count
from `snap.docs.length` — costs more bandwidth than a true aggregate
count but is negligible at this app's scale and actually updates live.

Purchase History screen (2026-07-04) — code written and index created,
**final UI verification still pending** (see Known gaps item #5). Fixed
the same `createdAt` cast bug pre-emptively in `CreditTransaction.fromMap`
(`credit_transaction.dart`) before it ever caused a crash, using the same
`_parseDate` pattern from `TryOnResult`. Added
`FirestoreService.creditLedgerStream(uid)` (same query shape as
`tryOnHistoryStream`) — as expected, this needed its own separate
Firestore composite index (collection `creditLedger`, fields `userId`
Ascending + `createdAt` Descending, scope Collection), created by the user
2026-07-04. New screen: `lib/features/credits/screens/purchase_history_screen.dart`,
route `AppRoutes.purchaseHistory` (`/purchase-history`), wired into
`app_router.dart` and Profile's "Purchase history" menu item. Displays
each ledger entry with a friendly label/icon per `TransactionType`,
credits delta (+/-, colored), and price if present (currently always
absent — every `addCredits()` call writes null price/currency since real
IAP receipts aren't wired up yet).

Separately: this session hit a severe machine-wide memory shortage
(~95% used) that stalled Flutter builds completely (0% CPU, no Chrome
debug instance would even spawn, `Get-CimInstance` calls took minutes).
Closing Chrome tabs and killing orphaned `dart`/`dartvm`/`dartaotruntime`
processes helped only briefly — available memory kept dropping anyway,
and a full PC restart was ultimately needed to recover. If this pattern
recurs (system-wide unresponsiveness, not just one stalled build), check
memory early (`(Get-Counter '\Memory\Available MBytes').CounterSamples.CookedValue`)
and recommend a restart sooner rather than continuing to chase it
process-by-process.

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
- **This machine runs low on memory during long dev sessions, and it can
  look exactly like a code bug.** Reconfirmed 2026-07-05: many
  `flutter run`/preview restarts in one session left 32+ Chrome processes
  and dozens of orphaned `dart`/`dartaotruntime`/`dartvm` processes,
  memory at 90% used — and Flutter Web started throwing inconsistent
  rendering errors (assertion failures, "Unexpected null value") that
  reproduced identically on a completely untouched screen right after a
  fresh boot, proving it wasn't the specific widget code being tested.
  Quick fix, no restart needed: `Get-Process | Where-Object {
  $_.ProcessName -match '^dart$|^dartvm$|^dartaotruntime$' } |
  Stop-Process -Force` frees memory immediately. **If Flutter Web errors
  look bizarre or inconsistent across unrelated screens, check memory
  first** (`(Get-Counter '\Memory\Available MBytes').CounterSamples.CookedValue`)
  before debugging the widget code — and avoid repeatedly restarting the
  preview browser to "reproduce" an issue, since that adds to the exact
  pressure causing it.

## How to talk to this user
- Keep explanations short, simple, step-by-step. Don't jump ahead.
- Always state the exact folder path before any terminal command.
- This user is a non-technical-background founder learning as they build —
  confirm one step worked before moving to the next.
