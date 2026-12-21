# Scaling Laws for iOS

The Release workflow runs on version tags and manual dispatch. Its macOS job installs the same Godot version as the other builds, exports the Xcode project, validates both plists and compiles the Release target for an unsigned arm64 device. Publishing a tagged GitHub release requires this job to pass. The **ios-xcode** Actions artifact contains the project with its frameworks, game pack and privacy manifest. Keep the entire folder together.

## Local build

Use a Mac with Xcode, the iOS SDK, Godot 4.7.2 and its matching export templates. From the repository root, choose an unused output folder and a build number higher than the last upload for this version.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
IOS_BUILD_NUMBER=7 IOS_OUT="$PWD/export/ios-7" tools/ios_release.sh
open export/ios-7/ScalingLaws.xcodeproj
```

The marketing version comes from project.godot. CI uses the workflow run number for the build. Check it against App Store Connect before uploading, especially after a rerun.

## Signing and TestFlight

1. Open ScalingLaws.xcodeproj. In Signing & Capabilities, replace the placeholder team XXXXXXXXXX with the Apple Developer team and enable automatic signing. Confirm that net.aieat.scalinglaws matches the registered identifier and App Store Connect record. Change the export preset before rebuilding if the identifier differs.
2. On an iPhone and iPad, check portrait layout, notch and gesture insets, audio interruption and touch scrolling. Buy a laptop, buy to a doubling, train and take funding. Select a bonus and relaunch. Confirm that it survives model resets and expires at Paradigm Shift.
3. Background the app during training for over a minute. Verify one offline award, then force-quit after backgrounding and reopen. Saves and the rolling backup remain inside the app sandbox at `user://save.json` and `user://save.json.bak`.
4. Review the icon, privacy manifest, encryption declaration, store privacy answers, age rating, support URL and device screenshots against the actual build. In Xcode select a generic iOS device, use Product → Archive, then Validate App and Distribute App through App Store Connect. Test the signed build in TestFlight before submission.

No signing key, provisioning profile or App Store Connect token is required by CI. The workflow does not submit or upload a signed app.
