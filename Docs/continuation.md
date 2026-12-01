# Development checkpoint
Target: Hvosty 1.0.4 (29), com.hvosty.app. Reference: supplied OrwellVK 1.2 localization and binary metadata. Inventory is authoritative: 122 entries, 49 partial, 58 planned, 5 local source, 10 agreed exclusions. These are counts of entries, not independently verified working features.

Latest source work: scoped plain-post copy, main-tab redesign getter, Services assistant icon update; fix ARC init-family trampoline, stale profile-menu identity, runtime method lookup and wrong-host startup guard. Added isolated iOS simulator fixture and CI stage. No real host device test has been performed. Do not claim a green build until checking the workflow for the actual current HEAD.

Next work:
- Inspect the final CI log and fix any compile, test or simulator failures before promoting readiness. The runner must have a compatible installed runtime for simulator execution.
- Audit main-tab item/root identity, native tab customization route and startup selection without overriding deep links. Implement only proven routes for ActiveTabs, InactiveTabs, StartupTab and MsgBadge.
- Separate text/repost/translation context actions based on actual host menu contracts. FeedCopy currently covers a single plain-text route.
- Implement remaining lawful media export routes using existing authorized native content, bounded transfers and Files picker, no standalone library.
- Investigate precise activity kinds and privacy routes on authorized test fixtures. Do not infer enum values or modify unrelated activity. Preserve the four required planned entries; document actual behavior and technical/access constraints, never simulate completion.
- Finish remaining partial adapters, persistent preference integration, performance measurements, actual UI and device test matrix. Do not change statuses to ready based only on source or compile success.

No credentials or closed binaries are included. Restore point is the git history; never force-push over concurrent changes.
