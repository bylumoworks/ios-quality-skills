#!/usr/bin/env bash
# legacy-api-scan.sh — find legacy / superseded iOS API usage in Swift sources.
#
# Usage: legacy-api-scan.sh [--summary] [--strict] [path ...]
#   path       files or directories to scan (default: .)
#   --summary  print only per-rule counts
#   --strict   exit 1 when anything is found (for CI); default exit 0
#
# Each hit names the modern replacement. Hits are hints, not verdicts:
# the deployment target may require the legacy API (see references/modernization.md).

set -u
summary=0; strict=0; paths=()
for a in "$@"; do
  case "$a" in
    --summary) summary=1 ;;
    --strict) strict=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) paths+=("$a") ;;
  esac
done
[ ${#paths[@]} -eq 0 ] && paths=(.)

# id | category | extended regex | advice
IFS= read -r -d '' rules <<'EOF'
previewprovider|swiftui|:[[:space:]]*PreviewProvider\b|Deprecated in the iOS 27 SDK; use the #Preview macro (Xcode 15+).
observableobject|state|:[[:space:]]*(.*,[[:space:]]*)?ObservableObject\b|Use @Observable (iOS 17+); @Published becomes a plain var.
stateobject|state|@StateObject\b|With @Observable types use @State (iOS 17+).
observedobject|state|@ObservedObject\b|With @Observable types use a plain property or @Bindable (iOS 17+).
environmentobject|state|@EnvironmentObject\b|\.environmentObject\(|Use @Environment(Type.self) + .environment(obj) (iOS 17+).
foregroundcolor|swiftui|\.foregroundColor\(|Use .foregroundStyle(_:) (iOS 15+).
cornerradius|swiftui|\.cornerRadius\(|Use .clipShape(.rect(cornerRadius:)) (cornerRadius modifier is deprecated).
edgesignoring|swiftui|\.edgesIgnoringSafeArea\(|Use .ignoresSafeArea(_:edges:) (iOS 14+).
animation-novalue|swiftui|\.animation\(\.[A-Za-z]+(\([^)]*\))?\)|Pass value: — .animation(_:value:) (iOS 15+); value-less form is deprecated.
onchange-old|swiftui|\.onChange\(of:[^)]*\)[[:space:]]*\{[[:space:]]*[A-Za-z_]+[[:space:]]+in\b|Single-parameter onChange closure is deprecated; use { old, new in } or { } (iOS 17+).
onappear-task|swiftui|\.onAppear[[:space:]]*\{[[:space:]]*Task[[:space:]]*\{|Use .task { } — it is cancelled automatically when the view disappears.
navigationview|navigation|\bNavigationView[[:space:]]*\{|Use NavigationStack or NavigationSplitView (iOS 16+).
navlink-destination|navigation|NavigationLink\(destination:|Use NavigationLink(value:) + .navigationDestination(for:) (iOS 16+).
navbaritems|navigation|\.navigationBarItems\(|Use .toolbar { ToolbarItem(placement:) }.
actionsheet|navigation|\.actionSheet\(|Use .confirmationDialog (iOS 15+).
alert-struct|navigation|\bAlert\(title:|Use .alert(_:isPresented:actions:message:) (iOS 15+).
windows|uikit|UIApplication\.shared\.(windows|keyWindow)\b|Resolve the window from the scene: (scene as? UIWindowScene)?.keyWindow, or pass it in.
statusbar-global|uikit|UIApplication\.shared\.(statusBarStyle|isStatusBarHidden)|Use per-view-controller preferredStatusBarStyle / prefersStatusBarHidden.
traitdidchange|uikit|func[[:space:]]+traitCollectionDidChange\(|Use registerForTraitChanges(_:handler:) (iOS 17+).
edgeinsets|uikit|\.(imageEdgeInsets|titleEdgeInsets|contentEdgeInsets)\b|Use UIButton.Configuration (iOS 15+).
graphicscontext|uikit|UIGraphicsBeginImageContext|Use UIGraphicsImageRenderer.
menucontroller|uikit|\bUIMenuController\b|Use UIEditMenuInteraction (iOS 16+).
sizecategory|a11y|\\\.sizeCategory\b|ContentSizeCategory\b|Use \.dynamicTypeSize / DynamicTypeSize (iOS 15+).
a11y-old-modifier|a11y|\.accessibility\((label|hint|value|hidden|addTraits|removeTraits|identifier):|Use .accessibilityLabel/.accessibilityHint/... dedicated modifiers (iOS 14+).
fixed-font|a11y|\.font\(\.system\(size:[[:space:]]*[0-9]|Fixed point size ignores Dynamic Type; use a text style or .custom(_:size:relativeTo:).
uifont-fixed|a11y|UIFont\.systemFont\(ofSize:[[:space:]]*[0-9]|Use UIFont.preferredFont(forTextStyle:) or UIFontMetrics to scale; set adjustsFontForContentSizeCategory.
dispatch-main|concurrency|DispatchQueue\.main\.async|Prefer @MainActor / await MainActor.run in Swift concurrency code.
dispatch-global|concurrency|DispatchQueue\.global\(|Prefer Task / async let / task groups / actors.
asyncafter|concurrency|\.asyncAfter\(|Prefer try await Task.sleep(for:) inside .task.
timer-publish|concurrency|Timer\.publish\(|Prefer an async loop in .task or TimelineView.
nslocalizedstring|l10n|NSLocalizedString\(|Prefer String(localized:) / LocalizedStringResource with a String Catalog.
dateformatter|l10n|\b(DateFormatter|NumberFormatter)\(\)|Prefer .formatted(...) FormatStyle APIs (iOS 15+); if kept, cache the formatter.
feedbackgen-swiftui|feedback|UI(Impact|Notification|Selection)FeedbackGenerator\(|In SwiftUI prefer .sensoryFeedback(_:trigger:) (iOS 17+).
storereview-old|commerce|SKStoreReviewController\.requestReview|Use @Environment(\.requestReview) (iOS 16+).
storekit1|commerce|\b(SKPaymentQueue|SKProductsRequest)\b|Use StoreKit 2 (Product, Transaction) and StoreKit views.
reloaddata|uikit|\.reloadData\(\)|Consider a diffable data source with snapshots for animated, crash-free updates.
canopenurl|ios27|\.canOpenURL\(|Deprecated in iOS 27: just call open(_:) and handle the failure (completion/return value).
odr|ios27|\bNSBundleResourceRequest\b|On-Demand Resources are deprecated in iOS 27; move optional assets to Background Assets.
appdelegate-lifecycle|ios26|func[[:space:]]+application(DidBecomeActive|WillResignActive|DidEnterBackground|WillEnterForeground|WillTerminate)\(|App-delegate lifecycle callbacks are deprecated (iOS 26); use UISceneDelegate / scenePhase. Building with the iOS 27 SDK requires the scene lifecycle.
orientation-appdelegate|ios27|supportedInterfaceOrientationsFor[[:space:]]|Use UIWindowSceneDelegate.supportedInterfaceOrientations(for:) (deprecated on the app delegate in the iOS 27 SDK).
clgeocoder|ios26|\bCLGeocoder\b|MKPlacemark\b|CLGeocoder / MKPlacemark are deprecated (iOS 26); use MapKit geocoding requests.
openappwhenrun|ios26|\bopenAppWhenRun\b|Deprecated (iOS 26); use supportedModes on the AppIntent.
roundedborder|soft-deprecated|\.textFieldStyle\(\.roundedBorder\)|Replacement since iOS 27: .textFieldStyle(.bordered) + .textInputBorderShape(.roundedRectangle); old style slated for future deprecation.
statusbarhidden|soft-deprecated|\.statusBarHidden\(|Replacement since iOS 27: .toolbarVisibility(.hidden, for: .statusBar); old modifier slated for future deprecation.
mxmetricmanager|soft-deprecated|\bMXMetricManager\b|Replacement: MetricManager (iOS 27); MXMetricManager slated for future deprecation.
EOF

total=0
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
while IFS='|' read -r id cat pattern rest; do
  [ -z "$id" ] && continue
  # pattern may itself contain '|' (alternation); advice is the last field
  advice="${rest##*|}"
  if [ "$rest" != "$advice" ]; then pattern="$pattern|${rest%|*}"; fi
  grep -rnE --include='*.swift' -- "$pattern" "${paths[@]}" 2>/dev/null \
    | grep -vE '/(\.build|DerivedData|Pods|Carthage|SourcePackages|checkouts)/' > "$tmp"
  n=$(wc -l < "$tmp" | tr -d ' ')
  [ "$n" -eq 0 ] && continue
  total=$((total + n))
  if [ $summary -eq 1 ]; then
    printf '%5d  %-20s %-12s %s\n' "$n" "$id" "$cat" "$advice"
  else
    printf '\n[%s] %s  (%d)\n  → %s\n' "$cat" "$id" "$n" "$advice"
    sed 's/^/    /' "$tmp" | cut -c1-220 | head -n 25
    [ "$n" -gt 25 ] && printf '    … %d more\n' $((n - 25))
  fi
done <<< "$rules"

printf '\nTotal hits: %d\n' "$total"
[ $strict -eq 1 ] && [ "$total" -gt 0 ] && exit 1
exit 0
