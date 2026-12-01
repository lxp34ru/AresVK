# Development checkpoint
Target: Hvosty 1.0.4 (29), com.hvosty.app. Reference: supplied OrwellVK 1.2 localization and binary metadata. Inventory is authoritative: 122 entries, 70 partial, 37 planned, 5 local source, 10 agreed exclusions. These are counts of entries, not independently verified working features.

Latest source work: scoped plain-post copy, main-tab redesign getter, Services assistant icon update; fix ARC init-family trampoline, stale profile-menu identity, runtime method lookup and wrong-host startup guard. Added isolated iOS simulator fixture and CI stage, plus persisted initial tab and message badge prototypes. Portable C tests ran locally with ASan/UBSan on eight exact Git-blob-verified files; all passed. No real host device test has been performed. Do not claim a green build until checking the workflow for the actual current HEAD.

Next work:
- Inspect the final CI log and fix any compile, test or simulator failures before promoting readiness. The runner must have a compatible installed runtime for simulator execution.
- Audit main-tab item/root identity, native tab customization route and startup selection without overriding deep links. StartupTab and MsgBadge have partial guarded adapters; verify their real runtime mapping. ActiveTabs and InactiveTabs now have a session-only native current-items prototype. Verify actual setItems semantics, ordering, persistence and host rebuilds.
- Separate text/repost/translation context actions based on actual host menu contracts. FeedCopy currently covers a single plain-text route.
- Implement remaining lawful media export routes using existing authorized native content, bounded transfers and Files picker, no standalone library.
- Investigate precise activity kinds and privacy routes on authorized test fixtures. Do not infer enum values or modify unrelated activity. Preserve the four required planned entries; document actual behavior and technical/access constraints, never simulate completion.
- Finish remaining partial adapters, persistent preference integration, performance measurements, actual UI and device test matrix. Do not change statuses to ready based only on source or compile success.

No credentials or closed binaries are included. Restore point is the git history; never force-push over concurrent changes.

Verified prior CI 46741646259 at a2c353a: ARM64 build, core/local/inventory checks, and actual isolated simulator PASS on iPhone Duo / iOS 27.2. This was not the actual Hvosty binary or the requested iPhone 14 Pro Max. Current HEAD must be separately verified.

Visual preference schema 2 persists 30 explicitly selected UI switches and accepts legacy schema 1 (legacy import leaves existing visual choices intact). Restoration occurs once after verified foreground activation, and import reconciles only allowlisted adapters. Privacy, network/background and media download opt-ins are not imported. The schema does not yet include all AresVK settings; remaining settings must be audited and migrated deliberately.

CI 46743536892 failed in Objective-C test compilation (assert macro and array literal commas); fixed in db133af. Added the bounded visible-cell FeedPostAsImage action with shared post layout hook and add-only Photos export. Actual whole-post composition and host UI remain unverified. Recheck new HEAD CI.

CI 46744534349 at 9a152b7 completed successfully, including isolated simulator. Added experimental HideWidgets exact scoped native cell adapter. This does not establish full Services widget coverage or real host behavior.

User added mandatory full assembled application simulator acceptance. Read-only inspection of actual supplied IPA: 85 Mach-O images, 83 platform 2, two unspecified, none verified platform 7 on ARM64. Full-app simulation BLOCKED by device-only host/dependencies; no legitimate simulator-target build supplied. Added Tools/ipa_preflight.py, synthetic unit tests, and separately built dynamic-library fixture. Do not mark full-app stage complete; keep it distinct from fixture PASS.

CI 46746093374 at 2b4d8a8 completed successfully, including independently linked dylib simulator stage. Added partial DisableTracking for three exact post text analytics callbacks. Remaining tracking routes and actual network behavior remain unverified.

Hardening: cached immutable exact host identity, added verified restriction/blur_mask/is_donut checks to original profile photo route, avoid widget hidden/unhidden churn on repeated layout; simulator tests now require two fresh process launches and exercise actual shared hook installation and restoration on test-owned class. Current HEAD CI still needs verification.

CI 46747705609 at eb4819f completed successfully. Added two subordinate FeedCopy actions via confirmed native repost and legacy article views; actual CMGarnet framework metadata extracted and recorded. Both remain partial; no invented translation route. New HEAD CI pending verification.

Added FeedTranslate/TranslateText partial public Apple system translation bridge for the exact existing post route. Added shared device/simulator build with Swift driver; check compiler/linker and simulator results before claiming readiness. LanguageHeader persistent preference and chat translation remain planned. Fixture checks hosting controller construction only, not actual language download/translation.

CI 46749869542: local/core/inventory/preflight tests and device ARM64 compilation passed. Simulator fixture executable linker failed on non-exported Swift class metadata _OBJC_CLASS_$_AresTranslationBridge. Replaced external class reference with public C/Objective-C entry functions implemented in the dylib; removed duplicate Swift runtime rpath. New CI must verify the fix.

