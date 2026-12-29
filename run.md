Start the backend in D:\personal\schoolerpbackend with npm run dev.
In D:\personal\schoolerpapp, run flutter run -d chrome.
The default API address is http://localhost:5002/api/v1. The Android emulator uses http://10.0.2.2:5002/api/v1. For a real phone, use your PC's IP address:
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5002/api/v1

Release Android APKs use the production backend at
https://schoolerpbackend-production-639fee14.up.railway.app/api/v1 by default. To build one:
flutter build apk --release