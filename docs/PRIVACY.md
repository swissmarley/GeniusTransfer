# GeniusTransfer privacy policy

Last updated: 8 December 2026

GeniusTransfer moves files between devices on the same local network. This
page explains what the app does with your data. The short version: **the app
does not collect, store on a server, or share any personal data.** There is
no developer-run server in the path of a transfer.

## What the app does with your files

- **Sending.** You choose photos, videos or files. The app serves them from
  your device, on your local network only. The other device opens the address
  or QR code in its web browser and downloads them straight from your device.
- **Receiving.** The other device sends files to your device through the
  same kind of page. The app shows you who wants to send what, and nothing
  is saved until you tap Accept. Declined files are deleted.

Your files, their names and their contents are never sent to the developer or
to any third party. They go only to the device you let connect.

## What the app keeps on your device

- Your settings: the folder for received files, and whether the PIN and HTTPS
  options are on. They stay in the app's private storage.
- The files you accept, in the folder you chose (by default Pictures,
  Movies or Download › GeniusTransfer on Android).
- Temporary copies needed during a transfer. They are deleted when the
  session ends.

## The local network

While a session is open, the app runs a small web server that accepts
connections from local network addresses only (private, link-local and
similar ranges). Each session uses a new random address that contains a
128-bit secret; a request without it is refused. You can also ask for a
4-digit PIN. A session stops when you stop it, or after 30 minutes without
activity.

By default the page and the files travel over plain HTTP, like most local
network tools, so someone who is on the same Wi-Fi and can watch its traffic
could read them. Turn on **Settings › Privacy › Encrypt transfers (HTTPS)**
to encrypt the traffic. The page does not load anything from the internet.

## Permissions (Android)

| Permission | Why |
|---|---|
| Internet / network access | To run the local server that the other device connects to. No internet connection is needed or used for transfers. |
| Foreground service (connected device), Wake lock | To keep a transfer running while you switch apps or the screen is on. |
| Notifications | To show a notification with a Stop button while a session is open. |
| Change Wi-Fi state, Nearby Wi-Fi devices (Android 13 and later), Location (Android 8 to 12) | Only to create a temporary local hotspot when there is no shared Wi-Fi. The app does not read or store your location. |
| Storage (Android 9 and earlier) | Only to save received files in Pictures, Movies or Download. |

The app does not use the camera: the other device scans the QR code.

## Third parties

GeniusTransfer has no advertising, analytics, crash reporting or account
system, and it includes no third-party SDK that collects data. If you
installed it from Google Play, Google may show the developer anonymous
statistics (such as crash rates) under its own policies if you have chosen to
share usage and diagnostic data with Google. That is separate from the app.

## Children

The app is a general utility and is not directed at children. It does not
ask for or collect personal information from anyone.

## Changes

If this policy changes, the new version will be published here with a new
date.

## Contact

Questions about privacy: open an issue at
<https://github.com/swissmarley/GeniusTransfer/issues>.
