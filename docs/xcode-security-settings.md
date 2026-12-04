# Xcode Security Settings

Security build settings decisions for Bundle Report.

## Enabled settings

- `ENABLE_ENHANCED_SECURITY`: set at the project level (Debug and Release) so every target inherits it.
- `ENABLE_HARDENED_RUNTIME`: already enabled on the app target before this audit; required for notarization.
- Entitlements in `BundleReport/BundleReport.entitlements` (wired through `CODE_SIGN_ENTITLEMENTS` on the app target):
  - `com.apple.security.hardened-process`
  - `com.apple.security.hardened-process.enhanced-security-version-string` to `2`
  - `com.apple.security.hardened-process.hardened-heap`
  - `com.apple.security.hardened-process.dyld-ro`
  - `com.apple.security.hardened-process.platform-restrictions-string` to `2`
  - `com.apple.security.hardened-process.checked-allocations` (hardware memory tagging) with
    `com.apple.security.hardened-process.checked-allocations.soft-mode`:
    soft mode logs simulated crash reports instead of terminating. It only takes effect on M5 or later Macs.
    Review any simulated crash reports from M5 hardware before turning soft mode off.

## Disabled settings

- `ENABLE_POINTER_AUTHENTICATION` to `NO` (app target only):
  Sparkle 2.10.1 ships as a prebuilt `Sparkle.xcframework` with only `arm64` and `x86_64` slices.
  An `arm64e` app can't load a non-`arm64e` framework, so pointer authentication stays off until Sparkle ships `arm64e`.
  Revisit when upgrading Sparkle: check with `lipo -archs` on `Sparkle.framework/Versions/B/Sparkle`.
  The test target inherits `YES` and builds `arm64e`, which is fine because it doesn't link Sparkle.

## Deferred

- `ENABLE_HARDWARE_CHECKED_POINTER_ARITHMETIC_SLICE`: checked pointer arithmetic applies only to iOS and watchOS,
  and needs pointer authentication, so it doesn't apply to this macOS app.
- C, C++ and Objective-C warning, static analyzer and clang-tidy settings, and `ENABLE_C_BOUNDS_SAFETY` /
  `ENABLE_CPLUSPLUS_BOUNDS_SAFE_BUFFERS`: the project is pure Swift, so they have nothing to check.
  Revisit if C-family sources are added.
- `ENABLE_APP_SANDBOX` (out of scope for this audit, noted for completeness): Bundle Report reads other apps' bundles,
  signatures and Library files across the disk, which the App Sandbox would block.
