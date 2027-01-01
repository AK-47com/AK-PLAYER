# AK Player

A video player for Fire TV and Google TV. You log in with your own Xtream Codes
account and it shows that account's channels, movies and series.

**AK Player has no channels, movies or accounts in it, and doesn't sell or give out any.**
Use it only with a service you have the right to use.

## Install on a TV

1. Install the app **Downloader** (by AFTVnews) and allow it to install unknown apps.
2. In Downloader, open:
   `https://github.com/AK-47com/AK-PLAYER/releases/latest/download/AK-Player.apk`
3. Press **Install**.

Only install AK Player from this page. It doesn't work on Samsung, LG, Roku or
Apple TVs, or on Fire TV sticks that run Vega OS.

## Your login and privacy

- Your login is saved encrypted on your own device (Android Keystore) and is sent
  only to the server address you typed. AK Player has no server of its own, no ads
  and no tracking.
- Favorites, progress and Home rows stay on the device, separate for each account.
  **Log out and erase** deletes them.
- If your server address starts with `http://`, the connection is not protected and
  your password can be read on the way. This depends on your provider. Use
  `https://` if they have it, and a password you use nowhere else.
  AK PLAYER > Server connection shows which one you have.

## For the developer

- Every change to `main` builds a new APK (see `.github/workflows/build-apk.yml`).
- Releases are signed with a private key kept in the repository secret
  `AK_SIGNING_KEY`. Never put the key in the code. Without it, updates can't be
  installed over the old app, so keep a copy somewhere safe.
