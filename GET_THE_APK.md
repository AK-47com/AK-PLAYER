# Get the AK Player APK for your TV (no Flutter install needed)

GitHub builds the APK for you in the cloud, for free. Then your TV downloads it from a link.
About 20–30 minutes the first time. Do this on your laptop.

## Part 1 — Upload the code to GitHub

1. Make a free account at **github.com** (skip if you have one).
2. Top right **+** → **New repository**.
   - Name: `ak_player`
   - Choose **Public**. (Needed so the TV can download the APK without logging in.
     Only the app code goes here. Your IPTV login is never in the code.)
   - Click **Create repository**.
3. On the new page click **uploading an existing file**.
4. Unzip **AK_Player_v0.2.1.zip**. Open the `ak_player` folder and drag **everything inside it**
   (`lib`, `tools`, `pubspec.yaml`, the `.md` files) into the GitHub page.
   Click **Commit changes**.
5. The `.github` folder is hidden, so it usually doesn't upload by drag. Add it by hand:
   - Click **Add file** → **Create new file**.
   - In the name box type exactly: `.github/workflows/build-apk.yml`
   - Open `ak_player\.github\workflows\build-apk.yml` from the zip in **Notepad**,
     copy all of it, paste it into GitHub. Click **Commit changes**.

## Part 2 — Let GitHub build it

1. Click the **Actions** tab. If asked, click the green button to enable workflows.
2. Click **Build AK Player APK** on the left → **Run workflow** → **Run workflow**.
3. Wait about 10–15 minutes. A green ✓ means the APK is ready.
   A red ✗ means it failed: click it, click the red step, and send a photo of the error to Claude.

Your APK's download link is now always:

```
https://github.com/YOUR-GITHUB-NAME/ak_player/releases/latest/download/AK-Player.apk
```

## Part 3 — Install it on the TV

### Fire Stick
1. Search for and install the app **Downloader** (orange icon, by AFTVnews).
2. **Settings → My Fire TV → Developer options → Install unknown apps → Downloader: ON.**
   (No Developer options? Settings → My Fire TV → About → click your device name 7 times.)
3. Open Downloader, type your APK link from Part 2 (replace YOUR-GITHUB-NAME), click **Go**.
4. When it finishes, click **Install**. Then open AK Player from your apps.

### Google TV
1. Install **Downloader** from the Google Play Store on the TV.
2. Turn on developer mode: **Settings → System → About → click "Android TV OS build" 7 times.**
3. **Settings → Apps → Security & restrictions → Unknown sources → Downloader: ON.**
4. Same as Fire Stick: open Downloader, enter the link, Go, Install.

## Updating later
When Claude gives you new code, upload the changed files to the same GitHub repository.
GitHub builds a new APK automatically. On the TV, use the same link in Downloader again.

## Notes
- First build is untested. If Part 2 shows a red ✗, send the error. It's usually a quick fix.
- The APK is big (around 100 MB) because it includes the video engine for every kind of TV chip.
