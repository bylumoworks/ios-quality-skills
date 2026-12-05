# Review the behavior, then the implementation

## Accessibility

Separate visual styling, actionable traits, and focus. Test the actual custom control by touch and assistive input, including disabled, selected, and indeterminate states. In modals, check first focus, traversal, Escape and restoration after close. For long text or mixed fonts, check that an accessibility size does not hide the primary action. Verify Rotor navigation and Voice Control names with the relevant features enabled, not just strings in the source. VoiceOver timing and spoken order need a device.

## Native interaction and adaptive design

Name the canonical navigation destination. Verify state after back, dismissal, interrupted editing and a narrow iPad split. Observe whether a keyboard or a pointer can reach the same action as touch. Use content and semantic color to convey state before visual decoration. Test feedback with dark appearance, increased contrast and Reduce Motion; a visual presentation must not be the only way to discover a state change.

## UX, responsiveness and continuity

Measure cold launch to the first useful action, warm return, and interactive hitches as separate questions; fix data loss before milliseconds. Compare equivalent inputs and multiple runs. Model delivery, rendering and storage independently in concurrent search. Test state restoration after termination, not merely background/foreground. In localization, verify text length, currency, calendar, pluralization and right-to-left layout independently. Practical examples: search, undo and time.

## Data, permissions and platform handoffs

Give each URL/action stable identity and consume it once. Try a genuinely terminated app and an already-open scene. Verify content access after revocation and permissions after denial. Test import cancellation without overwriting existing data. Keep locally unsent edits when sync fails; define conflict and deletion semantics before testing across two devices. Do not infer widget gallery, notification delivery, an App Clip invocation, a real purchase, or extension completion from a preview.

## Release, device and diagnostics

Reconcile build number, scheme, target membership and OS availability before testing. Check data preservation on update and a fresh install separately. Before comparing screenshots, record locale, storefront, device slot, actual asset source, revision and any inheritance. After deployment, verify the public result rather than treating a dashboard draft as live. Use local launch arguments for fixtures without letting those flags leak into production. Preserve logs/reproduction steps, not user data.
