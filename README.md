# AK Player — v0.2

Your own Xtream Codes player. v0.2 matches the design you approved:

- Login screen with the AK logo
- Home: AK PLAYER top left, clock and date in the middle, settings gear top right,
  three big tiles (LIVE, MOVIES, SERIES), Expiration and Logged in as in the bottom corners
- **Live:** categories + search on the left, channels in the middle, video on the right
  (double-click the video for full screen)
- **Movies:** categories + search, poster grid, PLAY
- **Series:** poster grid → seasons → episodes
- **Settings:** account info, refresh, log out

---

# Run it on your Windows laptop (first time: about 1–2 hours, mostly downloads)

Do the steps in order. If anything shows red text or an error, take a photo and send it to Claude.

## Step 1 — Install Git
Download from **git-scm.com** → Download for Windows → install with all the default options.

## Step 2 — Install Visual Studio 2022 Community (NOT "VS Code")
1. Go to **visualstudio.microsoft.com** → Visual Studio 2022 **Community** (free).
2. When the installer asks what to install, tick **"Desktop development with C++"**.
3. Click Install. This is a big download (several GB).

## Step 3 — Install Flutter
1. Go to **docs.flutter.dev/get-started/install/windows** and follow the steps for **Desktop**.
2. Unzip Flutter to `C:\src\flutter` (not inside Program Files).
3. Add `C:\src\flutter\bin` to your **Path**:
   Start menu → type "environment variables" → Edit the system environment variables →
   Environment Variables → under *User variables* select **Path** → Edit → New →
   `C:\src\flutter\bin` → OK on every window.
4. Close and reopen **PowerShell**, then run:
   ```
   flutter doctor
   ```
   The **Windows** and **Visual Studio** lines must show a green ✓.
   (Android and Chrome lines can be ✗ for now. That's fine.)

## Step 4 — Turn on Developer Mode
Flutter needs this on Windows: **Settings → Privacy & security → For developers →
Developer Mode: On.** (Windows 10: Settings → Update & Security → For developers.)

## Step 5 — Create the project
In PowerShell:
```
cd $HOME\Documents
flutter create --org com.ak --platforms=windows,android,ios ak_player
```

## Step 6 — Put AK Player's code in
1. Unzip **AK_Player_v0.2.zip**.
2. Copy **`pubspec.yaml`** and the whole **`lib`** folder from the zip into
   `Documents\ak_player`, and click **Replace** when Windows asks.

## Step 7 — Run it
```
cd $HOME\Documents\ak_player
flutter pub get
flutter run -d windows
```
The first build takes a few minutes. Then the AK Player window opens.
Log in with your **real** server URL, username and password.

To test smoothness, close it and run the faster build instead:
```
flutter run -d windows --release
```

### If something goes wrong
- `flutter` is "not recognized" → Step 3's Path was not saved, or PowerShell wasn't reopened.
- `pub get` complains about versions → run `flutter pub upgrade --major-versions`, then try again.
- Error mentioning Visual Studio or CMake → reopen the Visual Studio Installer → Modify →
  make sure "Desktop development with C++" is ticked.
- Anything else → photo of the error to Claude.

---

## Later: phone and TV

Android / Fire TV / Google TV and iPhone need the extra settings below. Do these after it works on Windows.

### Android — `android/app/src/main/AndroidManifest.xml`
Above `<application>`:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-feature android:name="android.hardware.touchscreen" android:required="false"/>
<uses-feature android:name="android.software.leanback" android:required="false"/>
```
On the `<application ...>` tag add: `android:usesCleartextTraffic="true"` and `android:banner="@mipmap/ic_launcher"`.
Inside the main activity's `<intent-filter>` add:
```xml
<category android:name="android.intent.category.LEANBACK_LAUNCHER"/>
```

### iPhone (needs a Mac) — `ios/Runner/Info.plist`
```xml
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsArbitraryLoads</key>
  <true/>
</dict>
```

---

## Notes
- Your login is saved on the device **unencrypted**. Fine for personal use; switch to
  `flutter_secure_storage` before ever publishing.
- Not tested on a real device yet. Expect a few fixes on the first run.
- Next ideas: favorites, last-watched channel, TV guide (EPG), resume movies where you stopped,
  remote-control polish for Fire TV.
