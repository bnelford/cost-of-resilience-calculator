# Cost of Resilience Calculator

[![CI](https://github.com/bnelford/cost-of-resilience-calculator/actions/workflows/ci.yml/badge.svg)](https://github.com/bnelford/cost-of-resilience-calculator/actions/workflows/ci.yml)
[![Live demo](https://img.shields.io/badge/demo-live-7ff5c6)](https://bnelford.github.io/cost-of-resilience-calculator/)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![No build step](https://img.shields.io/badge/build%20step-none-brightgreen)](index.html)

An interactive simulator for the trade-off between uptime and spend. Set an SLO target and what a
minute of downtime costs the business, lay out the components in your service path, and dial
replicas up and down to see what each extra nine actually costs.

The web version is one self-contained HTML file. No framework, no build step, no network calls, no
tracking. There is also a native [iOS app](#ios-app), which you build with Xcode.

**[Try it live →](https://bnelford.github.io/cost-of-resilience-calculator/)** · Background and
write-up on [beaunelford.org](https://beaunelford.org/tools/cost-of-resilience.html).

![Cost of Resilience calculator with a three-component service path](docs/screenshot.png)

---

## Contents

- [Why](#why)
- [Using it](#using-it)
- [How the model works](#how-the-model-works)
- [Assumptions and limits](#assumptions-and-limits)
- [Running locally](#running-locally)
- [iOS app](#ios-app)
- [Refreshing catalog prices](#refreshing-catalog-prices)
- [Running the tests](#running-the-tests)
- [Deployment](#deployment)
- [License](#license)

## Why

Availability targets usually get argued in the abstract: "we need four nines." This tool turns that
into an economic question. Each extra nine costs more infrastructure, and each minute of downtime
costs the business something. Somewhere the curves cross, and past that point more redundancy is
money spent for no return. The calculator makes that point visible so engineering, reliability,
and finance can argue from the same numbers.

## Using it

1. **Goal settings.** Pick a target SLO (99.0% to 99.999%), enter revenue or impact per minute of
   downtime, choose a period (year, quarter, month), and pick a cloud provider for catalog prices.
2. **System components.** Start from a preset (*Simple web + DB*, *Web + cache + DB*, *Large
   distributed*), add components from the catalog, or add your own. For each one, set per-instance
   availability, hourly cost, and replica count.
3. **Results.** Overall availability, gap to target, expected downtime, downtime cost, and monthly
   and annualized run-rate all recalculate as you type.
4. **Optimize mix.** Tries every combination of 1 to 6 replicas per component. Of the mixes that
   meet the target, it picks the one with the lowest infrastructure plus downtime cost over the
   selected period. If none meet the target, it picks the one that comes closest.

## How the model works

For a component with per-instance availability `a` and `n` replicas, the component is down only
when every replica is down:

```
A_component = 1 − (1 − a)^n
```

Components sit in series, so the service is up only when every component is up:

```
A_service = Π A_component
```

From there:

```
downtime minutes = (1 − A_service) × minutes in period
downtime cost    = downtime minutes × impact per minute
monthly run-rate = Σ hourly cost × replicas × 730
annualized       = monthly run-rate × 12
```

## Assumptions and limits

These are simplifications, and they all bias toward optimism:

- **Independent failures.** Replicas never fail together. Real systems share zones, regions,
  deploys, config, and dependencies, so correlated failure is the common case.
- **Perfect failover.** A surviving replica takes the full load instantly with no failover time.
- **Strict series path.** No partial degradation, retries, or graceful fallbacks are modelled.
- **Illustrative prices.** Catalog prices are representative retail on-demand rates kept in
  `index.html`. They are not live quotes and leave out storage, egress, licensing, and discounts.
- **Exhaustive search.** *Optimize mix* checks 6ⁿ combinations for n components. On a laptop that's
  about 0.1 s for the 7-component preset and 0.6 s for 8, and each further component multiplies
  the time by about 6.

Use it to frame a conversation, not to size a production system.

## Running locally

Open `index.html` in a browser. That's it.

To serve it over HTTP instead:

```bash
python3 -m http.server 8000
# then open http://localhost:8000/
```

## iOS app

`ios/` is a native SwiftUI version for iPhone and iPad (iOS 18+). It uses the same model and catalog,
works offline, and saves your scenario on the device. It has no third-party dependencies.

| Results and service path | Cost vs availability | First-run tour |
| --- | --- | --- |
| <img src="docs/ios/iphone-results.png" width="240" alt="iPhone app after optimizing: 99.9999% availability, $893 downtime cost and $12,264 infrastructure a year"> | <img src="docs/ios/iphone-chart.png" width="240" alt="Chart of infrastructure, downtime and total cost against nines of availability, with the current mix marked"> | <img src="docs/ios/iphone-tour.png" width="240" alt="Tour card explaining how to add replicas to the service path"> |

On iPad, results and the chart stay beside the controls:

<img src="docs/ios/ipad.png" width="560" alt="iPad app with controls on the left and results and the cost chart on the right">

### Build and run

You need a Mac with Xcode 26 or later and an iOS simulator installed.

**In Xcode:** open `ios/CostOfResilience.xcodeproj`, pick a simulator, and press Run (⌘R).

**From the command line,** build the app, then install and open it in a simulator:

```bash
xcodebuild build -project ios/CostOfResilience.xcodeproj -scheme CostOfResilience \
  -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath ios/build

xcrun simctl boot 'iPhone 17'   # skip if it is already running
open -a Simulator
xcrun simctl install 'iPhone 17' ios/build/Build/Products/Debug-iphonesimulator/CostOfResilience.app
xcrun simctl launch 'iPhone 17' org.beaunelford.CostOfResilience
```

If `xcodebuild` or `simctl` isn't found, point the command line tools at Xcode with
`sudo xcode-select -s /Applications/Xcode.app`.

**On your iPhone or iPad:** in Xcode, open the `CostOfResilience` target's *Signing & Capabilities*,
pick your team, and change the bundle identifier to one of your own. Then select the device and press
Run. With a free Apple account, you also have to trust the certificate on the device under *Settings →
General → VPN & Device Management*, and the app stops opening after 7 days until you rebuild it.

### Test

```bash
xcodebuild test -project ios/CostOfResilience.xcodeproj -scheme CostOfResilience \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

CI runs the unit tests; the UI tests only run locally.

### Differences from the web version

It differs from the page in three ways: results that would round to 100% show extra digits instead,
*Optimize mix* skips combinations that can't win (same answer, without the 6ⁿ search), and presets
and optimizations can be undone. The app also charts cost against availability, showing where more
nines stop paying for themselves; the page doesn't have this chart. A short tour runs on first launch; *Show tour* at the bottom of the
screen replays it.

The catalog and presets are copied into `Model/Catalog.swift`. If you change them in `index.html`,
change them there too; a test compares the two.

## Refreshing catalog prices

`scripts/update-catalog.js` pulls retail on-demand prices from the public AWS Price List API, the
Azure Retail Prices API, and (optionally) the GCP Cloud Billing Catalog, and writes
`catalog.generated.json`:

```bash
node scripts/update-catalog.js
GCP_API_KEY=... node scripts/update-catalog.js   # include GCP
```

The page doesn't read that file. Its Content Security Policy blocks all network access, so you copy
any updated prices into the `catalog` object in `index.html` by hand. The AWS download is a
region-wide price file and can be tens of megabytes.

The script only fetches public HTTPS endpoints on the expected hosts, follows same-host redirects
only, sends the GCP key in a header instead of the URL, and redacts secrets from error output.

## Running the tests

Requires Node.js 22+ (for the built-in `WebSocket`) and Google Chrome or Chromium.

```bash
npm test
```

The calculator tests drive the real page in headless Chrome over the DevTools protocol. If Chrome
isn't in a standard Linux location, point at it:

```bash
CHROME_PATH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" npm test
```

## Deployment

Every pull request and push to `main` runs the web tests and the iOS unit tests. Each push to `main`
that passes the web tests deploys `index.html` to
GitHub Pages at <https://bnelford.github.io/cost-of-resilience-calculator/>.

## License

[MIT](LICENSE) © Beau Nelford
