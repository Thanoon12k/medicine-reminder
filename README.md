> 🌐 **Portfolio:** [all my work](https://thanoon-pro.netlify.app/)

<div align="center">

<img src="docs/banner.png" alt="Dhakkirni" width="100%">

<h1>Dhakkirni · ذكرني</h1>

<p><b>An offline, Arabic-first daily reminder and task app for Android — big, clear and simple to use.</b></p>

<p>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?style=for-the-badge&logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.13-0175C2?style=for-the-badge&logo=dart&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?style=for-the-badge&logo=android&logoColor=white">
  <img alt="Offline" src="https://img.shields.io/badge/Network_calls-zero-12A150?style=for-the-badge">
  <img alt="License" src="https://img.shields.io/badge/License-MIT-8B5CF6?style=for-the-badge">
</p>

**English** · **[العربية](README.ar.md)**

</div>

---

## ✅ What it does

Dhakkirni reminds you of the things you do every day — calls, study, shopping, bills, chores,
watering the plants — at exactly the time you set, even with no internet. Every reminder you
complete drops as a coloured badge into a glass **achievement jar** that slowly fills up, and
reminders with a goal (e.g. *read 30 times*) show a progress strip that fills one slot at a time.

<img src="docs/concept.png" alt="The reminder rings → you tap Done → a badge lands in the jar" width="100%">

Nothing ever leaves the phone. There is **no account, no server, no analytics and no network
permission**.

---

## ✨ Features

| | Feature | What it means in practice |
|:--:|---|---|
| ⏰ | **Full-screen alarm** | Wakes the screen over the lock screen, loops the alarm sound, vibrates, and auto-stops after 2 minutes |
| 🔔 | **Quiet mode** | Per reminder, choose a normal heads-up notification instead |
| 👆 | **Act from the notification** | *Done* and *Snooze* buttons, no need to open the app |
| 🫙 | **Achievement jar** | Every completed reminder becomes a badge in a glass jar, with monthly filtering and a streak counter |
| 🎯 | **Goals** | Optional "how many times" goal with a progress strip and a one-tap *extend goal* |
| 🗂️ | **Lists** | Separate lists such as *Home*, *Work* or *Study*, each with its own reminders and history |
| 🎨 | **Code-drawn badges** | Ten reminder kinds (task, call, study, shopping, occasion, home, work, bill, plants, car) painted with `CustomPainter` |
| 🗣️ | **Spoken reminders** | Reads the reminder title aloud with the phone's own Arabic text-to-speech, offline |
| 🕌 | **Arabic first** | Full RTL UI and Levantine/Iraqi month names |
| 🔠 | **Easy to read** | Large type, big buttons, a time picker made of big **+** / **−** steppers, three font sizes |

<details>
<summary><b>📅 Scheduling options</b></summary>

<br>

- Any number of times per day (e.g. 08:00, 14:00, 22:00)
- Specific weekdays only, or every day
- A start date plus a fixed length (3 / 5 / 7 / 10 / 14 / 30 / 90 days) or *ongoing*
- Free-text note shown on the alarm screen
- Configurable snooze length: 5, 10, 15 or 30 minutes

</details>

---

## 🚀 Quick start

```bash
flutter pub get
flutter run
```

Build an APK with `flutter build apk --release`, or an app bundle for Google Play with
`flutter build appbundle --release`. Run the tests with `flutter test`.

Requirements: Flutter 3.50+, Dart 3.13, Android 7.0 (API 24) or newer, compileSdk 36, Java 17.

---

## 🔁 How a reminder fires

```mermaid
flowchart LR
    A["Scheduled reminder"] --> B{"Alarm style?"}
    B -- "Strong" --> C["Full-screen intent<br/>looping alarm sound"]
    B -- "Quiet" --> D["Heads-up notification"]
    C --> E{"What the user taps"}
    D --> E
    E -- "Done" --> F["Badge drops into the jar<br/>goal −1 · logged"]
    E -- "Snooze" --> G["Re-armed in N minutes"]
    E -- "Skip" --> H["Logged as skipped"]
    G --> C
```

- Reminders due at the same moment in the same list are grouped into **one** alarm.
- `AndroidScheduleMode.alarmClock` for strong alarms so Doze mode can't defer them; quiet
  reminders use `exactAllowWhileIdle`.
- Reboot-safe: alarms and snoozes are restored after the phone restarts.
- Time zones are resolved locally — no network needed.

---

## 📂 Project structure

```
lib/
├── main.dart                     entry point + notification routing
├── core/                         colours, Arabic formatting, theme
├── models/models.dart            ReminderCategory, Reminder, DoneLog, Snooze
├── data/                         sqflite schema + AppState (single source of truth)
├── services/                     notifications, alarm audio, text-to-speech
├── widgets/
│   ├── token_art.dart            reminder badges, drawn in code
│   ├── jar.dart                  the glass jar + drop animation
│   ├── progress_strip.dart       goal strip + pop animation
│   └── common.dart               cards, big buttons, stepper time picker
└── screens/                      home, lists, reminder form/detail, jar, alarm, settings
```

---

## 🩹 Troubleshooting alarms

If an alarm doesn't ring, open **Settings → Enable permissions** inside the app, then check on the phone:

| # | Setting | Where |
|---|---|---|
| 1 | Notifications allowed | App info → Notifications |
| 2 | **Alarms & reminders** allowed | App info → Alarms & reminders (Android 12+) |
| 3 | **Battery → Unrestricted** | App info → Battery |
| 4 | Full-screen notifications allowed | App info → Notifications (Android 14+) |
| 5 | Autostart enabled | Xiaomi / Oppo / Vivo / Huawei security app |

---

## 📄 License

[MIT](LICENSE) © Thanoon Younes

<div align="center">
<br>
<sub>Built with Flutter · No network permission · No account · No tracking</sub>
</div>