Added LanguageHeader with actual Apple-supported language list on iOS 18+, strict stored language identifier, explicit target translation session, reset and isolated fixture tests. No automatic translation/download on launch. Real translation, chat route and target-host acceptance are not established. Recheck CI.

Music export hardening: conservative storage budget, single active transfer, bounded foreground retry on transient transport errors only, throttled progress, stale task guards, background cancellation when not opted in, and native context-menu/gesture preservation. Expanded portable Foundation tests. No new inventory status, host/device validation still required.

Added EcoGraffities partial preview-image adapter with exact initializer ABI, ARC ownership, bounded resize geometry and actual UIKit fixture image/alpha checks. No proof yet that this reduces the native upload or handles the doc route. Verify current CI, language and audio changes first.

CI 46752036569 at f7e67ad completed successfully for combined language/audio/graffiti changes. New work: FeedDownload/DownloadImage narrow already-loaded editable photo route, and CopyLink manual link-field fallback. No original network file retrieval or batch media route claimed. FeedNoCreators requires proof of exact author-recommendation semantics; channel recommendations are not assumed equivalent. NotifyUpdates has no configured public update source (repo is private). Current HEAD CI must be checked.

Expanded initial FeedDownload/DownloadImage to the original native photo URL if present, with bounded ephemeral transfer, current identity revalidation, Photos file import, cancellation/background cleanup and portable ImageIO tests. Existing image fallback explicitly states lower-resolution possibility. Current HEAD CI required; no new inventory status.

CI 46758078680: core, local (including real PNG validation), inventory and preflight all passed; ARM64 compile found five Objective-C message syntax errors in new photo transfer, fixed along with explicit CGBitmapInfo cast. New CI must verify the combined source.

Added DownloadAllImages same-cell batch originals. Shared transfer now handles single and sequential group transfers, with unique HTTPS URLs, per-file and aggregate limits, all-file validation before one Photos transaction, explicit count and cancellation on disable. Unknown views/other cells not assumed. Current head needs CI verification and actual host validation.

Added DownloadStories/DownloadStory narrow editable still-photo story route using verified native context controller and KUCedar model. Shared original photo transfer cancels only when its own eligibility is invalidated (not unrelated feature toggles). Added story policy matrix and wrong-host fixture check. Current head CI and actual host validation required. DownloadAllStories and video stories remain planned.

CI 46760269602 at f618e49 completed successfully including isolated simulator. Added optional DownloadAllStories own still-photo container adapter to existing panel UIMenu, reusing original transfer and restrictions. Video model distinguishes canDownloadToDevice from canDownloadForOfflineView; offline cache is not treated as export permission. Verify current CI, host return shapes and actual UI before claiming readiness.

Added FeedNoCreators scoped visual adapter to exact authors-list and sibling header, with reference-title policy tests and reuse restoration. Does not conflate creators with channels. Actual sibling/active-feed hierarchy and layout gaps remain unverified. Current head CI needed.

Preflight hardening after ddad31b: nested executable bundle manifests and declared binaries are now checked, malformed metadata and overlapping fat slices fail closed. Local Python preflight tests: 11/11 passed (original and updated files checked by Git blob SHA). Commits def4b225 and 1427ac8. This does not change any feature inventory state or establish actual Hvosty simulator compatibility. Full-host acceptance remains blocked; current HEAD CI must be checked separately.

Media transfer hardening after ef71f89: shared overflow-safe AresTransferBudget.h, test-core integration, exact selected audio response URL, regular/non-symlink download validation, rolling capacity checks for known/unknown direct audio and photo sizes, and aggregate Photos import budget. Portable C test ran on Linux with clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined: 57,460 exhaustive small cases plus boundary/overflow/realistic batch assertions PASS. Git blob SHA verified for header c4ca5e8271456fe0e056dc8c2bfb93fca7011688 and final test 02be31f44f4e6ad1fedd993551591e3d4cff06db. New Foundation assertions are not locally run (no Apple SDK); new HEAD ARM64 build and simulator fixture CI must be checked. Inventory unchanged: 122 positions (70 partial, 37 planned, 5 local, 10 excluded); no claim of finished host features. Full app simulator acceptance still blocked by original device-only IPA. Key commits: 579760e, bdde8f4, d655344.

Added bounded per-original photo retry using the shared transient NSError policy, retaining existing audio retry semantics. A retry is fresh, at most once per file, after a one-second delay, only in active app and before file acceptance. Photo eligibility and add-only authorization are rechecked before each attempt; stale task callbacks and a changed index cannot restart a transfer. Existing complete originals stay staged and there is still just one Photos transaction. Added Foundation retry matrix (128 accepted-error state combinations plus rejection cases) but it has not been run locally; no Apple SDK. Main commits a76eaaf, a5239f0, 19f36e4. Inventory unchanged; verify new HEAD CI and physical host behavior before marking anything ready.
