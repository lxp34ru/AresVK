# NoSsDetection — outgoing screenshot service action

The Orwell label is **«Не оповещать о скриншоте»**, under «Приватность» in the AresVK panel reached from native application settings. The adapter defaults off, is enabled only by an explicit switch, lasts until process restart, and is disabled by Reset. It is not part of the 30 visual settings imported/exported as JSON.

This is a source adapter for Hvosty 1.0.4 (29), not physical-device acceptance. No real Hvosty screenshot, native network request or other participant's notification has been tested. A switch being available does not establish that every native screenshot route has been covered.

## Evidence and route

Read-only inspection used the user's supplied decrypted IPA. No closed executable is committed. The main executable UUID is `1fb9605646003aad97c14d93bdb85ebe`; its SHA256 is `ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36`.

| Framework | UUID | SHA256 |
| --- | --- | --- |
| DMJOcean | `032dd954d4443b5fb26bdacf29c20ecb` | `688160453259352433f0cd4350aa98eec5539a63c49ac51efc341fc4a1c659d3` |
| UZSpruceOak | `6c394ae505f034708f21023b44d2e436` | `1f25e5eaeacb1d424acab33a7dc105869fa0a9cb305c4a2fee92b108072dcc01` |
| FFOrbit | `e9473b6d37ad3861bb9ba33f309b87c6` | `94acbada5f96f72843b660c924a7aba8fe26589f82f4ead18635a94c8a3cc89a` |
| GWFalconCobalt | `393216bd3c2333ec822d4d7cc4f662ca` | `00240f3a75ec7ad9a8f2e1b81a2421718173fa89c4165dcb5ae9455bed8c013d` |

The main image's `MessengerNetworkClientExternal` protocol exposes `performWithMethod:parameters:headers:topPriority:processingQueue:response:failure:`. DMJOcean's `VKClient` implements that selector with encoding `@68@0:8@16@24@32B40@44@?52@?60`. Its factory constructs a `VKAPIRequest`, installs a one-argument `VKAPIRequestResult` handler and the processing queue, then calls its own `process:` (`@24@0:8@16`). `VKAPIRequest` directly inherits `KITHTTPRequest`.

GWFalconCobalt metadata describes `API.messages.sendService` with `peer`, `action` and `random_id`; its action enum contains `chat_screenshot`, also present as a literal in the parameters builder. The wire key `action_type` is corroborated by the [public method description](https://github.com/vknet/vk/discussions/1142); that older description is not a runtime trace of this host. The adapter accepts only `messages.sendService` with exactly `action_type=chat_screenshot`, a nonzero signed 64-bit `peer_id` and signed 64-bit `random_id`. Canonical decimal strings and integer NSNumbers normalize to the same identity; booleans, floating values, overflow and extra fields are rejected.

The previous `ViewScreenshotProtector` experiment has been replaced. Both of its native registration methods lead to the same screenshot notification callback; selecting the alternate registration method was not proof of suppressing an outgoing peer report.

## Cancellation and boundaries

Only the two `VKClient` selectors above are wrapped. Compatibility requires the exact host and framework UUIDs, class ownership/hierarchy, own-method encodings, implementation image ownership before installation, and unchanged captured implementations afterwards. The feature remains off while both wrappers are installed. A conflict disables it.

The perform wrapper establishes a synchronous thread-local scope for this client and immutable peer/random identity. Unrelated nested performs mask the outer scope; exceptions restore it. The process wrapper handles only an exact `VKAPIRequest` inside the matching scope, after rechecking the method and parameters. Changed payloads, different clients, other threads and unscoped calls reach the original process method once.

The matched request is claimed before any callback, cancelled using the verified native `cancel`, and completed through the factory's own handler with `VKAPIRequestResult.resultWithError:request:` using `NSURLErrorCancelled`. An existing native `cancelBlock` is rejected before mutation because it could deliver its own completion. The native `KITQueue.dispatch:` uses the request's processing queue, or the native main queue when absent. A repeated submission of the same matching object does not cancel or complete it twice. The original factory still returns its own request object. No success is fabricated, and the opaque SDK response/failure blocks are never invoked directly.

Simply pre-cancelling and continuing native queuing was rejected: the HTTP queue's early-cancelled branch can return without delivering the newly created handler. Completion is therefore explicit through the native result/handler contract, before entering the original transport pipeline.

Unknown request shapes are left to the original client. An unexpected handler/delivery queue or implementation conflict disables the adapter; native behavior may then include the ordinary notification. This experimental adapter is not a blanket guarantee of notification suppression.

The code does not change UIKit screenshot observers, capture/recording flags, protected-view behavior, ordinary messages, read receipts, typing/upload events, authentication, headers, server permissions or another participant's data. It records no native IDs, request contents, credentials or screenshots.

## Validation and remaining acceptance

The current production library at `e346ca6` passed [Apple run 50459084283](https://github.com/lxp34ru/AresVK/actions/runs/50459084283), including the full ARM64 build, architecture check and targeted analyzer. [ARM64 artifact with revision and hashes](https://github.com/lxp34ru/AresVK/actions/runs/50459084283/artifacts/17298126461) is compilation evidence, not a signed application or native notification result.

`Tests/test_screenshot_policy.m` executes the shared Foundation policy against test-owned objects: 100 valid integer combinations, negative event/scalar boundaries, changed identities, nested masking, exceptions, deferred single completion, synchronous reentry, cross-thread exclusion and 1000 concurrent scoped cancellations. It does not execute Hvosty or prove its callback timing. The independent Simulator fixture also rejects activation in a different host and shows the actual unavailable reason.

Before device acceptance, use two consenting test accounts with a signed authorized Hvosty build:

1. With the switch off, establish the host's normal screenshot/report behavior in a chat that supports it.
2. Enable the switch from native Settings → AresVK → «Приватность», capture the screen, and check both accounts. Require no outgoing screenshot notice, no error loop, no stuck UI and no duplicate completion.
3. Send ordinary messages and typing/upload activity, change chats, use an unrelated screenshot/share route, and verify those still behave normally.
4. Disable, Reset and cold-launch separately; require normal host behavior to return and the switch to remain off after restart.
5. Check native protected/captured view behavior independently; this feature must not change it.

No signed current Hvosty device build or physical result is available. All 85 Mach-O images in the supplied host package are device-only, so independent Simulator/Test Host success cannot substitute for this matrix.
