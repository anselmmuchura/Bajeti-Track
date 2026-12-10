# Money Manager (Flutter + Firebase)

Expense tracker and budget planner with **couples sync**: one person signs up,
invites their spouse by email, and both phones share the same account
(maximum **2 people** per account).

## What works so far

**Step 1 - accounts and sharing**
- Sign up / sign in with email and password, email verification required
- Create the shared account, invite a spouse by email, spouse accepts
- Two-member limit enforced on the server by `firestore.rules`

**Step 2 - wallets, categories, transactions**
- Wallets (cash, bank, card, e-wallet, other) with live balances and a total
  balance; archive instead of delete
- Categories and one level of subcategories, separate for expense and income;
  starter set created automatically
- Add / edit / delete expenses, income and transfers between wallets, with
  date, note and "added by" shown when your partner made the entry
- Entries made on one phone appear on the other in real time, also after being
  recorded offline
- One currency per account, chosen when the account is created

**Step 3 - viewing and finding things**
- View by **day, week (Mon-Sun), month, year or a custom range**, with
  previous / next arrows and tap-the-label to jump to any date
- Income, expense and net for the visible period (transfers between your own
  wallets are not counted as income or expense)
- **Search** (magnifier on the Transactions tab) by keyword (note, category,
  wallet, who added it, month name), by amount (type `12.50`), or by date
  (type `2026-12-08`), plus filters for type, wallet and a date range
- The chosen period stays selected when you switch tabs

**Step 4 - planning** (More tab)
- **Budgets**: a monthly limit for a category (subcategories count towards
  it) or for all spending, with a warning level you choose (50-100%). Progress
  bars per month; when you save an expense that crosses the warning level or
  the limit you get a message right away.
- **Savings goals**: a target amount and optional date. Add money or take it
  out, see progress, the history of who added what, and (with a date) roughly
  how much to save per month.
- **Debts**: money you owe and money owed to you, with a due date and a
  repayment history. Overdue debts and debts due within 3 days show up
  as reminders.
- A **Needs attention** card on the Transactions tab lists budgets at their
  warning level or over the limit this month, and debts that are overdue or
  due soon. It appears on both phones.

**Step 5 - security and export** (More tab)
- **Security → Passcode lock**: a 4-digit passcode asked for when the app is
  opened and after you leave it for the time you choose (immediately, 1, 5 or
  15 minutes). Optional fingerprint / face unlock. The screen is also covered
  when the app goes to the background, so the phone's app switcher should not
  show your balances (reliable on iPhone; not guaranteed on every Android
  phone). The passcode lives **only on this phone** (each
  spouse sets their own); only a salted hash is stored, in the Android
  Keystore / iOS Keychain. After 5 wrong attempts the app makes you wait
  (30 s, doubling with each further mistake, up to an hour).
  "Forgot passcode?" on the lock screen signs you out, which also removes the
  passcode; your data stays in your account.
- **Export data**: choose this month, last month, this year, all time or a
  custom range, then CSV or Excel. Excel has a Transactions sheet and a
  Wallets sheet (current balances). The file goes to the phone's share sheet
  (Files, Drive, email, ...). CSV is UTF-8 with a byte-order mark so Excel
  shows accents correctly.

**Next ideas**: separate books inside one account (personal / work /
family), phone notifications for due debts, restoring from an export.

## Stack

- Flutter, Riverpod (state), plain `Navigator`
- Firebase Authentication + Cloud Firestore (offline cache and sync built in)
- No Cloud Functions, so the free Spark plan is enough

## Setup

1. **Generate the platform folders** (android/ios/...). From this folder run:
   `flutter create --project-name money_manager --org com.yourname .`
   It adds the missing platform files. If it replaces anything in `lib/` or
   `pubspec.yaml`, copy those back from the zip.
2. **Create a Firebase project** at https://console.firebase.google.com
   - Authentication → Sign-in method → enable **Email/Password**
   - Firestore Database → Create database (production mode)
