# Tourist Safety & Tracking System (IoT + Flutter)

An intelligent, end-to-end **IoT-enabled Smart Tourist Safety & Group Tracking System** designed to ensure the safety and seamless coordination of tourists and tour guides in real-time. The system integrates wearable IoT hardware devices with a cross-platform Flutter mobile application backed by Firebase.

---

## Key Features

### For Tour Guides
- **Live Group Monitoring:** View all tour group members on an interactive Google Map with real-time location pins.
- **Group Management:** Create custom tour groups with unique shareable Group IDs.
- **Instant Separation Alerts:** Receive automatic proximity/separation warnings when a member strays away from the guide.
- **SOS Emergency Dashboard:** Immediate visual, audio, and haptic alerts when a tourist triggers an SOS with live coordinates.
- **Broadcast Messaging:** Send announcements and broadcast alerts to all tourists in the group.

### For Tourists
- **Quick Join:** Join an active tour group seamlessly using a simple Group ID.
- **One-Touch Emergency SOS:** Instant SOS button with haptic feedback that sends real-time GPS coordinates directly to the guide and emergency services.
- **Find My Guide / Group:** Real-time route polylines and navigation towards the tour guide and group members.
- **Group Chat:** Real-time in-app communication with group members and the tour guide.
- **Device & Battery Status:** Live monitoring of tourist device battery percentage and connectivity.

---

## 🔌 Hardware & IoT Integration

The IoT wearable unit is designed to be carried or worn by tourists during excursions.

### Components Used
- **Microcontroller:** ESP32 / Arduino (with Wi-Fi / GSM capability)
- **GPS Module:** u-blox NEO-6M for real-time latitude & longitude telemetry
- **Health / Vital Monitoring:** Pulse Oximeter / Heart Rate Sensor (e.g., MAX30100 / MAX30102)
- **Emergency Hardware Button:** Tactile Push Button for manual physical SOS trigger
- **Indicators:** Active Piezo Buzzer & NeoPixel / Status LEDs for alert confirmation
- **Display (Optional):** 0.96" I2C OLED Display (SSD1306)
- **Power Supply:** 3.7V Li-ion Battery with TP4056 charging module

### Data Telemetry to Firebase
1. The hardware collects GPS coordinates and vital sensor data periodically.
2. If the physical SOS button is pressed or an abnormal health metric is detected, the device transmits an urgent payload to Firebase Realtime Database.
3. The Flutter application immediately receives the stream updates via Firebase listeners and notifies the tour guide.

---

## Tech Stack

| Layer | Technology |
|---|---|
| **Mobile Frontend** | Flutter (Dart SDK ^3.12.0) |
| **State Management & UI** | Flutter Material / Cupertino, Google Fonts |
| **Maps & Navigation** | `google_maps_flutter`, `geolocator`, `flutter_polyline_points` |
| **Backend & Cloud** | Firebase Realtime Database, Cloud Firestore, Firebase Auth |
| **Hardware / Firmware** | C++ / Arduino IDE, ESP32 Board Core, TinyGPS++ |
| **Utilities** | `shared_preferences`, `vibration`, `url_launcher`, `uuid`, `intl` |

---

## Future Enhancements

- [ ] Offline Mesh Networking (LoRa / ESP-NOW) for zero-cellular deep wilderness tracking.
- [ ] AI-based anomalous movement & fall detection.
- [ ] Multi-language translation support for international tourists.
- [ ] Automated drone dispatch coordination for remote SOS locations.

---

## 📄 License

This project is developed for educational and academic IoT coursework. Licensed under the [MIT License](LICENSE).
