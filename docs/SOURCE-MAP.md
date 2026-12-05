# Source map

This index maps 105 chapter-level entries in the local 58th-edition PDF. Titles and page references are for navigation in [the author's edition](https://bestinclassiosapp.com/). Mapping is not implementation or verification. A blank case means no dedicated lab yet.

## Introduction
[Related review notes](FIELD-GUIDE.md#review-the-behavior-then-the-implementation)

| Page | Source topic | Dedicated lab |
| ---: | --- | --- |
| 5 | Welcome | — |
| 8 | How to Use These Books | — |
| 14 | What’s Not in this Book Series | — |

## Accessibility
[Related review notes](FIELD-GUIDE.md#accessibility)

| Page | Source topic | Dedicated lab |
| ---: | --- | --- |
| 16 | Developing an Accessibility Mindset | — |
| 21 | The 10,000 Foot View: Basics | [`toggle`](RECIPES.md) |
| 34 | VoiceOver | [`focus`](RECIPES.md) |
| 50 | The Rotor Control | — |
| 76 | Custom and System Actions | — |
| 88 | The Switch Control | — |
| 99 | Voice Control | — |
| 112 | Customized Accessibility Content | — |
| 124 | Behaviors Overview | — |
| 126 | Focus | [`focus`](RECIPES.md) |
| 136 | Reading Content | — |
| 152 | Image Adjustments | — |
| 162 | Textual Context | — |
| 172 | Navigation and Interactions | — |
| 191 | Dynamic Type | [`adaptive`](RECIPES.md) |
| 227 | Adaptable Interfaces | — |
| 246 | Posting and Consuming Accessibility Notifications | — |
| 270 | User Preferences in SwiftUI | — |
| 289 | Convenience Functions | — |
| 302 | Contextual Scenarios | — |
| 318 | SwiftUI Techniques | — |
| 344 | Accessibility Settings | — |
| 355 | Assistive Access | — |
| 356 | Accessibility Inspector | — |
| 378 | Accessibility Shortcuts | — |
| 384 | Epilogue: Are You Done? | — |

## Design
[Related review notes](FIELD-GUIDE.md#native-interaction-and-adaptive-design)

| Page | Source topic | Dedicated lab |
| ---: | --- | --- |
| 387 | Can You Learn Design? | — |
| 398 | What, Exactly, Is Your App? | — |
| 416 | Embracing Scattering Thoughts | — |
| 428 | The Fidelity Problem | — |
| 438 | Finding Your App’s Voice | — |
| 450 | Navigation | [`navigation`](RECIPES.md) |
| 469 | Bars | — |
| 492 | Modality | [`navigation`](RECIPES.md) |
| 505 | Feedback and Reinforcement | — |
| 520 | Color | — |
| 541 | Copy | — |
| 551 | Playfulness | — |
| 563 | Gestures | — |
| 572 | Device Considerations | — |
| 585 | Feeling at Home | — |
| 597 | Keep or Cut | — |
| 603 | Epilogue: An Endless Cycle of Tiny Improvements | — |

## User Experience
[Related review notes](FIELD-GUIDE.md#ux-responsiveness-and-continuity)

| Page | Source topic | Dedicated lab |
| ---: | --- | --- |
| 606 | Easy Flying | — |
| 612 | Onboarding | — |
| 627 | Launch Time | — |
| 641 | On-Demand Resources | — |
| 653 | Scrolling Performance | — |
| 675 | Quick Look Preview | — |
| 688 | In-App Purchases and Subscriptions | — |
| 706 | Search | [`search`](RECIPES.md) |
| 722 | Loading States | — |
| 736 | State Restoration | — |
| 752 | Custom View Controller Transitions | — |
| 774 | Localization and Internationalizations | [`localization`](RECIPES.md) |
| 791 | Micro Animations | — |
| 802 | Haptics | — |
| 812 | Undo and Redo | [`undo`](RECIPES.md) |
| 831 | Context Menus | — |
| 856 | Reloading Data | — |
| 877 | Leveraging Hardware Keyboards | — |
| 897 | The Pointer on iPadOS | — |
| 913 | Handoff | — |
| 924 | Text that Works | — |
| 945 | SF Symbols | — |
| 968 | Getting Data In and Out | — |
| 987 | Controller Considerations | — |
| 999 | Your App’s Website | — |
| 1010 | Epilogue: The Feeling of Feeling Right | — |

## iOS Technologies and Frameworks
[Related review notes](FIELD-GUIDE.md#data-permissions-and-platform-handoffs)

| Page | Source topic | Dedicated lab |
| ---: | --- | --- |
| 1012 | The Heart of iOS | — |
| 1018 | App Clips | — |
| 1031 | AirPrint | — |
| 1042 | AirDrop | — |
| 1055 | CloudKit | — |
| 1078 | CKSyncEngine | — |
| 1102 | Dark Mode | — |
| 1115 | Drag and Drop | — |
| 1140 | Reacting to Low Power Mode | — |
| 1149 | Live Photos | — |
| 1163 | Machine Learning | — |
| 1188 | Maps | — |
| 1205 | Multiple Windows and Scenes | — |
| 1222 | Notifications | — |
| 1239 | PencilKit | — |
| 1257 | Security and Privacy | — |
| 1275 | Safari Services | — |
| 1291 | Siri Shortcuts | — |
| 1308 | Share and Action Extensions | — |
| 1325 | Spotlight Search | — |
| 1338 | Quick Actions | — |
| 1356 | VisionKit | — |
| 1378 | WidgetKit | [`widget`](RECIPES.md) |
| 1406 | URL Schemes | — |
| 1419 | Always Onward | — |

## Developer tips
[Related review notes](FIELD-GUIDE.md#release-device-and-diagnostics)

| Page | Source topic | Dedicated lab |
| ---: | --- | --- |
| 1422 | Environment Variables and Launch Arguments | — |
| 1430 | Property List Keys | — |
| 1435 | simctl | — |
| 1440 | vmmap | — |
| 1445 | plutil | — |
| 1448 | Leveraging Schemes | — |
| 1453 | Development Assets | — |
| 1456 | How to Focus | — |

## Original adjacent cases

Archive schema migration, DST-safe recurrence and storefront media slot validation are original lab cases. App localization and App Store localization are separate checks. These demonstrations are not presented as chapter implementations.

## Companion project targets

| Source target | Proposed reproduction boundary | Status in the lab |
| --- | --- | --- |
| Main iOS app | Help a user find, save, undo and resume a record | Ten original in-app labs, including one UIKit bridge; no reproduction of the source app |
| App Clip | Verify scoped invocation, size and handoff | No dedicated target |
| Widget extension | Verify installation, rendered state and route delivery | Original WidgetKit target; gallery/tap verification tracked separately |
| Action extension | Verify incoming content, cancellation and completion | No dedicated target |
| Share extension | Verify file ownership, validation and handoff | No dedicated target |
