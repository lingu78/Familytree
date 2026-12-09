# Släktträd (Familytree)

iOS-app där barn och ungdomar (10–17 år) bygger sitt släktträd. Lekfull men proffsig.
Språk: svenska, norska (bokmål) och engelska.

## Teknik
- SwiftUI + SwiftData, iOS 17+
- Xcode-projektet genereras från `project.yml` med [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- Översättningar i String Catalogs: `FamilyTree/Resources/*.xcstrings`
- CI (`.github/workflows/ci.yml`) bygger och kör tester på varje PR
- TestFlight (`.github/workflows/testflight.yml`) laddar upp varje push till `main` via fastlane

## Komma igång lokalt (Mac med Xcode)
```sh
./scripts/generate-project.sh
open FamilyTree.xcodeproj
```

## Apple och TestFlight
Se [docs/APPLE_SETUP.md](docs/APPLE_SETUP.md).
