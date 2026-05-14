# Salary Slip App

Flutter app with a Node/Express backend for generating and storing salary slips.

## Backend

```powershell
cd backend
npm install
npm start
```

The backend runs on port `3000`. When it starts, it prints:

```text
Salary slip API running on http://127.0.0.1:3000
Mobile/LAN API URL: http://YOUR_PC_IP:3000
```

Keep the backend running while using the mobile app.

## Android Emulator

For Android emulator, no extra API host is required because the app uses `10.0.2.2`.

```powershell
flutter run -d android
```

Build APK:

```powershell
flutter build apk
```

## Real Android Phone

Connect the phone and PC to the same Wi-Fi. Use the `Mobile/LAN API URL` printed by the backend.

Example for this PC:

```powershell
flutter run -d android --dart-define=API_HOST=192.168.1.10
```

Build APK for phone installation:

```powershell
flutter build apk --dart-define=API_HOST=192.168.1.10
```

Install the generated APK from:

```text
build\app\outputs\flutter-apk\app-release.apk
```

If the phone cannot connect, allow Node.js/backend through Windows Firewall for private networks.
