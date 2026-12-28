# Google Play publishing

Google Play builds and internal testing releases are managed exclusively in [My99apps](https://github.com/Thanoon12k/My99apps/actions). The Android application ID is `com.thahabi.dhakkirni` (it replaced `com.thahabi.dawai`, so it is a new app in Play Console and must also be updated in My99apps). Keep signing credentials in the central repository secrets, not in this repository. The existing testing APK workflow is separate from Google Play. Existing installations under the old package name do not migrate automatically.

See [google-play-listing.md](google-play-listing.md) for the store listing text.
