# أزرار تطبيق الجوال — الفحص (أمر أحمد 16/12 22:15)

> الفحص الأول: جدول **الشاشة · الزر · شغّال/مش شغّال · السبب**. هالملف بيتحدّث مع كل طلب بيصلّح زر. ما في جهاز حقيقي بالجلسة، فكل «شغّال» هون يعني: مربوط بشي بيعمله + مغطّى باختبار بيضغطه؛ «مش مفحوص بجهاز» يعني بدّه ضغطة حقيقية.

## الأزرار اللي أحمد حكى عنها

| الشاشة | الزر | الحالة | السبب / الإصلاح |
|---|---|---|---|
| المحادثة | 🎤 تسجيل الصوت (موجة · قفل · إذن المايك) | **صلّحته وكمّلته (طلب 22:17)** — موجة حيّة، قفل فوق المايك، والإذن بيتطلب وقت الاستعمال | مسك ← موجة ووقت، فوق قفل، يسار إلغاء، إفلات إرسال. أول مرة: ينطلب الإذن وبعدين «امسك مرة تانية». |
| المحادثة | 🎤 تسجيل الصوت — كل حالات شريط التسجيل (طلب 17/12 00:24) | **انبنت طبق الأصل** | مسك ← موجة/حلقة ووقت، قفل فوق، يسار إلغاء، إفلات إرسال؛ النص المباشر (مفتاح `voiceLiveText`) مع اختيار اللغة وإعدادات الكلام و«ابعت كنص»؛ إيقاف مؤقت ← معاينة التسجيل ونصه؛ سلة. |
| المحادثة | 🎤 تسجيل الصوت (الأصلي) | **كان مش شغّال — صلّحته (طلب هالفرع)** | الضغطة القصيرة كانت بس بتقول «اضغط مطوّلًا». الموقع عالموبايل بيبدأ التسجيل بنقرة وبيعطي: سلة · إيقاف مؤقت · إرسال. هلق نفس الشي: نقرة = تسجيل مثبّت بزرّيه، والضغط المطوّل بيسجّل ويرسل بالإفلات، والسحب لفوق بيثبّت، والسحب للجنب بيلغي. «تفريغ الكلام المباشر» (خدمة نص الشركة) لسا ناقص |
| المكالمة | تسجيل نص المكالمة | **ناقص — الطلب الجاي** | علامة «عم يتسجّل النص» وزر «سجّل النص / وقّف» للمالك (GET/POST `/api/calls/<id>/minutes`) ما كانوا بالتطبيق. + شاشة محضر الاجتماع |
| الدخول | تسجيل الدخول | **بدّه وصف من أحمد** | الكود نفسه سليم وبيمشي ضد الموقع (اختبارات + نفس الباب). إذا ما بيدخل: شو بيصير بالضبط (ما بيعمل شي؟ بيطلع كلام أحمر؟ شو نصه؟). ولو قصده «التسجيل اليومي»: شاشة `/checkins` عندها زر «أرسل» و«عذر» وناقصها نافذة إعدادات المدير |

## الفحص الآلي لكل الشاشات (22:17)

فتحت كل شاشة بلا معرّف (28 مسار) على موقع تجريبي وقرأت كل زر ظاهر: **ما في ولا زر ظاهر مطفي أو بلا معالج**؛ الأزرار الظاهرة كلها إلها فعل. يعني المشكلة مش «أزرار ميتة» بالكود، المشكلة بنوعين:
1. **أزرار الموقع اللي ما إلها مقابل بالتطبيق** (ناقصة) — القائمة الكاملة بـ `docs/parity/SITE-VS-APP.md` (عمود «الناقص»)، وكل طلب بيسدّ منها وبيشطبها هون.
2. **أزرار فيها علّة بالتشغيل مش بالكود** (ما بتنكشف إلا على جهاز حقيقي): تسجيل الصوت كان منها (إذن المايك وقت أول ضغطة) وانصلّحت بطلب #569.

