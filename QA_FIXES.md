# QA report fixes (Rank Rise 1.0.6)

Each line: report ID – what changed. Files are listed so you can review them.

## After pulling these changes – do these once

1. `flutter pub get` then `flutter analyze` and run the app.
2. Deploy the Cloud Functions: `cd functions && npm install && cd .. && firebase deploy --only functions`
3. Set the AI key on the server (H3): `firebase functions:secrets:set GEMINI_API_KEY` and deploy again.
4. Check the Firestore rules (H13) in the Rules Playground, then `firebase deploy --only firestore:rules`.
5. If exams still fail after deploy, open Google Cloud Console → Cloud Run → `submitexam` → Logs to see the real error (C1).

## Critical

- **C1** `functions/src/index.ts` – `googleapis` was imported at the top, so every function (even `ping`) loaded this huge library on cold start. It is now loaded only inside the subscription functions; memory raised to 512 MiB. The app now shows a friendly message and a "Save & Exit" option when submit fails. *Needs a deploy; confirm with the logs.*
- **C2** `exam_page.dart` – Close (X) button and Android Back now ask "Save & Exit"; answers are kept.
- **C3** `auth_bloc.dart`, `auth_session.dart`, `dashboard_page.dart` – login no longer emits a second state that hid the user; role/premium are kept in `AuthSession`.
- **C4** `app_router.dart` – the router listens to the session; logout from anywhere goes to Login and clears the stack (with a confirm dialog).
- **C5** `auth_remote_datasource.dart` – `user.reload()` before reading `emailVerified`.
- **C6** `auth_bloc.dart`, `auth_state.dart`, auth pages – password reset has its own state (`AuthPasswordResetSent`); "Back to Login" signs out and shows Login.

## High

- **H1** `core/error/error_messages.dart` – one helper turns any error into a short message; used across the app.
- **H2** `subscription_page.dart`, `subscription_bloc.dart` – scrollable page, error shown as a small banner with Retry.
- **H3** `chat_page.dart`, `functions/src/index.ts` (`askAI`) – AI goes through a Cloud Function; the key is no longer in the app.
- **H4** `exam_page.dart` – Previous saves the current answer.
- **H5** `exam_page.dart` – countdown in the app bar, warnings at 5 and 1 min, auto-submit at 0.
- **H6** `exam_paper_model.dart`, `exam_categories.dart`, dashboard, papers list, upload form – papers have a category and a premium flag; Practice Tests / Mock Exams and premium papers are locked for free users; category tiles open filtered lists.
- **H7** `order_remote_datasource.dart` – orders are created in a Firestore transaction: stock checked and reduced, prices read from the book documents. Cancelling puts stock back.
- **H8** `book_details_page.dart`, `checkout_page.dart` – Buy Now opens checkout with just that book.
- **H9** `checkout_page.dart`, `order_model.dart` – payment method (Cash on Delivery / Bank Transfer) is chosen and saved. COD becomes "paid" when delivered.
- **H10** `admin_books_page.dart` – Edit item added to the menu.
- **H11** `admin_manage_plans_page.dart` – empty "Add Plan" removed; admins get a Manage Plans page (plan info + grant/remove premium).
- **H12** `exam_csv_datasource.dart`, upload page – correct format hint, `question_no` optional, BOM handled, clear error per column.
- **H13** `firestore.rules` (new), `firebase.json`, router guard – users cannot make themselves admin/premium; admin routes need an admin profile.

## Medium

- **M1** Recent Papers rows open that paper.
- **M2** New Notifications and Profile pages (bell + avatar).
- **M3** `book_subjects.dart` – admin picks the subject from the same list as the shop filter. *Old books with free-text subjects (e.g. "matgs") must be edited once.*
- **M4** `admin_manage_papers_page.dart` – edit, publish/unpublish, delete papers (with questions).
- **M5** Admin order card lists the books and payment; status changes need confirmation and only allowed steps.
- **M6** Avg Score is the real average from `exam_results`.
- **M7** Upload form re-validates while typing.
- **M8** Register is opened with `push`, so Back returns to Login.
- **M9** Confirm-password field; at least 8 characters with letters and numbers.
- **M10** Resend button has a 60 s countdown.
- **M11** Verify Email shows the address; timers check `mounted`.
- **M12** Exam History shows in-progress exams with Continue.
- **M13** Plans list is cached in the bloc (it was being lost); the reason is shown when Play returns none; Restore gives feedback.
- **M14** Answers loaded once; Next/Previous move instantly and save in parallel; splash waits 0.7 s instead of a fixed 2 s.
- **M15** Settings page added; Bookmarks hidden until it is built.

## Low

- **L1** Stats cards fit the width; quick-action labels on one line.
- **L2** Name/email in the drawer and banner; version from `AppInfo`.
- **L3** Drawer closes before navigating.
- **L4** Cover placeholder, no lone star, "Rs." everywhere.
- **L5** Add to Cart / Buy Now in a fixed bottom bar.
- **L6** Friendly order number (RR-YYMMDD-XXXX), "View My Orders" after ordering, checkout pre-filled from profile, correct plurals, "Manage Orders" label.
- **L7** Chat: welcome text with suggestions, Enter sends on keyboards.
- **L8** Grey search hint.
- **L9** Duplicate `case` removed, unnecessary `?.` removed, `withOpacity` → `withValues`, launcher icon path fixed.
