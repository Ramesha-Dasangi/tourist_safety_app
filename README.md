# 🛡️ Tourist Safety & Tracking System (IoT + Flutter)

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev/)
[![Firebase](https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)](https://firebase.google.com/)
[![Arduino / ESP32](https://img.shields.io/badge/Arduino_ESP32-00979D?style=for-the-badge&logo=arduino&logoColor=white)](https://www.arduino.cc/)
[![Google Maps](https://img.shields.io/badge/Google_Maps-4285F4?style=for-the-badge&logo=googlemaps&logoColor=white)](https://developers.google.com/maps)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=for-the-badge)](LICENSE)

An intelligent, end-to-end **IoT-enabled Smart Tourist Safety & Group Tracking System** designed to ensure the safety and seamless coordination of tourists and tour guides in real-time. The system integrates wearable IoT hardware devices with a cross-platform Flutter mobile application backed by Firebase.

---

## 📌 Table of Contents

- [Key Features](#-key-features)
- [System Architecture](#-system-architecture)
- [Hardware & IoT Integration](#-hardware--iot-integration)
- [Tech Stack](#-tech-stack)
- [Project Directory Structure](#-project-directory-structure)
- [Getting Started](#-getting-started)
  - [Prerequisites](#prerequisites)
  - [Mobile App Setup (Flutter)](#mobile-app-setup-flutter)
  - [Hardware / Arduino Setup](#hardware--arduino-setup)
- [Screenshots & UI](#-screenshots--ui)
- [Future Enhancements](#-future-enhancements)
- [License](#-license)

---

## 🌟 Key Features

### 👨‍💼 For Tour Guides
- **Live Group Monitoring:** View all tour group members on an interactive Google Map with real-time location pins.
- **Group Management:** Create custom tour groups with unique shareable Group IDs.
- **Instant Separation Alerts:** Receive automatic proximity/separation warnings when a member strays away from the guide.
- **SOS Emergency Dashboard:** Immediate visual, audio, and haptic alerts when a tourist triggers an SOS with live coordinates.
- **Broadcast Messaging:** Send announcements and broadcast alerts to all tourists in the group.

### 🎒 For Tourists
- **Quick Join:** Join an active tour group seamlessly using a simple Group ID.
- **One-Touch Emergency SOS:** Instant SOS button with haptic feedback that sends real-time GPS coordinates directly to the guide and emergency services.
- **Find My Guide / Group:** Real-time route polylines and navigation towards the tour guide and group members.
- **Group Chat:** Real-time in-app communication with group members and the tour guide.
- **Device & Battery Status:** Live monitoring of tourist device battery percentage and connectivity.

---

## 🏗️ System Architecture

```mermaid
graph TD
    subgraph IoT Wearable Device
        A[ESP32 / Arduino] --> B[GPS Module Neo-6M]
        A --> C[Pulse / Heart Rate Sensor]
        A --> D[Hardware SOS Button]
        A --> E[Buzzer / OLED Display]
    end

    subgraph Cloud Infrastructure
        F[(Firebase Realtime Database)]
        G[(Cloud Firestore)]
        H[Firebase Authentication]
    end

    subgraph Mobile Application
        I[Tourist Flutter App]
        J[Guide Flutter App]
    end

    A -- "WiFi / Cellular (MQTT / HTTP / REST)" --> F
    I <--> F
    J <--> F
    I <--> G
    J <--> G
    I <--> H
    J <--> H
```

---

## 🔌 Hardware & IoT Integration

The IoT wearable unit is designed to be carried or worn by tourists during excursions.

### 🛠️ Components Used
- **Microcontroller:** ESP32 / Arduino (with Wi-Fi / GSM capability)
- **GPS Module:** u-blox NEO-6M for real-time latitude & longitude telemetry
- **Health / Vital Monitoring:** Pulse Oximeter / Heart Rate Sensor (e.g., MAX30100 / MAX30102)
- **Emergency Hardware Button:** Tactile Push Button for manual physical SOS trigger
- **Indicators:** Active Piezo Buzzer & NeoPixel / Status LEDs for alert confirmation
- **Display (Optional):** 0.96" I2C OLED Display (SSD1306)
- **Power Supply:** 3.7V Li-ion Battery with TP4056 charging module

### 📡 Data Telemetry to Firebase
1. The hardware collects GPS coordinates and vital sensor data periodically.
2. If the physical SOS button is pressed or an abnormal health metric is detected, the device transmits an urgent payload to Firebase Realtime Database.
3. The Flutter application immediately receives the stream updates via Firebase listeners and notifies the tour guide.

---

## 💻 Tech Stack

| Layer | Technology |
|---|---|
| **Mobile Frontend** | Flutter (Dart SDK ^3.12.0) |
| **State Management & UI** | Flutter Material / Cupertino, Google Fonts |
| **Maps & Navigation** | `google_maps_flutter`, `geolocator`, `flutter_polyline_points` |
| **Backend & Cloud** | Firebase Realtime Database, Cloud Firestore, Firebase Auth |
| **Hardware / Firmware** | C++ / Arduino IDE, ESP32 Board Core, TinyGPS++ |
| **Utilities** | `shared_preferences`, `vibration`, `url_launcher`, `uuid`, `intl` |

---

## 📂 Project Directory Structure

```text
tourist_safety_app/
├── android/                   # Android native configuration
├── ios/                       # iOS native configuration
├── arduino/                   # Arduino / ESP32 Firmware sketches
│   └── tourist_tracker_node/
│       └── tourist_tracker_node.ino
├── lib/
│   ├── main.dart              # Application entry point
│   ├── firebase_options.dart  # Firebase initialization configuration
│   ├── models/                # Data models (User, Location, Alert, Group, Chat)
│   │   └── models.dart
│   ├── screens/
│   │   ├── splash_screen.dart # Splash & role selection
│   │   ├── tourist/           # Tourist UI screens
│   │   │   ├── tourist_join_screen.dart
│   │   │   ├── tourist_main_screen.dart
│   │   │   ├── tourist_map_screen.dart
│   │   │   └── tourist_sos_screen.dart
│   │   └── guide/             # Tour Guide UI screens
│   │       ├── guide_create_group_screen.dart
│   │       ├── guide_main_screen.dart
│   │       ├── guide_map_screen.dart
│   │       ├── guide_alerts_screen.dart
│   │       └── guide_members_screen.dart
│   ├── services/              # Firebase, Location & Auth services
│   │   ├── auth_service.dart
│   │   ├── firebase_service.dart
│   │   ├── location_service.dart
│   │   └── session_service.dart
│   └── widgets/               # Reusable custom UI components
├── pubspec.yaml               # Flutter dependencies & assets
└── README.md                  # Project documentation
```

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.12.0`)
- [Android Studio](https://developer.android.com/studio) or [VS Code](https://code.visualstudio.com/)
- [Arduino IDE](https://www.arduino.cc/en/software) (for IoT hardware flashing)
- [Firebase Account](https://firebase.google.com/)

---

### Mobile App Setup (Flutter)

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Ramesha-Dasangi/tourist_safety_app.git
   cd tourist_safety_app
   ```

2. **Install Flutter dependencies:**
   ```bash
   flutter pub get
   ```

3. **Configure Google Maps & Firebase:**
   - Add your `google-services.json` into `android/app/`.
   - Add your `GoogleService-Info.plist` into `ios/Runner/`.
   - Add your Google Maps API Key in `android/app/src/main/AndroidManifest.xml`:
     ```xml
     <meta-data
         android:name="com.google.android.geo.API_KEY"
         android:value="YOUR_GOOGLE_MAPS_API_KEY"/>
     ```

4. **Run the application:**
   ```bash
   flutter run
   ```

---

### Hardware / Arduino Setup

1. Open `arduino/tourist_tracker_node/tourist_tracker_node.ino` in **Arduino IDE**.
2. Install required Arduino libraries via Library Manager:
   - `TinyGPSPlus`
   - `FirebaseESP32` or `FirebaseClient`
   - `ArduinoJson`
3. Update your WiFi and Firebase credentials:
   ```cpp
   #define WIFI_SSID "YOUR_WIFI_SSID"
   #define WIFI_PASSWORD "YOUR_WIFI_PASSWORD"
   #define FIREBASE_HOST "YOUR_PROJECT_ID.firebaseio.com"
   #define FIREBASE_AUTH "YOUR_FIREBASE_DATABASE_SECRET"
   ```
4. Select your board (e.g., **DOIT ESP32 DEVKIT V1**) and correct COM port, then click **Upload**.

---

## 📱 Screenshots & UI

| Role Selection | Live Map Tracking | SOS Alert Screen | Guide Dashboard |
| :---: | :---: | :---: | :---: |
| *(Add Image)* | *(Add Image)* | *(Add Image)* | *(Add Image)* |

---

## 🔮 Future Enhancements

- [ ] Offline Mesh Networking (LoRa / ESP-NOW) for zero-cellular deep wilderness tracking.
- [ ] AI-based anomalous movement & fall detection.
- [ ] Multi-language translation support for international tourists.
- [ ] Automated drone dispatch coordination for remote SOS locations.

---

## 📄 License

This project is developed for educational and academic IoT coursework. Licensed under the [MIT License](LICENSE).