الأزرار اللي انسدّت لهلق: تسجيل الصوت (#565 و#569) · تسجيل نص المكالمة ومحضر الاجتماع (#566) · «مهمة فورية» (#567). الجاي (حسب أولوية أحمد): المحادثات ← المكالمات ← المهام ← المكتبة.

## أزرار لها مفتاح وما في أي اختبار بيضغطها (مولّد من الكود، مش حكم)

هدول موجودين ومربوطين بشي، بس ما حدا بيضغطهم باختبار — أولى بالفحص اليدوي أو باختبار جديد:

| الملف | الأزرار (المفاتيح) |
|---|---|
| `lib/src/account/ui/account_screen.dart` | `session-end-${s.id}` |
| `lib/src/approvals/ui/approvals_screens.dart` | `approvals-view-$v` · `approval-file-${f.id}` · `decide-CHANGES` |
| `lib/src/auth/onboarding_screen.dart` | `confirm` |
| `lib/src/calendar/ui/calendar_screen.dart` | `calendar-prev` · `cal-task-${t.id}` |
| `lib/src/chat/ui/chat_list_screen.dart` | `mute-${p.key}` · `list-retry` |
| `lib/src/chat/ui/composer.dart` | `attach-camera` · `attach-video` · `attach-round` · `attach-file` · `composer-cancel` · `join-button` |
| `lib/src/chat/ui/emoji_panel.dart` | `emoji-$e` · `zaki-$id` · `gif-${g.savedId ?? g.attachmentId}` |
| `lib/src/chat/ui/media_viewer.dart` | `viewer-retry` |
| `lib/src/chat/ui/message_sheet.dart` | `menu-copy` · `menu-save-gif` |
| `lib/src/chat/ui/search_results.dart` | `hit-message-${m.id}` |
| `lib/src/checkins/ui/checkins_screen.dart` | `checkins-tab-today` · `ck-task-${t.id}` · `team-task-${t.id}` |
| `lib/src/crm/ui/crm_forms.dart` | `cust-cancel` · `opp-stage-$s` · `opp-cancel` |
| `lib/src/crm/ui/crm_screen.dart` | `customer-${cu.id}` |
| `lib/src/crm/ui/customer_screen.dart` | `opp-${o.id}` · `opp-stage-text-${o.id}` |
| `lib/src/documents/ui/document_screen.dart` | `doc-copy-mine` |
| `lib/src/files/ui/library_screen.dart` | `upload-dismiss-${u.name}` |
| `lib/src/guide/ui/guide_screens.dart` | `guide-${e.slug}` · `guide-cta` · `guide-prev` |
| `lib/src/ideas/ui/ideas_screen.dart` | `ideas-filter-$s` |
| `lib/src/knowledge/ui/sheet_media.dart` | `sheet-photo-$i` · `sheet-opinion-$i` |
| `lib/src/production/ui/production_screen.dart` | `routine-check-${i.id}` |
| `lib/src/projects/ui/board_screen.dart` | `card-new-${column.id}` |
| `lib/src/projects/ui/goals_screen.dart` | `goal-slider-${g.id}` |
| `lib/src/projects/ui/projects_screen.dart` | `project-${p.id}` |
| `lib/src/requests/ui/requests_screen.dart` | `requests-tab-$t` |
| `lib/src/time/ui/time_screen.dart` | `time-week` · `time-delete-${r.id}` |
| `lib/src/work/ui/task_screen.dart` | `step-tick-${st.id}` |
| `lib/src/work/ui/task_sheets.dart` | `ask-cancel` · `remind-$i` |
| `lib/src/work/ui/today_screen.dart` | `today-show-rest` · `pinned-${p.id}` · `reminder-done-${reminder.id}` |

## الخطوة الجاية

ترتيب التصليح: المحادثات ← المكالمات ← المهام ← المكتبة، شاشة شاشة مقابل جدول `SITE-VS-APP.md`، وبكل طلب صورة الموقع عالجوال جنب صورة التطبيق.
