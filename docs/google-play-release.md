# Google Play release setup — Dawai

Package: `com.thahabi.dawai`. This is a new Android identity; old APK installs and local data are not automatically migrated.

## One-time setup
1. Generate an upload key locally using Java keytool. Keep an encrypted offline backup; never commit it.
2. In repository Settings > Secrets and variables > Actions, add ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD.
3. Restrict the existing Google workload identity service account grant to this repository's numeric ID (1259133998), or use a separate service account for each app. Limit Play permissions per app.
4. On main, manually run Google Play - Dawai with target build. Download the signed AAB artifact and upload it in Play Console Internal testing to establish the package and Play App Signing. Complete the required declarations.
5. After the first manual upload, test target internal. Enable variable PLAY_AUTO_UPLOAD=true only after success. Manual production requires PUBLISH and Google Play production access. Review and testing requirements still apply.

The existing APK workflow produces debug-signed testing artifacts only. It no longer overwrites the old GitHub release. Never distribute these APKs as Play-compatible updates.
The app uses exact alarms and full-screen intents; review Play's restricted permission policies and test alarm reliability on real devices before production. Review health app declaration, privacy policy, data safety and tester requirements. No permission behavior has been changed in this PR.
