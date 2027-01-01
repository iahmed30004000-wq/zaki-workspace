# State of the build — what waits for Ahmad

> Written by the build sessions. A phase that needs a new server route or a migration does not stop the build: the part that needs it is written here, the rest is built.
> (AGENTS.md: «a phase that needs a new server route or a migration stops for the owner's word».)

## تسليم (18/12، أمر أحمد 13:50): الجلسة الجاية بحساب عبدالله، نفس المستودع — اقرا `docs/HANDOVER.md` أول شي

**المهمة الأساسية:** تطبيق «ذكي تيم» (Flutter، `flutter_app/`) = جوال الموقع، وبرنامج ويندوز = نسخة طبق الأصل عن تيليجرام ديسكتوب من نفس الكود.

**تعريف الإنجاز (أحمد):** كل شاشة وحالة بالتطبيق مثل الموقع على الجوال **بالشكل والحركة** (الانتقال، التموّج، الضغطة الطويلة، السحب)، شاشة شاشة مش زر زر؛ كل طلب لحاله من `main` ومعه صورة الموقع جنب التطبيق؛ الترتيب: المحادثات ← المكالمات ← مهامي ← المكتبة؛ وبعدها ويندوز (المراحل 6–12). التطبيق بيفحص التحديث لحاله.

**الخطوة الحالية (تحديث 1/1/2027، أمر أحمد):** قائمة الرسالة (#576) اندمجت. **الجاري: الأصوات والرنين مثل الموقع** — (1) نغمات الرسائل ✅ (طلب `claude/phone-sounds`، بانتظار الفحص والدمج)، (2) رنّة المكالمة واختيارها ✅ (طلب `claude/phone-ring-tone`)، (3) اهتزاز خفيف + السحب للرد ✅ (طلب `claude/phone-haptics`)، (4) مكتبة الأصوات. **بعدها:** باقي بنود قائمة الرسالة (اعمل مهمة/تذكرة، مشكلة/اسألي مشرفتك، الرد بمحادثة أخرى/حوّل للمحفوظة/مين شاف) ← «مهمة فورية» بقائمة «جديد» ← الصاعقة والنجمة ← الحركة والانتقالات ← شكل المحادثات ← المكالمات ← مهامي ← المكتبة ← ويندوز 6–12. الخريطة: `docs/parity/PHONE-TODO.md` و`docs/HANDOVER.md`. ملاحظة: نغمات الرسائل **ست** مو خمس (الموقع بيذكر خمس بتعليق وبيعرض ست).

**القرارات (مو للنقاش):** الفحص `check` بيعتمد صور Postgres/Node من `public.ecr.aws` (#572) · الجوال والويندوز كل واحد طلب لحاله من `main` والمنسّق بيدمج · صف الكتابة بالتطبيق من اليسار لليمين مثل الموقع (#573) · «اقرأ النص»/«حوّل الصوت لنص»/«ترجم» ما بتنبني قبل كلمة أحمد (بيانات لنموذج) · مرجع تيليجرام الخاص (PDF) ما بينحط بالمستودع.

**بيستنى مين:** أحمد (شهادة توقيع ويندوز، مفتاح Firebase، فحص على جوال حقيقي، تثبيت يدوي مرة وحدة، اسم مجلد Drive، معنى «المفتاح» بالتحديث، `workMyTasks`، صور موقعه الحقيقي على الجوال) · المنسّق (دمج #570/#571/#564/#574 وتنزيل إصدار الجوال).

### التفاصيل (وقفة 17/12 عند 75% استهلاك)

**آخر نقطة:** الشغل كله مدفوع على GitHub، ما في شي ضايع بالجلسة. الخريطة الكاملة لكل ما ضايل بترتيب العمل: `docs/parity/PHONE-TODO.md` (طلب #574).

**اندمج (17/12):** #565 (المايك بالضغطة تبدأ تسجيل مقفول) · #566 (تسجيل نص المكالمة + محضر الاجتماع) · #567 («مهمة فورية» بصفحة «مهامي») · #569 (الموجة والقفل وإذن المايك) · #572 (الفحص: Postgres و Node من مرآة أمازون بدل Docker Hub) · #573 (تسجيل الصوت طبق الأصل: النص المباشر، اللغة، الإعدادات، المعاينة مع نص التسجيل، السلة) · #559 #560 #561 (ويندوز 3أ و3ب و3ج، ومعها لوحة المفاتيح #563).

**مفتوح ومنتظر (وحالتو بالضبط):**
- **#570** (نسخ الرابط · ذكّرني · لازم ينقرأ): كان أخضر وجاهز، وبعد دمج #573 صار عليه تعارض مع `main` (ملفات المحادثة والمفتاح الأخضر). الحل: دمج `main` فيه ثم تنفيذ `flutter analyze` و`chat_menu_extras_test` و`chat_screens_test`، ثم تعليمه جاهز.
- **#571** (ملاحظة للمشرفين · شيل المعاينة): قاعدته فرع #570. بعد دمج #570: غيّر قاعدته لـ `main` (`gh api -X PATCH …/pulls/571 -f base=main`) وادمج `main` فيه وحلّ التعارض (`message_sheet.dart` و`conversation_screen.dart` و`flutter.ts`). ولا طلبات فوق بعض بعد هيك.
- **#564** (ويندوز: قائمة ☰): مسودة وعليها تعارض. بعد #573 لازم إعادة توليد صور سطح المكتب (`flutter test --update-goldens test/golden/desktop_test.dart`) لأن صف الكتابة صار من اليسار لليمين، وبعدين دمج `main`.
- **#574** (هالخريطة): مسودة، توثيق بس.

**الجاي بالترتيب (ما بدأ شي منو):** قائمة الرسالة مثل الموقع (قائمتين + شريط التفاعلات + اعمل مهمة/تذكرة/مشكلة/الرد بمحادثة أخرى/حوّل للمحفوظة/حذف عندي) ← «مهمة فورية» بقائمة «جديد» ← الصاعقة والنجمة بخانة الكتابة ← الحركة والانتقالات (`TG_MOTION`) ← شكل المحادثات (بانتظار صور موقع أحمد الحقيقي) ← المكالمات ← مهامي ← المكتبة ← ويندوز 6–12. كل واحد طلب لحاله من `main`، ومعه صور الموقع على الجوال جنب التطبيق.

**طرق العمل اللي حكاها أحمد:** شاشة شاشة مش زر زر · التطابق بالشكل **والحركة** (الانتقال، التموّج، الضغطة الطويلة، السحب) · ما بنبني شي بيبعت صورة أو صوت لنموذج («اقرأ النص»، «حوّل الصوت لنص»، «ترجم») قبل كلمته.

**بانتظار أحمد:** شهادة توقيع ويندوز (تحديث ويندوز الصامت) · مفتاح Firebase · فحص على جوال حقيقي (الصوت، النص المباشر، إذن المايك، الدمج بين قطع التسجيل، الحركة) · التثبيت اليدوي مرة وحدة · اسم مجلد Drive · هل مفتاح `workMyTasks` مفتوح عند موقعه، وصور موقعه الحقيقي على الجوال (قائمة المحادثات، المحادثة، مهامي، المكتبة) · معنى «المفتاح» بالتحديث التلقائي.

**ملاحظات تقنية للي بيكمّل:** (1) مكتبة `speech_to_text` جديدة (بنية أندرويد وويندوز نجحت بالفحص) و`VoiceJoiner.kt` بيدمج قطع التسجيل بدون إعادة ترميز؛ ما فيه بديل على ويندوز (بس بلا «كمّل» هناك). (2) لا تعمل `dart format` أبداً. (3) الفحص `check` عنده شغل طويل (حوالي 15 دقيقة)، وأي خلل Docker Hub صار محلول بـ#572. (4) قاعدة الدمج: الجوال والويندوز كل واحد طلب لحاله من `main`، المنسّق هو اللي بيدمج.

## وين وصلنا — Workspace session (2026-12-15, Ahmad's direct order of 22:18: build everything, no waiting)

**Merged (15/12):** #510–#513 (the bar, the top bar, the conversation's bubbles, its head and composer) · #514 (the rank on «المزيد») · #515 (the bar's places by the person's permissions) · #518 (guide: «نتفرّج سوا») · #519 (the signed release workflow) · #520 (the round video from the camera) · #516 + #517 (resumable uploads: the server door and the app) · #521 (the live line: notifications and the ring of a call while the app is closed — Android host code, tested by CI's APK build only) · #524 («اليوم»: the owner's numbers and «واحد متصل») · #525 («مهامي»: the description line).
**Merged since:** #523 (the task page: who sees it, and pin) · #526 (the Windows runner and build job) · #527 (Windows: phone width, mouse drag, no camera rows) · #528 (Windows: videos and files open in the computer's own apps) · #529 (this file) · #530 (the release feed: the signed apps are published on the release `flutter-latest`, no server door) · #531 (the phone app updates itself: finds, downloads, checks, installs on one press).
**Merged since (16/12):** #532 (the Windows installer) · #533 (this plan) · #534 (the push door on the site) · #535 (the phone rings like a real call with the app closed) · #536 (the settings card «تنبيهات الجوال») · #537 (the site's ring stops when the call ends, tab closed too) · #538 (the Windows program stays by the clock and rings) · #539 (share the screen from the Android app and the Windows program) · #540 (the Windows program updates itself, checked against the pinned certificate) · #542 (the lock switch works on the Windows program through Windows Hello; a hidden window counts as going away). **Ready, waits for the merge:** #543 (a Windows toast for a missed call or a note while the window is hidden: the program pairs like the phone and reads the device line). **Nothing else is open in the Windows/call work.** **Waits for Ahmad:** the push project steps below (Firebase + the key on the site) and the Windows signing certificate; nothing built here is tried on a real phone or a real Windows machine yet.

**The six that waited for Ahmad — now built (all «مش مفحوص على جوال حقيقي»):** notifications while the app is closed (#521) · calls (F5, built earlier) · the resumable upload (#516/#517) · the round video (#520, the phone's own camera screen, not a live round preview) · the rank on «المزيد» (#514) · F7: the signed release workflow `Flutter release` (#519, by hand, main only, the Kotlin app's key from the repository secrets, stops without them). The switch itself — removing the Kotlin app — is NOT done: it is marked, not removed, and stays Ahmad's «Run workflow» + his decision after a day of use beside the old app.

**Optional site steps not built, with the reason (each is a product decision or a risk, not a gap):** Q1.8 (the assistant answering about products — customer/product data to a model) · I1.5 (Telegram bridge — messages with customer data) · F1.10 (two app containers — changes how production runs) · M1b (native Android web shell — the Flutter app replaces it). I1.4 (decisions log) is harmless and may come.

**Next (Ahmad's order of 16/12 02:51):** (1) the phone app updates itself — **DONE (#531)**; it works for real after the first run of «Flutter release»; the first signed `zaki-next.apk` is installed once by hand (today's one is debug-signed). (2) Windows: the installer (open PR) → then the Windows app's own automatic update (it downloads the installer and runs it only if it is signed by the pinned certificate), the lock (Windows Hello) and desktop notifications. Each its own small PR.

**Not built, on purpose:** «a toast with no room above the composer when the phone lies down with the keyboard up» — no honest simple fix; the side panel (7k) covers a phone lying down at 768 wide or more.

⚠️ مش مفحوص على جوال حقيقي: the newest install file on his phone, light and dark.

## التطبيق الجاهز للتجربة (Flutter)

- **The newest build (F1–F6s and the glass up to step 7k, from `main` at `f5e41fb8`, all green):** https://github.com/iahmed30004000-wq/zaki-workspace/actions/runs/49311493804 — at the bottom, under «Artifacts», download `zaki-next-debug` (about 120 MB; kept 30 days). You must be signed in to GitHub with the owner's account.
- **A newer one later:** GitHub → repository → Actions → workflow «Flutter» → the newest green run on `main` → Artifacts → `zaki-next-debug` (kept 30 days; «Run workflow» on `main` builds a new one).
- **How:** unzip, send `app-next-debug.apk` to the phone, allow install from that source once, open it. It installs as «زاكي — تجريبي» beside the old app. Full steps: `flutter_app/README.md`, «How to install it on a phone».
- ⚠️ **مش مفحوص على جوال حقيقي**: fingerprint, camera, notifications and the keyboard feel were never run on a real phone. 🔧 One day of use beside the old app before the switch (F7), which is Ahmad's decision.
- ⚠️ Debug-signed (no release key in the repository): it updates only by installing a newer file over it. 🔧 The signed release comes with F7.

## شو ضايل بالخطة (M3) — what is built and what is left

Written 2026-12-13 after F6s. The plan is `docs/restructure/M3-flutter-app.md`; every line says what is built, what is left and why.

| Phase | State |
|---|---|
| F0 foundation | built (sign-in, onboarding, theme, RTL, fonts, lock, crash reports). The sign-in and the onboarding are on the site's door since 2026-12-13: the logo, the stars of «ليل», the form on a card of glass (`docs/flutter/REVIEW.md`, step 6). Since 2026-12-14 the owner's approved logo is the app's adaptive launcher icon and its launch screen (on «ليل»'s colour), cut by `scripts/make-icons.mjs` with the site's icons. ⚠️ مش مفحوص على جوال حقيقي. 🔧 Ahmad looks at the icon on the home screen and the launch screen on his phone, light and dark, before F7. |
| F0b the Android pieces (live line service, notifications while the app is closed, call ring, boot receiver) | **built (#521, merged).** ⚠️ مش مفحوص على جوال حقيقي. The full-screen call screen over a locked phone is not ported on purpose (it would put the app over the lock). |
| F1a–F1c chat | built (list, folders, send/receive, outbox, menus, reactions, forward, pins, groups, topics, bots, search); a chat upload resumes only per file (see below). In glass (`docs/flutter/REVIEW.md`, steps 2, 3 and 7f): the conversation's header and composer, the chat list and the bar, and since step 7f the selection's and the search's heads and the picture viewer — nothing of Material's bar is left in the chat |
| F2 today and tasks | built. «اليوم» and «مهامي» in glass since 2026-12-13 (`docs/flutter/REVIEW.md`, step 7a): the mission card on the dusk scene with one glass panel, «مهمة جديدة» as a round glass button that opens a sheet, «مهامي» with the chat list's head. The independent review of 7a answered in its own pull request: the sheets open over the whole app (above the keyboard and the phone's own bar), kept search words open the search, nothing in the sheet changes while a task is on its way, no «مهمة جديدة» over «ما إلك صلاحية», and the empty card points to the round button. One task in glass since 2026-12-14 (step 7b): the conversation's head pinned at the top, «أنشأها … · …» under the title, the status, the priority and the day as capsules, «إكمال» as a round button, the comments as bubbles, the glass comment box over the keyboard. |
| F3 projects and boards | built. In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7c): «المشاريع» with the chat list's head, the inbox pinned on top and every project a row with its state as a capsule, its description and who made it when; one project and one board with the task page's floating head, the tabs in one glass strip, «لوحة جديدة» the last row, and the board's raised cards with the site's facts. |
| F4 files and notifications | built; ⚠️ the resumable upload of big files needs a server route (below). In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7d), with «المزيد» and «حسابي»: the library and the notifications with the chat list's head and its search, «رفع ملف» a round glass button, a warning and its fix in one note; «المزيد» with the person on the accent as the site's phone menu and every place a quiet row; «حسابي» with the task page's floating head. ⚠️ The rank the site's menu shows waits for a field (below). |
| F5 calls | **F5a built** (2026-12-13): the call screen in glass on the site's existing call doors with LiveKit's Flutter package — start from the conversation, join, rejoin after a drop, leave, «إنهاء للكل», the microphone, the camera and its flip, the loudspeaker — and a foreground service that keeps the call while the screen is off. No new server route, no migration. **F5b built** (2026-12-13): the ring while the app is open, on the site's live line `/api/rt` (already there, read as the Kotlin app reads it) — a private call rings over the whole screen, any other call is a glass card at the top, «ردّ» and «رفض» on the existing doors, the phone's ringtone and the Kotlin app's vibration. No new server route, no migration. ⚠️ مش مفحوص على جوال حقيقي: sound and picture need two real phones. 🔧 One call between the phone and the site before the switch. The ring while the app is CLOSED stays with F0b. |
| F6 the rest | built: approvals, tickets, ideas, CRM, check-ins, campaigns, knowledge sheets, documents, calendar, time, people, departments, spaces, goals, team development, daily routine, reports, requests, watch (list; player not on the phone), guide, account (password, devices, last-seen, theme). In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7e): every list opened from «المزيد» with the chat list's head in the place of Material's bar, one thing opened from a list (an approval, a ticket, a customer, a product sheet, a campaign, an article of the guide, a document) with the task page's head, every «new» button the round accent glass button. Not built on purpose: the list at the end of this file |
| F7 the switch and the signed release | **the signed release workflow is built (#519)**; removing the Kotlin app is Ahmad's decision after a day of use. The Kotlin app in `android/` is untouched. |

## مكالمة واردة بتطلع كاملة حتى لو التطبيق مسكّر — أمر أحمد 16/12 04:24 (أولويتها قبل برنامج ويندوز)

**الطلب:** بس حدا يرنّ على شخص، جوال الشخص التاني يرنّ متل مكالمة حقيقية (شاشة اتصال وارد كاملة، رنّة واهتزاز، «ردّ» و«رفض») حتى لو التطبيق مسكّر أو الجوال مقفول. هلق بيطلع إشعار بس إذا التطبيق شغّال. **الترحيل إضافة بس. كل جزء طلب لحاله، وبيندمج لما يخضر.**

**الخطة (كل بند طلب):**
1. **السيرفر:** رسالة دفع (Firebase Cloud Messaging) عالية الأولوية بتصحّي الجوال: تسجيل «توكن» كل جهاز (عمود جديد اختياري على `AppDevice`، إضافة بس)، ومفتاح الخدمة بينحط من **إعدادات الموقع** (مشفّر، كتابة فقط، مو من متغيرات السيرفر)، والإرسال بنفس `pushTo` اللي بيرنّ فيه الموقع اليوم، ورسالة «وقّفت» لما المتصل يسكّر أو حدا يردّ.
2. **تطبيق الجوال (Zaki Team):** شاشة الاتصال الوارد الكاملة بطريقة أندرويد الرسمية للمكالمات (إشعار مكالمة بـ«شاشة كاملة» فوق القفل، رنّة واهتزاز، وبتوقف لحالها لما المتصل يسكّر أو بعد دقيقة وبتصير «مكالمة فائتة»). الأذونات (الإشعارات + «شاشة كاملة») بتنطلب مرة وحدة مع شرح بالعربي.
3. **الموقع وبرنامج ويندوز:** إشعار ورنّة حتى لو التبويب مش مفتوح.
4. **مشاركة الشاشة بالمكالمة (طلب أحمد 16/12):** التطبيق هلق بيعرض شاشة اللي بيشارك بس، وما بيقدر يشارك شاشتو. بنضيفها بالتطبيق (أندرويد: إذن تسجيل الشاشة وخدمة أمامية خاصة) وببرنامج ويندوز (التقاط الشاشة)، على نفس باب المكالمات. طلب لحاله بعد الرنّة.

⚠️ مش مفحوص على جوال حقيقي: الرنّة فوق القفل والأذونات ما بتنثبت إلا على جوال. 🔧 أحمد بيجرّب مكالمة وحدة قبل ما نعتبرها خلصت.

**شو بدّو يعمل أحمد (مرة وحدة، لما أقلّو إنو جاهز):**
1. يفتح console.firebase.google.com ← «Add project» ← اسم مثلاً «Zaki» (بلا Analytics).
2. جوا المشروع ← «Add app» ← أندرويد ← اسم الحزمة `io.zakiai.workspace`، وبعدين يضيف تطبيق تاني باسم `io.zakiai.workspace.next` ← ينزّل ملف `google-services.json` (بيحتوي الاتنين).
3. GitHub ← المستودع ← Settings ← Environments ← `release-signing` ← «Add environment secret» باسم `FIREBASE_GOOGLE_SERVICES_JSON` والقيمة محتوى الملف كلو.
4. Firebase ← ⚙ Project settings ← «Service accounts» ← «Generate new private key» ← بينزل ملف JSON.
5. الموقع ← الإعدادات ← «التكاملات» ← «تنبيهات الجوال» (الخطوات مكتوبة على البطاقة نفسها) ← يلصق محتوى هالملف ويحفظ (بينكتب مرة وحدة وما بيرجع يظهر).
6. يشغّل «Flutter release» من Actions على `main`، وينزّل `zaki-next.apk` الجديد ويركّبو (أول مرة بإيدو)، ويوافق على الأذونات مرة وحدة.
⚠️ بلا الخطوة 3 التطبيق بيشتغل عادي بس بلا رنّة وهو مسكّر. بلا الخطوة 5 السيرفر ما بيبعت دفع.

## أمر أحمد 16/12 14:39 — حالة المكالمة الطالعة (واتساب/تيليجرام) — كل بند طلب لحاله

المتصل بيشوف تحت الاسم كلمة بتتغيّر لحالها، وبيسمع نغمة رنين (سبيكر وسماعة) ونغمة مشغول، وعدّاد الوقت لما يردّ:
«عم يتصل…» (ما وصلت لسا) · «عم يرن…» (جهاز الطرف التاني قال إنو عم يرن) · «مشغول» (بمكالمة تانية أو رفض) · «ما رد» (بعد المهلة) · «مش متصل هلق» (ما في جهاز شغال أو ما وصل الإشعار) · «00:00» لما يرد.
- **السيرفر (طلب لحاله):** `CallDto.ring` للمتصل بس (مكالمة خاصة) + `ringSeconds`؛ المهلتان **إعداد للشركة** (مدة الرنين 15–120 ث، ومدة «عم يتصل…» 3–30 ث) من بطاقة «مهلة الرنين» تحت «التكاملات»؛ بابان بيقولو «عم يرن»: `POST /api/calls/[id]/ringing` (الجلسة) و`POST /api/device/call-ringing` (مفتاح الجوال). الهجرة إضافة بس (`CallPerson.ringingAt`).
- **التطبيق (جوال وويندوز، طلب لحاله):** الكلمة تحت الاسم + نغمة الرنين ونغمة المشغول عند المتصل + العدّاد + إنو الطرف المستقبل يقول «عم يرن».
- **أندرويد (طلب لحاله):** الرنّة اللي بتجي والتطبيق مسكّر (الدفع) تقول «عم يرن» بمفتاح الجهاز.
- **الموقع (طلب لحاله):** رنّة المتصفّح تقول «عم يرن».
⚠️ لحد ما الأربعة يندمجو، جهاز ما بيقول «عم يرن» بيطلع للمتصل «مش متصل هلق» بعد مدة «عم يتصل…». مش مفحوص على جوال حقيقي.

## أمر أحمد 16/12 18:48 — الاسم «ذكي تيم» (Zaki Team) بكل مكان ظاهر

الموقع (القاموس `app.name` = Zaki Team، `app.nameAr` = ذكي تيم، `app.brand` = ذكي تيم)، شاشات التبويب والتثبيت والإشعارات (`sw.js`)، تطبيق أندرويد (القديم والجديد)، برنامج ويندوز (عنوان النافذة، `Runner.rc`، المثبّت والاختصار والقائمة)، عناوين إصدارات GitHub، مفتاح تقويم iCal، ملف النسخ الاحتياطي، رسالة n8n وMCP. ما تغيّر: اسم المستودع والدومين و`zaki_workspace.exe` (اسم ملف داخلي). ⚠️ ضل «Zaki Workspace» اسم مجلد Google Drive عند أحمد (القرار القديم بـ`drive-store.ts`: بنلاقيه بوسم داخلي مش بالاسم) و«دليل ذكي» اسم الدليل. 🔧 إذا بدّه يتغيّرو: PR لحاله.
## أمر أحمد 16/12 18:10 — «ادخل من المتصفح» لبرنامج ويندوز

الزر: أول شي بشاشة تسجيل الدخول ببرنامج ويندوز («ادخل من المتصفح»)، والإيميل وكلمة السر تحته كاحتياط. بيفتح المتصفح على صفحة الموافقة بالموقع (`/app-sign-in`)؛ «افتح البرنامج» بيرجّع رمز لمرة وحدة (5 دقايق، PKCE، لعنوان البرنامج الخاص على نفس الجهاز بس). الدخول بيتحفظ مشفّر بخزنة ويندوز وبيتجدّد لحاله. القائمة والسحب: إعدادات حسابي ← الأجهزة (الصف «برنامج زاكي على ويندوز»). مش مفحوص على جهاز ويندوز حقيقي. فيه migration (جدول واحد إضافي).

## قاعدة أحمد 16/12 21:01 — التحديث بيطلع لحاله (جوال وويندوز)

لما ينزل تحديث: نافذة «في تحديث جديد (النسخة …) — نزّله؟» بزرين «نزّل وثبّت» و«مش هلق». بيشيك عند الفتح وكل ساعة وعند الرجوع للتطبيق (مرة بالساعة)؛ «مش هلق» بيذكّر بالفتحة الجاية (مش قبل). مافي تنزيل قبل «نزّل وثبّت». نفس الكود للجوال وويندوز (`UpdateLayer`)، والبطاقة بـ«المزيد» و«عن التطبيق» بتضل. التطبيق القديم (كوتلن، مجلد `android/`) ما فيه تحديث ذاتي أبداً: بينزّل يدوي من إصدار `android-latest`.
**لازم أحمد يثبّت يدوي مرة وحدة (لأن نسخته الحالية قبل هالتحديث):** جوال: `zaki-next.apk` («ذكي تيم — تجريبي») أو `zaki-prod.apk` من إصدار `flutter-latest` على صفحة إصدارات المستودع. ويندوز: `zaki-windows-setup.exe` من نفس الإصدار؛ والتحديث التلقائي لويندوز ما بيشتغل إلا بعد شهادة التوقيع (واقف عند أحمد).

## بيستنى أحمد

### شهادة توقيع ويندوز (لتحديث ويندوز التلقائي) — بيستنى أحمد

بعد ما تنحط الشهادة: أول مثبّت موقّع بتثبّتو بإيدك مرة وحدة (هو اللي فيه بصمة الشهادة)، وبعدها كل نسخة جديدة بيحمّلها برنامج ويندوز لحالو ويتأكد إنها موقّعة بنفس الشهادة وبيثبّتها بكبسة «ثبّت». ولحد ما تنحط، بيطلع مثبّت ويندوز **بلا توقيع**: بتثبّته بإيدك مرة وحدة وبيشتغل، والتحديث التلقائي لتطبيق الجوال ما بيتأثر. ما بنعرض على ويندوز تحديث تلقائي بلا توقيع لأنو ما في عندو (متل أندرويد) قفل بيمنع ملف من مفتاح تاني.

الخطوات (مرة وحدة، على أي كمبيوتر ويندوز):
1. افتح «PowerShell» والصق هالأسطر واحد واحد (غيّر كلمة السر بكلمة قوية من عندك):
```
$c = New-SelfSignedCertificate -Type CodeSigningCert -Subject "CN=Zaki" -CertStoreLocation Cert:\CurrentUser\My -NotAfter (Get-Date).AddYears(5)
$p = ConvertTo-SecureString "كلمة-السر-تبعتك" -AsPlainText -Force
Export-PfxCertificate -Cert $c -FilePath $HOME\zaki.pfx -Password $p
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\zaki.pfx")) | Set-Clipboard
$c.Thumbprint
```
2. آخر سطر بيطبعلك «البصمة» (حروف وأرقام): هاي مو سر، ابعتها للمنسّق.
3. على GitHub: المستودع ← Settings ← Environments ← `release-signing` ← «Add environment secret»: اسم `WINDOWS_SIGN_PFX_B64` والقيمة هي اللي بالحافظة (الأمر الرابع نسخها)، واسم `WINDOWS_SIGN_PFX_PASSWORD` والقيمة كلمة السر. وتأكد إنو «Deployment branches» = `main` بس.
4. امسح ملف `zaki.pfx` من الكمبيوتر بعد ما تحفظ نسخة بمكان آمن (بدونو ما بتقدر تجدّد الشهادة).
5. شغّل «Flutter release» من Actions على `main`: بيطلع المثبّت موقّع وبيدخل بملف النسخ.

⚠️ شهادة بتوقيعك أنت (مو مشتراة) بتخلّي ويندوز يقول «ناشر غير معروف» عند أول تثبيت يدوي. 🔧 شهادة مشتراة بتشيل التنبيه، ولا شي ثاني بيتغيّر. ⚠️ صفحات المثبّت نفسه بالإنجليزي (إعداد Inno الافتراضي)، والتحديثات بتمشي بصمت.

### F1b + F4 — a file that resumes in the middle (chat and library) — BUILT

- **Server (PR #516):** `/api/uploads` — open · `PUT` pieces of up to 4 MB · status · finish; it ends in the same functions as `POST /api/chat/uploads` and `POST /api/files`. No migration. The one-shot doors stay.
- **Phone:** `HttpWorkspaceApi.uploadFile` sends a file of 1 MB or more in pieces for those two paths; an unfinished upload's id is kept on the phone, so even a closed app sends only what is missing. Same answer shape, so the outbox and the library are unchanged. ⚠️ Not tried on a real phone.

### 7d — the rank on «المزيد» — ✅ BUILT (Ahmad's order of 15/12)

- `GET /api/me` now carries `user.rank` (OWNER · ADMIN · LEAD · MEMBER · GUEST — the oldest ACTIVE membership, read from the database; `null` for a person with none). The phone's «المزيد» capsule shows it as the site's menu does and falls back to the job title against an older server. No migration. Tests: `tests/me-rank-route.test.ts`, `flutter_app/test/more_glass_test.dart`.

### F1b — recording a round video message — BUILT (#520)

- «+» → «صوّر فيديو دايري»: the front camera, up to a minute, sent as `VIDEO_NOTE`. It uses the phone's own camera screen; a live round preview needs the `camera` plugin and a real phone.

### Sections of the site the phone app does not have, and why (not built on purpose)

None of these needs a new server route or a migration to be built later; each waits for a decision or for a real phone, so they are listed rather than guessed.

- **Archive («الأرشيف») and silent oversight** — reads every private topic and DM with no trace. ⚠️ A phone that is lost would carry that reach. 🔧 Ahmad decides if the phone gets it at all; if yes, behind the fingerprint lock only.
- **Owner's assistant and the owner's board** — hold the owner's own AI key and company-wide figures. ⚠️ Same risk as above. 🔧 Ahmad's word; the key stays write-only on the site.
- **Automation, Telegram and integrations** — they carry integration secrets and the owner's switches. ⚠️ A secret on a phone is a secret that can be lost. 🔧 They stay on the site until Ahmad says otherwise.
- **Manufacturing stock and cost** («مخزون التصنيع») — cost data under `manufacturing.cost`. ⚠️ A phone screen would need the same cutting of prices as the site, proven again. 🔧 Ahmad decides; the daily routine («الروتين اليومي») is built.
- **Structure and member management** (creating people, ranks, capabilities, suspending, offboarding) — a mistake here locks people out or hands out reach. 🔧 Stays on the site; the phone shows people (read only).
- **F7 — replacing the Kotlin app** — the signed release workflow exists (#519); removing the Kotlin app stays Ahmad's decision after trying the new one. The Kotlin app in `android/` stays untouched.
