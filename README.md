# BoostUp GH — Native SwiftUI iOS App

Native Swift 6 / SwiftUI iOS application for **BoostUp GH**, built with full API, security, and visual parity with [boostup-apk](../boostup-apk) and [smm-panel](../smm-panel).

## Structure

- `Packages/BoostUpCore`: Swift 6 package containing all models, `SecurityValidators`, `SessionStore`, `BoostUpNetworkClient`, Auth/Order/Wallet/Support/Admin repositories, `BoostUpViewModel` (`@Observable @MainActor`), XCTest suite, and `BoostUpCoreVerifier`.
- `BoostUpGH/`: Native SwiftUI iOS 17+ app target featuring the **Accra Kinetic Ledger** design system (Light & Dark), bundled `Outfit`, `Plus Jakarta Sans`, and `JetBrains Mono` fonts, reusable fintech components, and all 7 screens (`Auth`, `HomeDashboard`, `OrderHub`, `OrdersHistory`, `Wallet`, `Support`, `AdminDashboard`).
- `project.yml`: XcodeGen specification to generate `BoostUpGH.xcodeproj`.

## Running Locally

### Verify Core Package (CLI)
```bash
cd Packages/BoostUpCore
swift run BoostUpCoreVerifier
```

### Open in Xcode (iOS 17+ Simulator / Device)
1. Install Xcode from the Mac App Store (and optionally `brew install xcodegen`).
2. Generate the Xcode project:
   ```bash
   xcodegen generate
   open BoostUpGH.xcodeproj
   ```
3. Select an iPhone Simulator (iOS 17+) and press **Cmd + R**.
