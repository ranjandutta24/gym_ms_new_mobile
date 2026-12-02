# Gym Manager – Flutter app

This is the phone app for the Gym Management System. It talks to the same Node API as the web app (`../backend`). One app serves both roles: members see the member area, admins see the admin area.

## Run it

```bash
cd gym_ms_new_mobile
flutter pub get
flutter analyze          # should report no errors
flutter test
flutter run --dart-define=API_URL=http://192.168.1.20:4000
```

`API_URL` is the address of the PC running the backend (`npm run dev` in `backend`). Find the PC's IP with `ipconfig`.

- **Android emulator:** use `http://10.0.2.2:4000`. This is the default, so `flutter run` works without the `--dart-define`.
- **Real phone:** must be on the same Wi-Fi as the PC. Allow port 4000 in the Windows firewall.
- **Changing it later:** the server address can be changed on the login screen ("Server: …"). It is remembered.

Plain `http://` to the local server is allowed: Android has `usesCleartextTraffic`, and iOS has `NSAllowsArbitraryLoads`. Remove those once the API is served over https.

## What's in it

**Members**

- **Home:** the punch-in plate (the yellow ring shows how much of the plan is left), today's workout, this month's stats, payments due.
- **Check-in:** tap the plate. If the admin has set an entrance code, the camera opens to scan the QR at the door, and the code can also be typed.
- **Calendar:** each month shows visits, gym-closed days, events, bill due dates and routine days. Tap a day for its details.
- **Routine:** view the week, edit your own copy, or pick one of the gym's routines.
- **Bills:** to-pay / paid / all, bill details, and Download PDF, which opens the PDF.
- **More:**
  - Visits.
  - Notifications.
  - Profile: a member card QR that the front desk scans, contact and health details, signed-in devices, theme, sign out.
  - The public gym page.

**Admins**

- **Dashboard:** the "on the floor now" scoreboard, today's numbers, a check-ins chart, due soon, overdue, plans ending.
- **Front desk:** scan a member's card QR, or type their code. The first scan punches in, the next punches out. Today's list has a punch-out button.
- **Members:**
  - Search and filter.
  - Register a member, with plan, registration fee and payment.
  - Member detail:
    - edit details
    - activate / deactivate
    - assign, renew, freeze, unfreeze or cancel a plan
    - bills
    - workout routine (assign a template or edit it)
    - reset password, unlock, sign out devices
- **Bills:**
  - Filter and search.
  - Bill sheet: record a payment, cancel the bill, download the PDF.
  - Create monthly bills, and new manual bills.
- **More:**
  - Payments: date range and total; long-press a payment to reverse it.
  - Accounts: approve registrations, deactivate, suspend, unlock, add an admin.
  - Plans.
  - Routine templates, with assigning to many members.
  - Gym page:
    - details and photos (upload from the gallery)
    - events
    - weekly days off and holidays
    - **Entrance QR:** create the door code, show it to print, replace it or turn it off.
  - Notifications: message all members.
  - Settings: all rules, automatic tasks with "Run now", your password, devices, theme, sign out.

Both themes (light "chalk", dark "rubber floor") use the same plate colours as the web app. The theme follows the phone setting by default and can be switched on the login screen or in Profile / Settings.

## How sign-in works

- **Tokens:** the access token is kept in memory only. The refresh token is in secure storage (Android Keystore / iOS Keychain), so the app reopens signed in.
- **Expired tokens:** the app refreshes once and retries the request.
- **Ended sessions:** if the server ends the session (inactivity on the app, default 24 h; deactivated account; password reset), the app returns to sign-in and says why.

## Structure

```
lib/
  main.dart                 providers, themes, AuthGate (splash -> login -> member or admin area)
  core/                     api (http + refresh), auth, prefs (server, theme), theme tokens, formatting, PDF saving
  widgets/                  common UI kit, punch plate + bar chart, bill views + PDF button, routine view/editor, account bits
  screens/auth/             login (animated barbell), register, forgot / reset password
  screens/public/           public gym page
  screens/member/           shell + home, calendar, routine, bills, visits, profile
  screens/admin/            shell + dashboard, front desk, members, bills/payments, accounts, plans, routines, gym page, settings
  screens/scan_screen.dart  QR scanner with type-the-code fallback
```

## Not included yet

- **Push notifications:** notifications are shown in the app only.
- **Web build:** `flutter run -d chrome` works for testing, but add the web origin to `CORS_ORIGINS` in `backend/.env`.