3. **Connect the app to Firebase** (generates `lib/firebase_options.dart`):
   ```
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
4. **Deploy the security rules** (re-run this whenever `firestore.rules`
   changes; steps 2 and 4 changed it - without the step 4 rules, budgets,
   goals and debts are refused with "permission denied"):
   ```
   npm i -g firebase-tools
   firebase login
   firebase use --add        # pick your project
   firebase deploy --only firestore:rules
   ```
5. **Native setup for step 5** (the passcode and export packages need it):
   - **Android**, `android/app/build.gradle(.kts)`: set `minSdk` to **23** or
     higher (Firebase and secure storage need it).
   - **Android, fingerprint / face unlock (optional)**: in
     `android/app/src/main/AndroidManifest.xml` add
     `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`, and
     make `MainActivity` extend `FlutterFragmentActivity` instead of
     `FlutterActivity` (`import io.flutter.embedding.android.FlutterFragmentActivity`).
     See the `local_auth` package page if your Android version asks for more.
   - **iOS, fingerprint / face unlock (optional)**: in `ios/Runner/Info.plist`
     add `NSFaceIDUsageDescription` with a sentence such as "Unlock Money
     Manager with Face ID".
   - Without the optional steps the passcode still works; the fingerprint /
     face switch simply does not appear, or falls back to the passcode.
6. **Run it**:
   ```
   flutter pub get
   flutter run
   ```

`flutter create` may add a sample `test/widget_test.dart` that refers to a
`MyApp` class this project does not have. Delete that file, then run the real
tests with `flutter test` (they cover money maths, periods, budgets, debts and
the CSV export).

## Try it

1. Phone A: sign up as the husband, verify the email, choose a currency and
   create the account. A Cash wallet and starter categories appear.
2. Phone A: add a few transactions. The wallet balance and total update.
3. Phone A: More → **Invite your spouse**. Phone B: sign up with that exact
   email, verify, tap **Accept**.
4. On the Transactions tab switch between Day / Week / Month / Year and use the
   arrows; try Custom for a date range. Try the search with a word from a note,
   an amount like `12.50`, and a date like `2026-12-08`.
5. Add a transaction on B: it shows up on A within a second or two, marked
   "by <name>". Turn on airplane mode on one phone, add an entry, turn it off
   again: both phones end up with the same balance.
6. More → **Budgets**: set a small budget for one category (say 50% warning),
   then add expenses in that category and watch for the message when you
   cross the warning level and the limit.
7. More → **Savings goals**: create a goal, add money from phone A, take some
   out from phone B, and check the history on both.
8. More → **Debts**: add a debt due tomorrow. It appears under *Needs
   attention* on the Transactions tab. Record a payment and mark it repaid.
9. More → **Security**: turn on the passcode, set "Lock when I leave the app"
   to *Immediately*, switch to another app and back, and enter the passcode.
   Make 5 wrong attempts to see the lockout. Check the app switcher: the
   screen should show a lock icon instead of your balances.
10. More → **Export data**: export *All time* as Excel, save it from the share
    sheet and open it. Do it again as CSV and open that in a spreadsheet.

## How money is stored

- Amounts are **integers in the smallest unit** (cents), never doubles.
- Each wallet document has a `balance`. Every transaction write changes the
  wallet balance in the same batch with `FieldValue.increment`, so two phones
  writing at once (even offline) never overwrite each other. Editing or
  deleting a transaction reverses its old effect.
- A goal's `saved` and a debt's `paid` work the same way: every deposit or
  repayment is written together with an atomic increment, and the rules
  refuse a saved amount below zero or a repaid amount above the debt.
- Collections under `households/{id}/`: `wallets`, `categories`,
  `transactions`, `budgets` (document id = category id, or `overall`),
  `goals` (+ `contributions`) and `debts` (+ `payments`). Each has its own
  validation in `firestore.rules`.

## Known limitations

- Search loads your 5,000 most recent transactions once when the screen opens
  and filters them on the phone (Firestore cannot search text). That costs one
  read per transaction each time the screen is opened, which is fine for normal
  use but worth knowing on the free plan's daily read limit.
- A year view with very many entries reads all of them; paging can be added
  later if that becomes slow.
- Budgets are monthly only, and a budget alert appears on the phone that
  saves the expense (the Needs attention card shows the same state on both
  phones). There are no push notifications yet: a reminder is only visible
  when the app is open.
- Goals and debts are tracked separately from wallets: adding money to a goal
  or recording a debt payment does not change any wallet balance. Add a normal
  expense / income transaction as well if the money moved through a wallet.
- The passcode is a convenience lock on this phone. It protects the app if
  someone borrows your unlocked phone; it is not a replacement for the phone's
  own screen lock. A 4-digit code has only 10,000 combinations, which is why
  repeated wrong attempts are slowed down. If Android restores an app backup
  onto a new phone, the stored passcode cannot be decrypted and the app turns
  the lock off instead of locking you out.
- Changing the phone's clock can shorten a lockout wait.
- The lock only applies while someone is signed in; signing out removes it.
- Exports read each transaction once (counted against the Firebase free-plan
  daily read limit). Excel and CSV are one-way: there is no import yet.
- In CSV files a note that starts with `=`, `+`, `-` or `@` gets a leading
  apostrophe, so a spreadsheet can never run it as a formula.
- The Excel file is built by the `excel` package inside
  `lib/services/xlsx_builder.dart`; if a newer version of that package changes
  its API, that is the one file to adjust. The step 5 packages are pinned to
  the versions the code was written for.
- Currency cannot be changed after the account is created.
- Wallets cannot be deleted, only archived (keeps history correct).
- Leaving an account / removing a partner is not built yet.
- A user could in theory create a household while also holding an invite; the
  app prevents the normal paths and this will be tightened later.
- Wallet balances are maintained by the app. A modified client could write a
  wrong balance; a later step can add a "recalculate balances" check.
- The rules have not been run against the Firebase emulator yet, and this code
  has not been compiled. Please test the flow above on two devices.
