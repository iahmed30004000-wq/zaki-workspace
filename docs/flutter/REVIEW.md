# The Flutter app, screen by screen — review of 13/12/2026

The owner installed «زاكي — تجريبي» from `main` (artifact `zaki-next-debug`, run 49144139025) on his phone and rejected it: «المنظر بخر
كتير ومش نفس الشي اللي بنيناه». This review compares every screen with the Kotlin app (`android/`) and the site (D1,
`docs/restructure/D1-design-system.md`; the phone look of `src/app/tg-phone.css`). The glass system that answers it is in
[`GLASS.md`](GLASS.md).

⚠️ No emulator could run where this review was made (no KVM, and Google's download host is closed to the build machine).
🔧 Every picture below is a golden screenshot of the REAL app: `flutter_app/test/golden/` pumps the whole signed-in app with a company's data, at a
phone's size (392×850, density 2) with the app's own fonts, a status bar and a gesture bar. They are checked on every pull request, so they cannot
drift from the code. Left of each picture: the theme «ليل» (the default); right: «تيليجرام نهاري». «مش مفحوص على جوال حقيقي».

## للمالك — الخلاصة

| الشاشة | شو الغلط | الحل |
|---|---|---|
| المحادثة | زر «لآخر الرسائل» بيطلع فوق زر المايك بالزبط: المايك بيختفي وبيبان كأنه زرّين | زر وحيد فوق خانة الكتابة، والمايك ظاهر دايماً — ✅ انصلح |
| المحادثة | راس الشاشة عادي بدون زجاج، ما في زر اتصال ولا فيديو، ولا «آخر ظهور» | راس زجاجي: رجوع، الصورة والاسم وآخر ظهور، واتصال وفيديو — ✅ انصلح |
| المحادثة | سهم الرجوع بيأشّر للجهة الغلط | سهم بيأشّر لليمين زي تطبيق الكوتلن — ✅ انصلح بكل الشاشات |
| المحادثة | خانة الكتابة: المشبك برّا والوجه جوّا بالجهة الثانية | حبّة زجاج وحدة: الوجه يمين، المشبك يسار، والمايك جنبها — ✅ انصلح |
| المحادثة | كل مكالمة سطر رمادي لحاله | المكالمات ورا بعض بتنطوى بسطر واحد «5 مكالمات» وبتفتح قائمتها — ✅ انصلح |
| المحادثة | بالثيم الليلي اسم صاحب الرسالة المردود عليها ما بينشاف جوّا رسالتي | لون بينقرأ على فقاعتي — ✅ انصلح |
| المحادثة | الخلفية لون سادة | خلفية المكعبات زي الكوتلن، والزجاج فوقها — ✅ انصلح |
| المحادثة | من جوالك (13/12): رسالة صوتية جاية طلع عليها «ما قدرنا نشغّل الرسالة الصوتية» بلا سبب، ورسالتك الصوتية طلعت نقاط بلا موجة | ✅ إذا رسالة ما اشتغلت بيكتب السبب مكان وقتها: الملف مش موجود عالخادم، أو التخزين ما عطاه هلّق، أو ما في إنترنت (وبيجرّب مرة تانية لحاله)، أو غلط بالخادم. وكل رسالة موجتها على قدّ أعلى صوت فيها، واللي ما إلها موجة بتطلع خط بدل النقاط. ⚠️ إذا ملف الرسالة ضايع من الخادم، الجوال ما بيقدر يرجّعه. 🔧 جرّب نفس الرسالة عالموقع: إذا ما اشتغلت هناك كمان، ملفها مش موجود عالخادم |
| المكالمات | التطبيق ما فيه مكالمات أبداً (المرحلة الخامسة ما انبنت) | ✅ زرّين الاتصال والفيديو بمكانهم وبيفتحوا شاشة المكالمة بالزجاج: المايك، الكاميرا وقلبها، مكبّر الصوت، والأحمر «اطلع»؛ اللي بيحكي عليه حلقة؛ والمكالمة بتضل شغّالة لو انطفت الشاشة. ✅ ولما حدا يرنّ عليك والتطبيق مفتوح: بيرنّ بنغمة الجوال وبيهزّ، وبتطلع شاشة كاملة لمكالمة الخاص فيها «ردّ» أخضر و«رفض» أحمر، ولمكالمة المجموعة شريط زجاجي فوق. ⚠️ إذا التطبيق مسكّر أو بالخلفية ما بيرنّ. 🔧 لهلّق التطبيق الأصلي بيضل يرنّ وهو بالخلفية، والتجريبي بيلحقه لما تنبنى خدمته اللي بتشتغل بالخلفية |
| قائمة المحادثات | الوقت مش ملزوق بطرف السطر، كل سطر بمكان | انصلح هون، ومعه فحص |
| قائمة المحادثات | التبويبات أزرار عادية، ودائرة ذهبية لحالها تحتها | راس زجاجي عايم فوق المحادثات: العنوان، وحبّة زجاج فيها الفلتر والبحث والمزيد، والمجلدات بشريط زجاجي واحد والمختار حبّة بلون الثيم، وزر «جديد» دائرة بلون الثيم فوق الشريط — ✅ انصلح |
| الشريط السفلي | شريط عادي ومؤشره ذهبي | شريط زجاجي عايم بعيد عن الأطراف، والمختار حبّة بلون الثيم، والعدد فوق الأيقونة لحد «9+» — ✅ انصلح |
| الدخول | شاشة فاضية: ما في شعار ولا زينة، والنموذج على الأرضية مباشرة. (الاسم بالحروف اللاتينية مش غلط: هو الاسم اللي اخترته بـ6/12، والموقع بيكتبه هيك) | ✅ شعار الدلفين فوق الاسم، ونجوم ذهبية خفيفة ورا متل الموقع، والنموذج على بطاقة زجاج؛ والغلط بيطلع بملاحظة واضحة تحت الخانات. وأول دخول لموظف جديد صار على نفس الباب |
| الشعار وأيقونة التطبيق | أيقونة التطبيق صورة مربّعة: الجوال بيصغّرها جوّا دائرة بيضا، وشاشة الفتح بيضا فاضية، والشعار بكل مكان نسخة أقدم من الدلفين | ✅ الشعار اللي اعتمدته بـ13/12 صار بكل مكان، بس بتغيير حجمه بلا رسم ولا تلوين: بالموقع (أيقونة التبويب، والتطبيق المثبّت، وباب الدخول، والقائمة الجانبية) وبالتطبيق (أيقونة كاملة بشكل الجوال، وشاشة فتح بلون «ليل» والشعار بنصها). ⚠️ ذيل الدلفين بالصورة واصل لطرف الدائرة اللي الجوال بيقصّها، فبهديك الأيقونات بس الشعار أصغر شوي حتى ما ينقص الذيل. 🔧 إذا بدك ياه بحجمه الكامل هناك، ابعتلنا نسخة الدلفين فيها أصغر شوي. ⚠️ أيقونة الآيفون كمان أصغر شوي، مع إنه الآيفون بيدوّر الزوايا بس وما بيوصل للذيل. 🔧 إذا بدك ياها كاملة، كلمة منك |
| اليوم | «المهمّة الجاية» بطاقة عادية بلا زينة، والتحية سطر صغير، وخانة «أضف مهمّة» بنص الشاشة | ✅ التحية صارت عنوان الشاشة، بنفس مكان عنوان المحادثات بالزبط. «المهمّة الجاية» صارت بطاقة فيها منظر الغروب والنجمة والطريق متل الموقع، وفوق آخرها لوح زجاج فيه الشريط الذهبي والعنوان و«ابدأ المهمّة» و«خلّصتها». الثيمات السادة إلها بطاقة سادة. و«مهمة جديدة» صارت دائرة بلون الثيم تحت على اليسار، بتفتح نافذة الإضافة |
| مهامي | شريط عادي فوق، والتبويبات أزرار عادية، والبحث والفلتر سطر لحالهم | ✅ نفس راس المحادثات: العنوان، وحبّة زجاج فيها الفلتر والبحث، والتبويبات الستة بشريط زجاجي واحد مع عدد كل وحدة |
| النوافذ اللي بتطلع من تحت | الشريط السفلي كان فوقها: بيغطّي آخرها وبياخد الضغطة («رسالة جديدة»، الفلتر)، و«مهمة جديدة» كانت تنزل تحت لوحة المفاتيح وأزرار الجوال | ✅ صارت تطلع فوق كل التطبيق: فوق الشريط ولوحة المفاتيح وأزرار الجوال، بلا فراغ تحتها، وعالجوال الصغير بتنزل لتحت لحتى توصل للزر |
| صفحة المهمّة | شريط عادي فوق، والحالة والأولوية سطور بقائمة، وزر الإنجاز زر عادي، والتعليقات أسطر بلا صور، وخانة التعليق بآخر الصفحة، والتعليق القديم مكتوب عليه «متأخرة» | ✅ راس زجاجي ثابت فوق: رجوع، وحبّة فيها رقم المهمّة ولوحتها، و«ذكّرني». تحت العنوان «أنشأها فلان · والوقت» متل الموقع، والحالة والأولوية والموعد حبّات ملوّنة، و«إكمال» زر عريض بلون الثيم. الخانات قائمة بأيقوناتها وصور الناس، والخطوات إلها شريط تقدّم، والتعليقات فقاعات جنب صورة صاحبها مع يومها، وخانة التعليق زجاج تحت فوق لوحة المفاتيح، وبعد الإرسال الصفحة بتنزل لعند تعليقك |
| المشاريع | شريط عادي فوق، وخانة البحث دايماً ظاهرة، والحالة كلمة باهتة بطرف السطر، وزر «مشروع جديد» مربّع | ✅ نفس راس المحادثات: العنوان مع اسم المساحة، وحبّة زجاج فيها الفلتر والبحث، والبحث بيفتح خانة زجاج مكان العنوان وزر الرجوع بيضل بمكانه. صندوق المهام مثبّت فوق متل الموقع، وكل مشروع سطر فيه حالته حبّة ملوّنة، ووصفه، وعدد مهامه ولوحاته، ومين أنشأه وإيمتى، وبآخره «‹». و«مشروع جديد» دائرة بلون الثيم تحت |
| المشروع واللوحة | شريط عادي فوق، والتبويبات أزرار بإطار، و«لوحة جديدة» زر لحاله، وأعمدة اللوحة صناديق بإطار والبطاقات سادة | ✅ راس زجاجي ثابت فوق متل صفحة المهمّة. بالمشروع: الحالة والموعد حبّات، وشريط التقدّم بلون الإنجاز، والتبويبات بشريط زجاجي واحد، واللوحات قائمة آخر سطر فيها «لوحة جديدة». باللوحة: «إضافة عمود» دائرة زجاج، والأعمدة مدوّرة واسمها مكتوب كامل وعددها بحبّة بلون الثيم، والبطاقات طالعة بظلّ خفيف وفيها اللي بالموقع: الرقم والأولوية ومين والموعد بلونه والتعليقات والخطوات ومين أنشأها، وزر «⋯» لنقل البطاقة بحجم الإصبع |
| المكتبة والإشعارات | قوائم عادية، أزرار ذهبية، سهم الرجوع غلط | ✅ نفس راس المحادثات: رجوع، والعنوان، وحبّة زجاج فيها الفلتر والبحث (وبالإشعارات «تحديد الكل كمقروء»)، والبحث بيفتح خانة زجاج مكان العنوان وزر الرجوع بيضل بمكانه. العنوان الطويل بينزل لسطرين عالجوال الصغير بدل ما ينقطع، والكلمة الوحدة ما بتنقسم بنصها: بتصغر شوي لتطلع كاملة. كل ملف علامته رمادية بدائرة، و«رفع ملف» دائرة بلون الثيم تحت، والرسالة اللي بتطلع تحت بترفعها فوقها. تنبيه التخزين وحلّه صاروا بملاحظة وحدة بإشارة مرسومة، والإشعار الجديد عريض مع نقطة بلون الثيم |
| المزيد | العنوان «الرئيسية» بشريط عادي، واسمك سطرين عاديين، وعدد الإشعارات نقطة حمرا عالجرس، والأسهم بالمقلوب «›» | ✅ العنوان «المزيد» بنفس مكان وحجم عناوين الشاشات التانية مهما كبّرت الخط، ولما تفتحه من «⋮» بالمحادثات إله زر رجوع. فوق بطاقة بلون الثيم متل قائمة الموقع عالجوال: أول حرف من اسمك واسمك و@اسمك ووظيفتك، وبتفتح «حسابي». كل مكان سطر هادي: أيقونة رمادية واسمه و«‹»، وعدد الإشعارات الجديدة بحبّة بلون الثيم، و«تسجيل الخروج» آخر إشي بالأحمر. ⚠️ الموقع بيكتب رتبتك بالبطاقة والجوال ما بيعرفها. 🔧 حقل صغير بالخادم بإذنك |
| حسابي | شريط عادي، والتنبيهات سطور لحالها بعيدة عن حلّها | ✅ راس زجاجي ثابت متل صفحة المهمّة. فوق أول حرف من اسمك بدائرة كبيرة، واسمك و@اسمك ووظيفتك. كل تنبيه مع حلّه بملاحظة وحدة، و«اطلع من كل الأجهزة» بالأحمر |
| باقي صفحات «المزيد» | شريط عادي فوق بسهم رجوع مسطّح، وزر «جديد» مربّع، وبالموافقات أزرار الفلتر مكتوب عليها رموز بدل كلمات | ✅ كل قائمة (الموافقات، التذاكر، الأفكار، الزبائن، المستندات، بطاقات المنتجات، الحملات، الدليل، الناس، وكل الباقي، وصفحة المساحة بالمحادثات) إلها نفس راس المحادثات: رجوع زجاجي والعنوان جنبه. الصفحة الوحدة (موافقة، تذكرة، زبون، حملة، مستند، مقال بالدليل) إلها رجوع وحبّة زجاج فيها اسمها، وأزرارها دواير زجاج جنبها، و«حفظ» المستند بيضوى بلون الثيم بس لما تغيّر إشي. كل زر «جديد» دائرة بلون الثيم تحت عاليسار. وأزرار الموافقات صارت «بانتظاري» و«طلباتي» و«كل الطلبات» |
| المحادثة: لما تحدد رسائل، أو تدوّر جوّاها، أو تفتح صورة | شريط عادي فوق بيغطّي الرسائل، وزر الحذف أحمر، وسهم «تحويل» بيأشّر لورا. والصورة فوقها شريط رمادي عريض فيه كلام وإكس عاديين | ✅ صاروا زجاج متل راس المحادثة والرسائل بتمرق من تحتهم. لما تحدد: إكس زجاجي، وعدد الرسائل بحبّة، والتحويل والنسخ والحذف بحبّة وحدة، والحذف بيسألك قبل بالأحمر. البحث: رجوع زجاجي وخانة بحبّة زجاج بتكبر لما تكبّر الخط، وآخر نتيجة ما بتنزل تحت أزرار الجوال. الصورة: إكس زجاجي و«1 من 2» بحبّة زجاج، وساعة الجوال وبطاريته بيضا وتحتها شريط غامق رفيع قدّها بس، فبتنقرا حتى فوق صورة بيضا متل صورة الشاشة. سهم «تحويل» صار بيأشّر لقدّام، وقارئ الشاشة رجع يقول اسم المحادثة لما تفتحها |
| القوائم الصغيرة، وسؤال «متأكد؟»، والرسالة اللي بتطلع تحت بعد أي عملية | القائمة بتغطّي الزر اللي فتحها وما إلها حدود، ونافذة السؤال ضيّقة قد كلامها ومدوّرة كتير وما إلها حافة، والرسالة شريط ملزوق بآخر الشاشة بيدفش زر «رفع ملف» لفوق | ✅ متل الموقع: القائمة بتطلع تحت زرّها بحافة رفيعة، و«حذف» فيها بالأحمر. نافذة السؤال بعرض الشاشة إلا هامش صغير من كل جهة، بحافة هادية، وعنوانها صغير وواضح، والشاشة وراها بتغمق. والرسالة حبّة عايمة بعيدة عن الأطراف، فوق زر «رفع ملف» وما بتحرّكه، وكلامها واضح بكل الثيمات. وبالأماكن الأربعة اللي بالشريط تحت (الدردشة، اليوم، مهامي، المزيد) بتطلع فوق الزر المدوّر («جديد» و«مهمة جديدة») وفوق الشريط وما بتغطّيهم، حتى الرسالة اللي بتبعتها مهمة أو محادثة فتحتها من هون لما ترجع. وبهالأماكن بتضل رسالة وحدة، الأجدد. ولما يكون الجوال مقلوب ولوحة المفاتيح مفتوحة وما في محل للزر والرسالة فوقه، الزر بيتنحّى لحتى تتسكّر اللوحة، فالرسالة بتضل على الشاشة. ⚠️ الرسالة بتعوم أربع ثواني فوق السطر اللي فوق الزر، فلو كبست عليه بهديك اللحظة بتكبس عالرسالة. 🔧 اسحبها لتحت بتروح. ⚠️ بالمحادثة، إذا طلعت رسالتين ورا بعض، التانية لسّا بتستنى دورها متل قبل، وممكن تطلع على القائمة بعد ما ترجع. 🔧 بخطوة لحالها بتصير متل رسايل الأماكن |

## الفروقات عن الموقع — شاشة شاشة (15/12/2026)

**كيف انعملت:** شغّلت الموقع (نسخة `main`) على جهاز البناء بقاعدة بيانات تجريبية فيها مهام ورسائل قليلة، وصوّرته بعرض **٣٩٠** (جوال، كثافة ٢) بالثيم الليلي. صور التطبيق هي الـgolden (٣٩٢×٨٥٠، نفس الثيم). كل صورة: **يسار = الموقع · يمين = التطبيق** (`review/site-vs-app/`).
⚠️ بيانات الموقع هون تجريبية (٤ مهام، ٥ رسائل) والتطبيق بيانات مثال: الفرق بالشكل والترتيب مش بالمحتوى. مش مفحوص على جوال حقيقي.

**نوع الفرق:** 🎨 شكل (بينصلّح بالتطبيق) · 🧩 ناقص (الباب موجود، بينبني بالتطبيق) · ⚖️ كان قرار من قبل بشكل مختلف — **أمر المالك 15/12 «بدي اياه زي الموبايل فيرجين من الموقع»** بيعني: الموقع هو المرجع، وبتنقلب لـ🎨 بعد ما نعرف أي نسخة (أ أو ب) · ⏳ بيستنى أحمد (بدّو باب سيرفر جديد).

### ١) الشاشة الرئيسية «اليوم» — ![home](review/site-vs-app/home.png)

| # | الموقع | التطبيق | النوع | الحل |
|---|---|---|---|---|
| ١.١ | شريط فوق ثابت: اسم المساحة وشعارها، حرف الحساب، «+» ذهبي، الجرس، «؟»، مفتاح الثيم، وخانة «وين بدك تروح؟» — حوالي ثلث الشاشة | ما في شريط: التحية هي العنوان، والجرس بـ«المزيد» | ⚖️ | بيقرره المالك: الشريط بياكل الشاشة على الجوال. الاقتراح: يضل التطبيق بلا شريط، وزر البحث بكل قائمة |
| ١.٢ | التحية («مساء الخير يا …» + التاريخ) سطر صغير جوّا بطاقة «المهمّة الجاية» تحت مكان المهمة، ولا في عنوان للشاشة | التحية هي عنوان الشاشة فوق البطاقة (متل «الدردشة» و«مهامي»)، والتاريخ والمساحة تحتها | ⚖️ | بيقرره المالك: نقلها جوّا البطاقة بيشيل عنوان الشاشة |
| ١.٣ | بطاقة المهمّة: الشارة الذهبية، العنوان، «اليوم · المشروع»، حبّة الأولوية، «ابدأ المهمّة» و«خلّصتها» | نفسها بالزبط | ✅ | — |
| ١.٤ | «لوحة التحكم» للمالك: أرقام الشركة (متأخرة، أُنجز اليوم، الالتزام بالمواعيد، نشطين اليوم) وزر «افتح لوحة التحكم كاملة» | ما فيها؛ بدالها شريط تقدّم «٢ من ٦ خلصت» وقائمة مهام اليوم | 🧩 | باب `control-panel/home` موجود: بطاقة أرقام للمالك بس تحت بطاقة المهمة، والقائمة تضل تحتها |
| ١.٥ | شريط «واحد متصل» + حرف الشخص فوق الشريط السفلي | ما في | 🧩 | باب `presence` موجود: سطر صغير فوق الشريط |
| ١.٦ | الزر العايم: دائرة زرقا فيها فقاعة دردشة | دائرة زرقا فيها «+» (مهمة جديدة) | ⚖️ | بيقرره المالك: الدردشة بالتطبيق تبويب لحاله بالشريط |

### ٢) المحادثة — ![conversation](review/site-vs-app/conversation.png)

| # | الموقع | التطبيق | النوع | الحل |
|---|---|---|---|---|
| ٢.١ | راس مسطّح بخط فاصل: سهم رجوع، «💬 عام» واسم المساحة، جرس، اتصال، ⋮ | راس زجاجي عايم: رجوع، صورة واسم و«آخر ظهور»، اتصال، فيديو، بحث | ⚖️ | بقرار سابق (الراس الزجاجي، خطوة ٢). الموقع ما فيه فيديو ولا بحث بالراس |
| ٢.٢ | كل الرسائل فقاعات بإطار رفيع وخلفية الثيم؛ رسالتي مش ملوّنة، واسم الكاتب فوق الفقاعة وصورته جنبها | رسالتي فقاعة ملوّنة بلون الثيم بلا اسم، والباقي رمادي، وصورة المرسل بس بالمجموعات | ⚖️ | شكل الفقاعة بقرار «تيليجرام» (D1). بيقرره المالك إذا بدّو إطار الموقع |
| ٢.٣ | خلفية الشاشة سادة | خلفية مكعبات | 🎨 | نفس الكوتلن (بقرار سابق) |
| ٢.٤ | خانة الكتابة: مايك ملوّن يمين، الحقل، و«+» يسار (فيه كل المرفقات) | حبّة زجاج: وجه + حقل + مشبك، ومايك مدوّر جنبها | ⚖️ | ترتيب الأزرار بيقرره المالك |
| ٢.٥ | علامة الإرسال مو ظاهرة، والوقت بدون صح | صحّين بالوقت | 🎨 | التطبيق أكتر معلومات؛ بيضل |

### ٣) المهام — ![tasks](review/site-vs-app/tasks.png)

| # | الموقع | التطبيق | النوع | الحل |
|---|---|---|---|---|
| ٣.١ | مفتاح بتبويبين «مهامي / المشاريع» + عنوان «مهامي» + وصف + زر «مهمة فورية +» | عنوان «مهامي» وحبّة زجاج فيها بحث وفلتر؛ زر «+» عايم | 🎨 | زر «مهمة فورية» بالتطبيق = الزر العايم؛ بينكتب وصف قصير تحت العنوان |
| ٣.٢ | تبويبات الفلتر بأعداد: اليوم، قادمة، متأخرة، مكتملة، مسندة إلى… | اليوم، متأخرة، قادمة، مسندة إلي، أنشأتها | 🎨 | تعديل الأسماء لتطابق الموقع «مكتملة» بدل «أنشأتها»؟ بيقرره المالك |
| ٣.٣ | سطر المهمة: دائرة، المفتاح «ZD-1»، نقطة الأولوية، أيقونة تقويم، التاريخ بالبرتقالي، اسم المسؤول — **وعنوان المهمة ما بيبان** | العنوان + «المشروع · الأشخاص» والتاريخ على الطرف | ⚠️ موقع | علّة بالموقع (عنوان المهمة مقصوص على ٣٩٠): بيتسجّل بالـ«شفتها بس ما لمستها» تحت |

### ٤) صفحة المهمة — ![task](review/site-vs-app/task.png)

| # | الموقع | التطبيق | النوع | الحل |
|---|---|---|---|---|
| ٤.١ | صفحة نموذج: حقول (مسؤول بمربع اختيار، أولوية، «مين بيشوفها؟»، تاريخ) بتعبّي الشاشة؛ أزرار «ثبّت / تكرار / ذكّرني» فوق | راس زجاجي + عنوان + حبّات + زر «إكمال» كبير + صفوف بأسهم + وصف + خطوات | ⚖️ | بقرار سابق (خطوة ٧ب). «ثبّت» و«تكرار» غايبين من التطبيق: 🧩 باب `tasks/[id]` موجود |
| ٤.٢ | «مين بيشوفها؟» + التحذير ⚠️ والحل 🔧 تحته | ما في | 🧩 | صف «مين بيشوفها؟» مع التحذير بالصفوف (نفس الباب) |

### ٥) قائمة المحادثات — ![chat_list](review/site-vs-app/chat_list.png)

| # | الموقع | التطبيق | النوع | الحل |
|---|---|---|---|---|
| ٥.١ | بطاقتين: مساحة «Main Workspace» (مواضيع: عام، التنبيهات + «موضوع جديد») وبطاقة «خاص» + «رسالة جديدة»، وفلاتر «الكل / غير المقروء / اللي ذكروني فيها» | قائمة وحدة بصور دوائر، آخر رسالة ووقت وعدّاد، وتبويبات بأعلى | ⚖️ | شكل القائمة بقرار «تيليجرام»؛ فلتر «ذكروني» موجود بالتطبيق |
| ٥.٢ | «اجتماع جديد» (فيديو) فوق | ما في | 🧩 | باب الاجتماع موجود؛ بيحتاج شاشة مكالمات (F5) |

### ٦) الشريط السفلي — ![bar](review/site-vs-app/bar.png)

| # | الموقع | التطبيق | النوع | الحل |
|---|---|---|---|---|
| ٦.١ | شريط مسطّح بعرض الشاشة ستة أماكن: اليوم، الدردشة، الشغل، المكتبة، نتفرّج سوا، الإدارة؛ المختار حبّة | شريط زجاجي عايم أربعة أماكن: الدردشة، اليوم، مهامي، المزيد | ⚖️ | الأربعة بقرار مثبّت (خطوة ٣)؛ المكتبة و«نتفرّج سوا» والإدارة موجودين تحت «المزيد». بيقرره المالك إذا بدّو ستة |

### ٧) نسخة «النظام الجديد» من الموقع على الجوال (مفاتيح `navV2` + `chatLayoutV2` + `tgPhone` + `tgLook`…)

⚠️ الموقع عنده نسختين على الجوال، وبتتحدّد بمفاتيح الشركة (`src/lib/features.ts`): **أ** (المفاتيح الافتراضية، الجداول فوق): شريط ثابت فوق + شريط أماكن تحت. **ب** (المفاتيح الجديدة شغّالة): قائمة جانبية ☰ بدل الشريط السفلي، وشريط فوق لكل مكان (العنوان، ☰، بحث، جرس، «+» ذهبي = «جديد»)، وتبويبات المكان تحته. بعمل الصور من ب كمان (`review/site-vs-app/b_*.png`، يسار = الموقع · يمين = التطبيق). 🔧 لازم نعرف أي نسخة شغّالة عند المالك قبل ما نبني: شاشة «الميزات» بالإعدادات بتقول.

| # | الموقع (ب) | التطبيق | النوع |
|---|---|---|---|
| ٧.١ — ![b](review/site-vs-app/b_chat_list.png) | قائمة المحادثات: ☰، جرس، مفتاح ثيم، ⋮، الشعار؛ خانة «بحث»؛ فلاتر «الكل / غير مقروء / خاص / المساحات / ذكروني» و«+»؛ صف «الرسائل المحفوظة»؛ صف الشركة بحبّات المواضيع؛ زر كتابة أزرق وكاميرا | عنوان «الدردشة» وحبّة زجاج (⋮ بحث فلتر)، تبويبات، صفوف بصور، زر قلم، وشريط سفلي أربعة أماكن | ⚖️→ المالك قال «زي الموقع»: تبديل الراس والصفوف والأزرار |
| ٧.٢ — ![b](review/site-vs-app/b_conversation.png) | راس: رجوع + حبّة (صورة، الاسم، «عضو واحد · المساحة») + اتصال و⋮؛ خلفية رسوم (دلفين، طيارات ورق، نجوم)؛ رسالتي زرقاء رمادية وتالية داكنة باسم الكاتب ملوّن وصورته جنبها؛ الوقت جوّا الفقاعة؛ خانة: وجه، حقل، مشبك، مايك دائري | راس زجاجي شبيه، خلفية مكعبات، رسالتي ملوّنة بلون الثيم بدون اسم، الوقت وصحّين، خانة بمايك يسار | 🎨 الخلفية والفقاعات وترتيب الخانة |
| ٧.٣ — ![b](review/site-vs-app/b_tasks.png) | «مهامي»: عنوان المكان «الشغل» + ☰ بحث جرس «+»؛ تبويبات المكان (مهامي، المشاريع، الطلبات)؛ عنوان ووصف؛ تبديل قائمة/لوحة/تقويم وأنا/المساحة/مشروع؛ بحث و«روتين المهام»؛ فلاتر بأعداد وقوائم «كل المشاريع/كل المراحل»؛ سطر «مهمة جديدة: اكتب العنوان»؛ بطاقات مهام بدائرة وعنوان و«ZD-1 · المشروع» وصورة المسؤول وتاريخ ذهبي | عنوان «مهامي» وحبّة زجاج وتبويبات فلتر، صفوف بدون صور، زر «+» عايم | 🎨/🧩 |
| ٧.٤ — ![b](review/site-vs-app/b_task.png) | صفحة المهمة: فتات الخبز (ZD-1 › اللوحة › المشروع › المساحة)، أزرار «ثبّت/تكرار/ذكّرني»، بطاقة بحقول (المسؤول، الأولوية، «مين بيشوفها؟» + التحذير ⚠️🔧، التاريخ، التصنيفات، الوصف) | راس زجاجي، عنوان، حبّات، «إكمال»، صفوف بأسهم | ⚖️→ «زي الموقع» |

### شو بنبني بالدور (الأهم أول)، كل وحدة طلب مسودة صغير

١. «اليوم»: بطاقة أرقام الشركة للمالك (١.٤) · ٢. «اليوم»: سطر «المتصلين» (١.٥) · ٣. صفحة المهمة: «ثبّت» و«مين بيشوفها؟» (٤.١–٤.٢) · ٤. «مهامي»: وصف قصير تحت العنوان (٣.١). الباقي (⚖️) بيستنى كلمة المالك، ما بنغيّر شي مثبّت بقرار سابق.

### شفتها بس ما لمستها (على الموقع، مش على التطبيق)
- سطر المهمة بـ«مهامي» على جوال ٣٩٠ ما بيعرض عنوان المهمة (٣.٣).
- بالشاشة الرئيسية بطاقة «نشطين اليوم» بتنقطع من تحت خلف زر الدردشة العايم وشريط «واحد متصل».

## Per screen

Each entry: what is wrong (position · size · glass · broken · missing), the Kotlin app's or the site's answer, and where it is fixed.

### Conversation — `before/conversation.png`, `before/conversation_scrolled.png`, `before/composer_typing.png`

![conversation](review/before/conversation.png)
![conversation, scrolled up](review/before/conversation_scrolled.png)

- **Broken — the mic and the «doubled» down button are one bug.** `conversation_screen.dart` shows the jump-to-newest button as a Scaffold
  `FloatingActionButton.small` at `endFloat`, which in RTL is the bottom LEFT corner: exactly where the composer's 48 accent mic circle stands. Two
  accent circles are drawn on top of each other: the mic disappears («ما في زر مايك») and the pair reads as one button drawn twice («زر النزول
  مرسوم مرتين»). It shows whenever the list is more than 400 px from the newest message or opened at an unread mark, so it is there most of the
  time. Kotlin: one 44 circle (surface, border, accent arrow) at the bottom end of the MESSAGES box, 12 in, above the composer, never over it.
- **Missing — the call and video buttons.** The header has search only. Kotlin: video and call `RoundIcon`s tinted with the accent when
  `calls != false && me.canCall != false` (a topic only with `me.canCall`). The Flutter app has no call code at all: phase F5 (LiveKit) is not
  built. The server doors exist (`POST /api/calls`, `/api/calls/[id]/token|joined|leave|decline|end|…`), so no new door is needed for the button.
- **Missing — the subtitle.** A private chat shows no «آخر ظهور»; Kotlin shows the last seen time, or the typing line in the accent, or the member count.
- **Position — the back arrow points the wrong way.** Five back buttons (`conversation_screen.dart` ×2, `space_screen.dart`, `task_screen.dart`,
  `projects_widgets.dart`) draw `Icons.arrow_forward`, which Flutter mirrors in RTL into «←». Kotlin's `AutoMirrored.ArrowBack` draws «→».
- **Glass — none.** A plain Material AppBar on a solid surface. Kotlin and the site float the header (the site: round surface-1 buttons at 94% with
  the card shadow, a pill for the picture and the name, the call buttons sharing one pill).
- **Position — the composer.** Attach sits outside the field at the right, emoji inside it at the left. Kotlin: ONE pill (radius 23, surface-1,
  card shadow) with ☺ at the start and 📎 at the end, and beside it a 46 round button: the mic while empty, send with content, ✓ while editing.
- **Broken — call lines.** Five call events are five grey pills. The site folds a run of three or more call lines of one day into one chip with a
  phone icon and «N مكالمات» (`src/lib/chat/viewport/calls.ts`, `CallsChip`), which opens the list (`CallsDialog`).
- **Broken — a reply inside my own bubble, night themes.** `_ReplyBlock` draws the quoted author and its bar in the accent; on «ليل» my bubble IS
  the accent, so the name and the bar vanish and leave an empty gap (`before/conversation.png`, left; visible on the right).
- **Missing — the wallpaper.** A flat `chat-wallpaper`; Kotlin draws its boxes pattern in `chat-pattern` (`Modifier.chatWallpaper`).
- Voice notes: recording works (hold the mic, slide to cancel) and goes through the existing upload door; it was simply hidden by the button above.

⚠️ The site's PHONE look (`tg-phone.css`, the switch `tgPhone`, measured on the owner's pictures) runs its bars left to right: back at the left,
the mic at the right. The Kotlin app runs right to left: back at the right, the mic at the left. 🔧 This review follows the Kotlin app, as the task
asks («buttons where the Kotlin app has them»); the glass pieces are direction-free, so the other order is one line per bar if the owner prefers it.

### Chat list — `before/chat_list.png`

![chat list](review/before/chat_list.png)

- **Position — the times wander.** The name's `Flexible` and a `Spacer` split the free space, so every row's time stands somewhere else. **Fixed in
  this pull request** (`chat_row_tile.dart`, test «every row's time stands at the row's end edge»).
- **Glass / colour — the tabs.** Material `ChoiceChip`s filled with the accent, and a lone gold filter circle under them (the Material scheme's
  `secondary` is `accent-2`, the gold: D1 wants one accent for selection). Kotlin: `PillStrip`, one pill holding the tabs, the chosen one the accent
  at 15% with the accent's text, counts as small pills.
- **Size — the new-chat button** is a square Material FAB that covers the last row; Kotlin and the site: a round button above the floating bar.

### The bar at the bottom (every top screen)

- **Glass / colour.** A Material 3 `NavigationBar`: a solid strip with a GOLD pill under the chosen place. Kotlin `FloatingTabBar` and the site's
  `telegram-tab-bar.tsx`: a floating pill (radius 24, surface-1 at 85–95%, a hairline, the card shadow) above the system bar, the chosen tab the
  accent at 15%.

### Sign-in — `before/sign_in.png`

![sign in](review/before/sign_in.png)

- ~~**Broken — Latin on screen.** The title is `appshell.name` = «Zaki Team». The brand is «زاكي» in Lalezar (`font-brand`).~~ Wrong: «Zaki Team»
  is the owner's name for the product (2026-12-06, `app.name`, pinned by `tests/arabic-ui.test.ts`), and the site's door writes it the same way, left
  to right. It stays.
- **Missing — the door.** The login door is one of the four places D1 allows decoration, and the page is bare. It is always «ليل» while signed out.
  Step 6 built it (below).

### Today · My tasks · Task — `before/today.png`, `before/my_tasks.png`, `before/task.png`

![today](review/before/today.png)
![my tasks](review/before/my_tasks.png)
![task](review/before/task.png)

- Plain Material lists; the gold of `accent-2` on the selected filter and the bar; the task's back arrow points the wrong way (above).
- Today's mission card is the one allowed decoration and it is flat.

### Projects · Project · Board — `before/projects.png`, `before/project.png`, `before/board.png`

![projects](review/before/projects.png)
![project](review/before/project.png)
![board](review/before/board.png)

- Plain lists and cards; the board's columns are flat boxes; back arrows point the wrong way (`backButton` of `projects_widgets.dart`).

### Library · More · Account · Notifications — `before/library.png`, `before/more.png`, `before/account.png`, `before/account_themes.png`, `before/notifications.png`

![library](review/before/library.png)
![more](review/before/more.png)
![account](review/before/account.png)
![themes](review/before/account_themes.png)
![notifications](review/before/notifications.png)

- Plain Material lists; nothing floating, so nothing glass; the gold bar. The rows' chevrons point backwards, «›» (Material's `chevron_left`,
  turned by the right-to-left page); this line said «‹» until step 7d enlarged the picture.

## The glass, before it is applied — mock screens

Made of the real glass pieces (`lib/src/theme/glass.dart`), the real bubbles, rows and wallpaper, at the phone's size
(`test/golden/glass_mocks_test.dart`). Left «ليل», right «تيليجرام نهاري».

![conversation in glass](review/glass/conversation.png)
![chat list in glass](review/glass/chat_list.png)

Every theme, the header and the composer over its own wallpaper:

![every theme](review/glass/every_theme.png)

## After — the conversation (step 2)

The same three screens after step 2, from the same golden tests. Left «ليل», right «تيليجرام نهاري».

![conversation, after](review/after/conversation.png)
![conversation scrolled up, after: the folded calls and ONE way back](review/after/conversation_scrolled.png)
![composer with words, after: send beside the pill](review/after/composer_typing.png)

- The header floats in glass (`conversation_header.dart`): back «→» at the right, the picture with the name and the site's last seen
  (`lastSeenText`, a port of `src/lib/last-seen.ts`; no line when the answer carries no `peerLastSeenAt`, as `dmSubtitle` does), then video,
  call and search in one pill. The call buttons follow the Kotlin rule (`ConversationHeader.callable`).
- ~~⚠️ The call screen is not built in this app (F5), so the call buttons said so, with the fix.~~ Step 4 built it (below): the buttons start
  the call.
- ONE jump button, glass, at the end of the messages above the composer (`to-newest`); the mic beside the composer pill is always there.
- The composer is one glass pill (☺ start, field, 📎 end) with the round accent mic: hold to record, slide away to cancel (the button turns
  the danger colour), let go to send through the existing upload door; with the company's voice notes off it is the send button.
- Three or more call lines of one day fold into «N مكالمات» (`foldCalls`, the site's `calls.ts`); a tap lists them with their times.
- A quoted reply on a bubble that is the accent takes the bubble's text colour (`replyInk`, ≥ 3:1 in all eight themes).
- Every back button in the app draws `arrow_back_rounded`, «→» in RTL (`expectBackArrow` checks the sections, the task and the space).

### The owner's phone, 13/12: the voice messages

The owner's second screenshot from his phone (dark theme, a private chat) showed six things. Four were already fixed by step 2 above; the
voice messages are fixed here, each with a test that failed before the fix (`test/chat_attachments_test.dart`, `test/media_test.dart`).

![a voice message that cannot be heard, after: the reason in place of its time](review/after/voice_failed.png)

- **(a) An incoming voice message said «ما قدرنا نشغّل الرسالة الصوتية».** The phone showed that sentence only when it could not fetch
  the note's file; playing never showed it. The reason was thrown away, a broken line was not tried again, and a file the phone's player
  refused threw past the player and left the button on «pause». As for why that one file: the site's attachment door
  (`src/app/api/chat/attachments/[id]/route.ts`) answers a bare 404 for every file it cannot give — its bytes missing on the server, or not
  this person's to read — and a refusal of Drive comes back as `files.drive_unavailable`. Now the tile says which, in place of its time:
  «المرفق غير موجود.» for the 404, the Drive sentence, the line's own sentence (after one more try), the server's error. A file the player
  refuses is forgotten, so the next tap fetches it again, and the button is never left on «pause».
  ⚠️ A bare 404 cannot tell a lost file from a file that is not the person's to read. 🔧 Play the same message on the site: if it fails
  there too, its file is gone from the server.
- **(b) The owner's own voice message showed a row of dots.** The wave stored with it was empty or very low, so every bar was drawn at
  its smallest height, against the loudest possible sound. All three apps send a wave with the note and the server keeps it; which app recorded this one cannot be told from the picture (the version on the phone had its
  microphone hidden under the jump button, so the note may have come from another app). Now every note's wave is drawn against its own
  loudest moment, so a quiet note keeps its shape. A note with nothing measured is one plain line instead of dots. The phone's own
  recordings are scaled the same way before they are sent, and send no wave when nothing was measured.
  ⚠️ A note stored flat cannot show its real shape. 🔧 Reading the wave out of the sound itself needs a decoder on the phone: a later step.
- **(c) Two round buttons stacked at the bottom corner, (d) no microphone:** fixed by step 2. There is one jump button above the composer,
  and the microphone is always beside it.
- **(e) A long stack of grey call lines:** fixed by step 2. Three or more calls of a day fold into one glass row with a call icon (red when
  one was missed) and their count; a tap lists each call with its icon, its sentence and its time. The date lines keep their own shape.
- **(f) No call buttons in the header:** fixed by step 2 (call and video) and step 4 (the call screen).

## After — the chat list and the bar (step 3)

The chat list, «اليوم», «مهامي» and «المزيد» after step 3, from the same golden tests. Left «ليل», right «تيليجرام نهاري».

![chat list, after](review/after/chat_list.png)
![today, after: the floating bar](review/after/today.png)
![my tasks, after: the chosen chip is the accent, not the gold](review/after/my_tasks.png)
![more, after: the list ends above the bar](review/after/more.png)

- The chat list's head floats in glass over the rows (`chat_list_screen.dart`): the title at the start, ONE glass pill at the end with the filter
  (its count on its corner), the search and «المزيد»; the magnifier turns the title into a glass search field whose cross closes and clears it.
  Under it the folders in ONE glass strip (`GlassTabStrip`, Kotlin's `PillStrip`) that scrolls sideways when they do not fit; a folder's count is a
  small pill beside its name. The rows run under the head and start below it, and so does the pull to refresh.
- The new-chat button is Kotlin's 56 round accent button at the bottom end (the left in Arabic), 16 above the floating bar; the last row can always
  scroll above both.
- The bar at the bottom (`GlassTabBar`, Kotlin's `FloatingTabBar`): one glass pill 12 from the sides and 8 above the system's bar, at most 448 wide;
  places 48 high, the icon over the name; a count on the icon's top end corner, «9+» past nine; a press shrinks a place to 0.95 (nothing moves under
  reduced motion). The places scroll behind it: «اليوم», «مهامي» and «المزيد» end above it.
- The chosen tab, folder or place is a SOLID capsule: the accent at 15% on surface-1 with the accent on it (`selectionOn`).
  ⚠️ Laid on glass, the accent over its 15% did not keep 4.5:1 against whatever may pass behind in any of the eight themes.
  🔧 The capsule is solid, so its words keep 4.8:1 or more, in the accent, in all eight themes (`glass_test.dart`).
- The gold is gone from selection everywhere: the Material scheme's `secondaryContainer` (chosen chips, segmented buttons, tonal buttons such as the
  lists' filter) is the same accent capsule on the page. ⚠️ The site's tonal button is the accent at 8%; here it is 15%, the selection's.
  🔧 One constant (`GlassSpec.selection`) if the owner wants them apart.
- The notes under the folders (offline, the outbox, a filter on) keep their own solid surface: their red words and their button were measured on it.

## After — the call screen (step 4)

A private call (left «ليل», right «تيليجرام نهاري»): the two people, the one speaking ringed in the accent; and a group's call with the host's
«إنهاء للكل». From the golden tests (`test/golden/screens_test.dart`).

![a private call, after](review/after/call.png)
![a group's call, after: a grid of four and «إنهاء للكل»](review/after/call_group.png)

- The conversation's call and video buttons start its call through the site's own door (`POST /api/chat/conversations/[id]/call`): a private chat
  rings, a group or a topic does not ring everybody (its people see the call in it) — the site's call button and the Kotlin app. The answer is the
  call started or the one already going on, so the button also brings back a call the person left the screen of.
- The call is the Kotlin app's `CallEngine` ported (`lib/src/calls/call_engine.dart`) on the doors the site and the Kotlin app use: the detail, a
  pass that does not stamp «joined» (`prefetch`), the room `zk-<id>` on the calls server with LiveKit's own Flutter package, then «joined». The site's
  rules: the microphone opens at once only in a private chat or for the starter; a video call starts on the loudspeaker, an audio call on the
  earpiece; a network drop rejoins quietly (6 tries, 1-2-4-8-15-15 s) and gives back what the person chose; a final reason ends it (removed, the seat
  taken on another device, the room closed, with how it ended); every 15 s the site is asked again. No new server door, no migration.
- The screen in glass (`lib/src/calls/ui/call_screen.dart`): the people fill the screen as tiles — one alone, two one above the other, more a grid of
  two that scrolls clear of the glass — with the picture or the camera (the front one as a mirror), the accent's ring on whoever speaks, a crossed
  microphone on a muted one, «إنت» on mine. Over them, in glass, the way back «→» with the call's name and its state, «إنهاء للكل» for the host
  (solid, the danger colour); at the bottom each control its own round glass, the accent when on: the microphone, the camera, flipping it (while it
  is on), the loudspeaker, and the red «اطلع». A refusal (the microphone not allowed) is a solid note under the head with where to allow it.
- «رجوع» leaves the screen, not the call (as Kotlin). While the call runs a foreground service of the microphone (and the camera) keeps it when the
  screen goes off, with its notification and «اطلع» on it (`CallService.kt`, the Kotlin app's, its words from the app).
- ~~⚠️ A call to this app does not ring yet: the ring travels on the site's live line (`/api/rt`), which the app does not read yet.~~ Step 5
  built it (below): the app rings while it is open.
- ⚠️ Closing the app from the recent apps ends this phone's side of the call (the call lives in the app's engine; the Kotlin app keeps it in its
  service). 🔧 Leave the app open in the background; keeping the call beyond the app comes with the phone's own service (F0b).

## After — the ring (step 5)

A private call rings over the whole screen; any other call is a glass card at the top while the page under it stays usable. Left «ليل», right
«تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`).

![a private call ringing, after: «ردّ» green, «رفض» red](review/after/ring.png)
![a topic's call ringing, after: the glass card over the chat list](review/after/ring_card.png)

- The live line (`lib/src/live/live_line.dart`) is the Kotlin app's `LiveLine` ported, on the site's door (`GET /api/rt?tab=flutter`, the session
  cookie): open while the app is in front, closed when it leaves. A line that went quiet for 60 s is closed and opened again (the site writes a
  ping every 25 s); a failed opening waits 1, 2, 5, 10 then 30 s; «bye» because a newer tab took the seat waits 60 s, «bye» because the person
  signed out signs the app out. A line that comes back within 30 s asks for what it missed (`Last-Event-ID`); later, or after the app was left,
  it does not, so an old ring never rings. No new server door.
- The ring (`lib/src/calls/call_ring.dart`) is the site's `CallRing`: `call.ring` asks the call's detail and rings only if the call has not ended
  and nobody answered, for 30 s at most (the site's `RING_FOR_MS`); `call.changed` asks again and stops it the moment it is answered somewhere
  else or ended. «رفض» posts the site's own decline; «ردّ» opens the call screen of step 4. A ring for the call the person is already in is
  nothing; a ring during another call only vibrates, and «ردّ» leaves the first call for the new one. «رجوع» on the full screen, leaving the app
  and signing out silence it; the card leaves «رجوع» to the page under it.
- The look (`lib/src/calls/ui/call_ring_view.dart`), the site's two forms: a private call fills the screen (the caller's picture with two soft
  rings growing out of it, «سارة عم يرنّ عليك», «مكالمة صوت», then «رفض» and «ردّ» as 72 round buttons with their word under them); any other call
  is a glass card 12 from the sides at the top, at most 448 wide, with 44 buttons. «ردّ» is the new solid `ok` glass with `okFg` on it, «رفض»
  the danger one: their icons keep 3:1 in all eight themes (`glass_test.dart`). Under reduced motion nothing moves: one still ring, no fade.
- The sound is the phone's own (`Ring.kt`, the Kotlin app's calls channel): the default ringtone as a ringtone, and Kotlin's vibration
  (0, 700, 500, 700, 500). The phone's ringer mode decides: silent is silent, vibrate only vibrates.
- ⚠️ The app rings only while it is open. Closed or in the background it does not: the Kotlin app hears its ring through its own service and
  the device's pairing key (`/api/device/stream`). 🔧 The phone's own service (F0b) brings it here too; until then the Kotlin app keeps ringing.
- ⚠️ It plays the phone's default ringtone, not a sound chosen in the site. 🔧 As the Kotlin app does; a chosen sound comes with the phone's
  settings screen if the owner asks for it.

## After — the sign-in door (step 6)

The sign-in (always «ليل»: signing out brings the default theme back) and a new person's first step, which is in their own theme. Left «ليل», right
«تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`).

![sign in, after: the logo, the name, the stars and the card of glass](review/after/sign_in.png)
![the onboarding, after: the same door, wider](review/after/onboarding.png)

- The door is the site's `DoorShell` (`lib/src/theme/door.dart`): the theme's decoration over the whole screen, the owner's logo (56, the corners of an
  app icon) over «Zaki Team» written left to right, the line «مساحة العمل» under it (the Kotlin app's), then the form on ONE card of glass at most
  384 wide (448 for the onboarding) and 16 from the sides.
- «ليل» and «نهار» wear the site's field of eight-pointed stars in the star's gold (`StarField`, a port of `patternTileSvg`): the ink and the tile
  reach the app generated from `PATTERN` (`ZkTheme.stars`), and a star is the site's to the hundredth (`door_test.dart`). A flat theme wears nothing,
  as on the site. Nothing moves: the site's default level («light») is static.
- The logo is the owner's approved picture, cut to 192 by `scripts/make-icons.mjs` (`flutter_app/assets/brand/logo-192.png`), credited with it. A reader hears
  «Zaki Team» once: the picture says nothing the name does not.
- The site's card is opaque because words over a picture need a scrim; here the card is the glass, whose tint is as dense as its words need over any
  backdrop. On it every word is the text or the quiet text, the two colours the glass is measured for: the title (the theme's title face, the site's
  wider word gap), the labels (quiet even when the field is focused), the onboarding's step (`text-xs text-fg-muted`, as the site writes it; the
  Kotlin app's accent would not keep 4.5:1 on glass in seven of the eight themes). Out of the card, «Zaki Team» and its line keep 4.5:1 over a star.
- A refusal (a wrong password, a session the site ended) is a solid note under the fields: the danger colour on `surface-2` (5.1:1 or more in all
  eight themes; on glass it would not keep 4.5:1 in six of them), read out the moment it appears.
- ⚠️ The site's Islamic and neon themes draw pictures at the door (a rosette, its corners and a skyline; a photograph). The app does not carry those
  files, so in those themes the onboarding's door is plain. 🔧 The sign-in itself is always «ليل» with its stars; the files can be copied into the
  app if the owner wants them at the onboarding.
- ⚠️ The site's onboarding has more than its door: a bar of the steps, an icon beside each title, the notice's points in a box, and «تسجيل الخروج»
  under the card (the app has no way out of the onboarding but finishing it). 🔧 Left for the onboarding's own step; this one gives it the door.

## After — the approved logo (its own pull request)

![before, from left to right: the installed site's icon cut round, the iPhone's icon, the app's launcher icon (a plain square that Android shrinks inside a white circle), the app's blank white launch screen, the older dolphin on the sign-in door](review/before/logo.png)
![after: the approved dolphin in each, the launcher icon a full adaptive icon cut round, the launch screen the night colour with the logo in its middle](review/after/logo.png)

From left to right: the installed site's icon as a round mask cuts it, the iPhone's icon in its rounded square, the Flutter app's launcher icon on
Android 8 and later (cut round, as the Pixel launcher does), the app's launch screen before Android 12, and the logo on the sign-in door.

- The owner's approved logo (`docs/brand/zaki-team-logo-1024.png`, 13/12) is the one source. `scripts/make-icons.mjs` cuts every size from it
  (the site's logo, the web icons, the favicon, the iPhone icon, the Flutter app's launcher icons, its adaptive icon and its launch screen logo) and
  redraws nothing: each is the picture at that size, pixel for pixel (`tests/pwa-icons.test.ts` resizes the approved file itself and compares). It
  replaces the first picture of 6/12, an older render of the same dolphin. The script that cleaned that picture's corners is gone with it: run on a
  file the script now writes, it would repaint the approved logo. The approved one has no outline in its corners, and the test still proves it.
- ⚠️ The tip of the dolphin's tail reaches 0.42 of the size from the centre, past the circle of 0.40 a phone keeps when it cuts an icon round.
  🔧 Where the phone cuts the icon (the installed site's maskable icon, the adaptive icon's layer) the logo is set smaller by exactly
  that and a pixel more (484 of 512), exactly in the middle, on its own field carried to the edges by repeating its own edge pixels. The test checks that the middle IS the
  logo and that no pixel of the field is anything but the logo's edge. If the owner wants the logo whole there, the fix is a version of the logo
  with the dolphin a little smaller, from him.
- ⚠️ The iPhone's icon is fitted the same way (168 of 180) only because this repository's test held it to that circle before the approved logo:
  iOS only rounds the corners and shows everything within 0.5 of the size from the centre, so the whole logo would fit. 🔧 The owner's word: the kind
  «apple» takes the whole logo in the script, and the test drops the circle for it.
- The adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml`) is what every phone the app installs on shows (the floor is Android 8); before it, Android
  shrank the plain square inside a white shape of its own. The launch screen was white (black on a dark phone). It is now the default theme's
  colour «ليل» with the logo in its middle, with the site's rounded corners, before Android 12; from Android 12 the phone draws the launcher icon on
  that colour (`values-v31` and `values-night-v31`: on a dark phone `values-night` would otherwise win). The colours are written by the script.
- ⚠️ The approved picture has a fine grain (about one level of noise in its flat blue), which lossless files keep: the 512 icons weigh about 220 KB
  where the old ones weighed 84 KB, and the site's logo 174 KB instead of 67 KB. 🔧 They are fetched once and kept by the browser. A lossy copy would
  change pixels of the logo, so none is used; the test still fails on a file past 256 KB.
- In the app only the sign-in door's logo changes (`sign_in` and `onboarding`, both themes, drawn again); every other picture is the same.
- ⚠️ مش مفحوص على جوال حقيقي: the launcher's shape and the launch screen are drawn by the phone, not by Flutter, so no golden picture can show them.
  The sheet above is drawn from the very files the phone will use. 🔧 Ahmad looks at both on his phone, light and dark, before F7.

### The independent review of the logo, answered

The review found no picture redrawn or recoloured and every Android file valid; its points were about checks that let a wrong picture through.
Each change it made to the files now fails the tests, on the same pictures that pass:

1. The safe zone is pinned at the maskable rule's 0.40 (at 0.44 the tail went back out with every check green).
2. "Only resized" is checked pixel by pixel as well as on the mean: no channel more than 8 levels off, not one in a thousand more than 2. A red
   square of 26 x 26 now fails, and so does a red dot stamped on every picture (17 checks; 12 pictures carried it and passed before).
3. The approved source is pinned by its SHA-256, the picture of the branch `assets/zaki-team-logo`: a recoloured source fails, and a new logo is a
   new line in the test, made on purpose.
4. A fitted icon keeps a pixel to spare inside its circle (1.77 to 2.51 now; the test holds half a pixel), and the check that the mark is no
   speck follows the logo's own reach: with the dolphin set smaller (0.35 and 0.39 of the size) only the pin of the source fails, where the
   iPhone's and the maskable icons failed and an adaptive layer came out 0.17 of a pixel past its circle. The seven fitted pictures moved by two
   to four pixels; the sheet above is drawn again.
5. The site's WebP has exactly the 512 icon's pixels (a near-lossless file writes the same `VP8L` header and passed).
6. Android's XML is read without its comments and must be well formed (the logo's layers commented out, as Flutter's template ships them, and a
   broken file passed).
7. The launch screen's corners are checked by their geometry: a logo cut to a circle fails.
8. The iPhone's icon: the reason given was wrong (above); it stays fitted as before, the owner's call.
9. The small ones: the source is 927 KB (by the file's own rule), the plain launcher icon is described as what it is (no phone that installs
   the app shows it), and the two lines that lacked a warning's fix have one.

## After — «اليوم» and «مهامي» (step 7a)

Left «ليل», right «تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`).

![today, after: the greeting as the title, the mission card on the dusk scene with its glass panel, «مهمة جديدة» at the bottom end](review/after/today.png)
![«مهمة جديدة» over the day: the sheet over the whole app, with room under its button](review/after/today_new.png)
![my tasks, after: the chat list's head and the six tabs in one glass strip](review/after/my_tasks.png)

- The places of the bar share one head: the title at the start, on the same line and at the same edge — the chat list's «الدردشة», the
  greeting of «اليوم», «مهامي» (measured on the pictures). No flat bar on top.
- «المهمّة الجاية» is the site's Today strip (`src/components/today/today-hero.tsx`) on a phone (`lib/src/work/ui/today_hero.dart`). In «ليل»
  and «نهار» — the two themes whose `.zk-hero-photo` the site draws (`ZkTheme.dusk`, generated and pinned to `globals.css`) — the card wears the
  dusk scene (`public/brand/hero/workspace-dusk.svg`, cut to 1600×800 by `scripts/make-flutter-art.mjs`, credited) at its own 2:1 across its top:
  the star on the horizon and the road to it. ONE glass panel covers the scene's last 56 points, 12 from the card's sides, so the road runs into
  it. On it: the skewed ribbon «المهمّة الجاية» (the scrim colour on the gold, 4.5:1 by the gate), the title in the theme's title face, the
  project and the day with «عاجلة» / «عالية» on a solid capsule, then «ابدأ المهمّة» (the task's page) and «خلّصتها». The card has the
  site's corner of the theme (`ZkTheme.cardRadius`, generated from `radius-card`).
- On the glass only the text and the quiet text are written, the two colours measured on glass. Everything coloured is solid: the danger and the
  warning on `surface-2` (5.1:1 or more), «خلّصتها» on `surface-1` with the gold tick (3:1 or more), the accent button with its own text (6:1
  or more). A test holds the buttons' words to the theme's font: a bare style would fall back to a font with no Arabic.
- The flat themes (D1) get the same card, plain: no picture, no glass, as on the site.
- With nothing due the card points to what is there: «ما في مهمّة مستحقّة اليوم. أضف وحدة من زر «مهمة جديدة»، وبتصير هي مهمّتك الجاية.»
  (a phone line in `ar.app-shell.json`: the site's own sentence sends the person to a form under the card, which the phone does not have).
  With nowhere to add it says only the site's «ما عندك مهام اليوم». With only later work the day's heading also says «ما في شي مستحق اليوم»,
  as the site's group does.
- «مهمة جديدة» is the round accent glass button of 56 at the bottom end (Kotlin's `RoundFab`, the chat list's «جديد»). The quick add moved
  from the middle of the day into a sheet (the Kotlin app's dialog) that closes with the space the task landed in; a refusal stays in the sheet
  with the text kept; while the task is on its way nothing in the sheet can be changed, and on success the sheet closes itself, whatever was
  opened above it. The sheet stands over the keyboard and the phone's own bar, and scrolls to its button on a small phone with large text. With
  nowhere to add — no space, no project the person may add to, or «اليوم» closed by the owner while the day kept from before is shown — there is
  no button, and with no project to add to the site's line stands where the form was.
- «مهامي» has the chat list's head: the title, ONE glass pill with the filter (its count on its corner) and the search; the search opens as a
  glass field in the title's place and its cross clears it; words kept from the last visit open it by themselves, so no row is hidden by words out
  of sight. The six tabs are one glass strip with their counts, floating over the rows, which start under it and stop under the title.
- Found on the way: the sheets of the four places («رسالة جديدة», the filter of «مهامي», «مهمة جديدة», the chat list's menu and «كتم الإشعارات»)
  opened UNDER the floating bar, which covered their foot and caught their taps. They now open over the whole app (the root navigator), so
  they measure the real screen: the keyboard and the phone's own bar, not the room of the floating bar. For a popup that still opens on the
  places' own navigator (a menu, a dialog, a list that drops down) the bar steps aside (`PopupWatch`, `lib/src/shell/nav_shell.dart`): not
  drawn, not touchable, its room kept so nothing behind moves.
- ⚠️ The site's Islamic and neon themes draw their own pictures on the Today card (an ornament, a photograph); the app does not carry those
  files, so in those themes the card is plain. 🔧 They can be cut into the app the way the dusk scene was, if the owner wants them.
- ⚠️ The site's title of the mission is in Lalezar, which the app does not carry; the app uses the theme's title face. 🔧 One font file and
  its credit, if the owner wants the site's letters exactly.
- «خلّصتها» is read as «خلّصتها: <the task>», the site's spoken label, as a button of its own (the card around it is not a button).
  ⚠️ On the site, «خلّصتها» also plays «تمّت المهمّة! — كمّل عالجاية» over the card for a moment before the next mission comes; the app says
  it with a line at the bottom and the next mission comes at once. 🔧 The moment needs the card to hold the finished mission while it plays:
  left for its own small step, with the site's two lines.

### The independent review of step 7a, answered

Step 7a was merged before its independent review came back; the review's points are answered in a pull request of their own, each with a
test that failed before the fix (`test/work_screens_test.dart`).

1. Words kept in the search of «مهامي» from the last run filtered the list while the search was closed, so rows were missing with no word
   in sight. The search now opens by itself whenever the kept words are not empty.
2. The sheet «مهمة جديدة» went under the keyboard and the phone's own bar (it was measured against the floating bar's room), and on a small
   phone with large text its button could not be reached. It now opens over the whole app, stands above the keyboard and the phone's bar,
   and scrolls to its button. The same move fixed the band the floating bar left at the foot of the other sheets.
3. While the task was on its way the sheet could still be changed, and a success closed whatever was on top, which may not be the sheet.
   Now nothing in it changes while it waits, and a success removes the sheet itself.
4. «مهمة جديدة» showed over «ما إلك صلاحية» when the owner closed «اليوم» while the day kept from before was on screen. Now it does not.
5. The empty card sent the person to a form under it that the phone does not have. It now points to the round button, and says only that
   the day is free when there is nowhere to add.

## After — one task (step 7b)

Left «ليل», right «تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`): the page as it opens, then at its end.

![one task, after: the glass head, the creator line, the capsules, «إكمال», the facts with their icons, the steps with their bar](review/after/task.png)
![one task at its end: the comments as bubbles beside their authors, the glass box to write one](review/after/task_comments.png)

The site's page on a phone (`src/components/task-detail.tsx`), in the Kotlin app's order (`TaskScreen.kt`), with the glass of the conversation
(`lib/src/work/ui/task_screen.dart`). Every key, route and write of the page is the one it had: only the look and the places changed.

- **The head** is the conversation's: no bar, the way back (a round glass button, «→» at the right), ONE glass pill with the task's key and
  the site's «في لوحة …», and «ذكّرني» when the site offers it. It floats over the page, outside it, as the conversation's does — the stretch of
  a pull past the end moves the page, never the head — and the page keeps a pinned room of the head's height at its top, so whatever the page
  brings into sight (a part it scrolls to, a field that takes the keyboard) stops below the head instead of behind it (`GlassHeadedPage`,
  `lib/src/theme/glass_page.dart`). With large letters the pill grows instead of cutting the board's line. A write on its way is a thin bar
  under the head that moves nothing. The page starts under the phone's clock, as «مهامي» does: nothing runs behind the clock.
- **Under the title**: «أنشأها سارة · 15 كانون الثاني 09:30», the site's line and its stamp (`fmtStamp`, the day and the 24-hour clock, the
  year only when it is not this one) on the phone's clock, from the `createdAt` the sheet already sends. With no time (an older site) it says
  who only; with no maker, the site's «انعملت …». Then the status, the priority and the day as words of their colour on solid `surface-2`
  capsules with a rim of the same colour: the Kotlin app's pills, measured at 5:1 or more in all eight themes (never on glass). A done task
  says it in the colour of done, and its past day is a plain day («11 كانون الأول»), as the site's page writes it: a done task is late for
  nothing.
- **«إكمال»** is the Kotlin app's round button across the page, 46 high: the accent with the tick while the task is open, quiet
  (`surface-2`) with the way back («إعادة فتح») once it is done. Its words keep the button's font (a bare style falls back to one with no Arabic).
- **The facts** are a list with their icons (D1: lists, not cards): the status, the priority, the day (with its cross), «لمين» with the
  people's pictures; the read-only note is a solid capsule in the warning colour. The sign at the end of a fact that opens a choice points
  where the reading goes, «‹» (Material's `chevron_right`, turned by the right-to-left page).
- **The steps** have the Kotlin app's bar of the accent and «1 من 2», round ticks, and a new step is one more row of the list — «+» where the
  ticks stand, then «أضف خطوة…» — never a second box like the comment one.
- **The comments** are bubbles of «the others» beside their author's picture, the name in the author's colour (the chat's), the words, and the
  day it was written. ⚠️ The day used to be read as a DUE day: a comment from three days ago said «متأخرة · …». 🔧 It is the stamp now, and a
  test holds it.
- **The comment box** is the conversation's composer: a glass pill and the round accent send button, at the bottom of the page and riding on the
  keyboard, for a person who may write (none for a person who may only read). The page ends above it. A sent comment is the first under the
  heading (the site sends the newest first): once the page has drawn it, the page goes to it, between the head and the box — the first comment
  of a task and a long one too — at once under «less motion».
- The independent review of this step was answered before the PR: the scroll after a sent comment stopped short of a first or a long comment
  (it ran before the page had drawn it); a done task's day said «متأخرة»; the head moved with the stretch past the end and the page jumped on
  every write; the step field's margin counted the head twice; the pill overflowed with large letters; the contrast test now measures all six
  category colours. Its last look at those fixes found one more: a task opened before it arrived drew its first frame under the head, then
  jumped; the page is now one headed page from its loading note on, so the head is measured before the task lands. Each has a test that failed
  before its fix. ⚠️ Noticed there, not fixed in this step: with large letters a row of the chat
  list overflows (seen at 1.6 while testing), and the conversation's header has the same fixed-height pill. 🔧 Their own step.
- Found on the way: the phone's word list wrote the site's hidden direction marks (the two isolates round the name in «أنشأها {name}») into
  the Dart file as they are, which the analyzer refuses. The generator now writes them as their escapes (`dartString`,
  `src/lib/i18n/flutter.ts`): the sentence the phone reads is the same, and a test holds it.

## After — projects, one project and one board (step 7c)

Left «ليل», right «تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`): «المشاريع», one project, its board.

![projects, after: the chat list's head, the inbox pinned on top, each project a row with its state as a capsule, the round «مشروع جديد»](review/after/projects.png)
![one project, after: the floating head, the state, the bar of its progress, the tabs in one glass strip, the boards as rows](review/after/project.png)
![one board, after: the floating head with «إضافة عمود», the lanes, the raised cards with the site's facts](review/after/board.png)

The site's pages on a phone (`src/app/(app)/projects/page.tsx`, `src/app/(app)/projects/[id]/page.tsx`, `src/components/board-view.tsx`),
with the glass of the chat list and of the task page (`lib/src/projects/ui/`). Every key, route and write of the three pages is the one they
had: the look and the places changed, and two things now follow the site — a card shows three labels at most, and a timeline with nothing
dated says so and still lists the tasks without a day.

- **«المشاريع»** has the chat list's head: the way back, the title with its space («المشاريع · المبيعات», the site's), and ONE glass pill
  with the filter and the search; the search opens as a glass field in the title's place — the way back stays before it — and its way out
  clears the words (`GlassSearchPill`, `lib/src/filters/glass_search.dart`, now shared with «مهامي»). The space's inbox is pinned on top, as on the site: its
  tray in the accent, what it is for (the site's `work.inbox.hint`), «مثبّت» and its count. Every project is a full-width row carrying the
  site's card (D1: lists, not cards): the name, its state as a capsule in the site's colour (active the accent, at risk the danger, on hold
  the warning, done the ok), what it is about, «المهام: 12 · لوحات المشروع: 2» with its day, «أنشأها سارة · 5 كانون الثاني 09:30», and «‹»
  at its end. Its mark is quiet, a grey folder on `surface-2`: the accent is the button's, the links' and the selection's (D1). «مشروع جديد» is the round
  accent glass button at the bottom end (56), as the chat list's «جديد», for whoever may create.
- **One project** has the task page's head (`GlassPageHead`, `lib/src/theme/glass_head.dart`, floating over the page with
  `GlassHeadedPage`): the way back and ONE pill with the project's name and its space. Under it: the state and the day as capsules, what it
  is about written out, the progress as a bar in the ok colour with «المفتوحة: 3 · المنجزة: 1 · 25%», and the three tabs in ONE glass strip,
  the boards' tab with its count. The boards are rows with a quiet mark and «‹»; «لوحة جديدة» is the last row of the list, never a button of
  its own; the timeline and the milestones the same way, a late milestone says so in a danger capsule and «معلم جديد» is the last row. The
  page is one headed page from its loading note on: a project that arrives late lands below the head on its first frame, and the stretch past
  the end moves the page, never the head.
- **One board** has the same head, with «إضافة عمود» as a round glass button. A lane is the site's: a rounded `surface-2` lane with its dot,
  its name (all the room up to «+», on two lines when it needs them), its count in the site's accent capsule and «+» at its end, ringed in the
  accent while a card is held over it. A card is the site's raised card: `surface-1` with the theme's one soft shadow (D1), the
  key, the pin, the priority dot, the title, three labels at most, who, the day in the day's colour (late the danger, today the warning), the
  comments, the steps and «أنشأها … · …»; its «⋯», the way to move it without dragging, is a finger's size (48). A fact longer than the card
  ends in «…» instead of running out of it.
- The sign at the end of a row that opens a page points where the reading goes, «‹» (`RowChevron`: Material's `chevron_right`, turned by the
  right-to-left page). The colours of the three pages keep their contrast in all eight themes: a test measures them.
- The independent review of the step found six things, all fixed with a test that failed before: a lane's name was cut at half the lane
  (it shared the free room with an empty gap); the «⋯» that moves a card had shrunk to 32×28; the search hid the way back; the rows had no «‹»;
  a lane's count was a grey number on a grey lane; and two changes had no test (three labels at most; the timeline with nothing dated).
  Its last look found one more, made by those fixes: on a phone 320–360 wide with the letters at 2, the timeline's «nothing dated» note
  spilled out of its fixed 120; a project's notes now grow with their words (at least their old height), with a test.
- ⚠️ The site orders the projects by the last change or by creation («الأحدث»); the phone keeps the door's order. 🔧 The door already takes
  `sort`: a small step of its own.
- ⚠️ The phone's project door does not say when a project was made, so one project's page has no «أنشأها» line (the list has it). 🔧 An
  optional field on that door: the owner's word, as every server change.

## After — «المزيد», the library, the notifications and my account (step 7d)

Left «ليل», right «تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`): «المزيد», the library, the notifications,
«حسابي» at its top and at its themes.

![«المزيد», after: the title on the line of the other places' titles, the person on the accent, every place a quiet row with «‹»](review/after/more_new.png)
![the library, after: the chat list's head with one glass pill, each file's quiet mark, the round «رفع ملف»](review/after/library.png)
![the notifications, after: the same head with «تحديد الكل كمقروء» in its pill, what is unread bold with the accent dot](review/after/notifications.png)
![«حسابي», after: the task page's floating head, the person at the top, «تغيير كلمة المرور»](review/after/account.png)
![«حسابي» at its themes, after: each theme a row with its colours and a mark on the current one, a warning with its fix in one note](review/after/account_themes.png)
![the library on a phone 320 wide, after the review: the title on two lines instead of «مكتبة مساحة…», the round buttons on its first line](review/after/library_narrow.png)

The notifications on a phone 320 wide at twice the letters, with one unread (three buttons in the pill), before and after the last look:

![the notifications at twice the letters on a phone 320 wide, before: «الإشعارا» on a line and «ت» alone under it](review/before/notifications_narrow.png)
![the same, after: «الإشعارات» whole on one line, drawn a little smaller, 6 points from the pill](review/after/notifications_narrow.png)

The site's pages on a phone (the menu of `src/components/shell/drawer.tsx`, the library, the notifications, the account) with the heads the
earlier steps made. Every key, route and write is the one the pages had.

- **«المزيد»** is a place of the bar, so it has no way back: its title stands on the line of the other places' titles («مهامي», «اليوم»)
  — the chat list's head with no pill (`GlassListHead`, `lib/src/theme/glass_head.dart`). On top, the person on the accent, as the site's
  phone menu: the initial on a faint disc of the accent's own text colour, the name, the @name left to right, the job in a capsule; a tap
  opens «حسابي». The disc and the capsule are fainter than the site's (`/20`, `/15`): at the site's, the words on them read 3.9:1 and
  4.4:1 in «سماء»; at a tenth they keep 4.5:1 in all eight themes. Every place is a quiet row: a grey icon, its name and «‹» (`RowChevron`);
  what is new in the bell is the accent count on its row (`CountBadge`); the lock; «تسجيل الخروج» last, in the danger colour, as the site's.
- **The library** has the chat list's head: the way back, the title, and ONE glass pill with the filter and the search. The search opens
  as a glass field in the title's place with the way back kept before it, and its way out clears the words — one piece now for «مهامي»,
  «المشاريع», the library and the notifications (`GlassListSearch`, `lib/src/filters/glass_search.dart`; «مهامي» and «المشاريع» moved onto
  it and onto `GlassListHead` with the same pixels, their goldens unchanged). Each file is a row with its kind's quiet mark (grey on a round
  `surface-2`); «رفع ملف» is the 56 accent glass button at the bottom end, and the last file ends above it.
- A warning and its fix are ONE note (`WarnFixNote`, `lib/src/work/ui/work_widgets.dart`): the warning colour's sign drawn beside the
  warning, a wrench beside the fix, on a faint tint of the warning colour — the library's Drive warning, «إخفاء آخر ظهوري» and
  «اطلع من كل الأجهزة». The site's words start with ⚠️ and 🔧; here the signs are drawn in the note's colours instead, so they follow the
  theme (`withoutSign` takes the written ones away; the words are the site's), and a screen reader says «تنبيه» and «الحل». The screenshots
  draw a written emoji as an empty box only because the tests have no emoji font; a phone falls back to its own (not checked on a real one).
- **The notifications** have the same head; the pill carries «تحديد الكل كمقروء» while something is unread, the filter and the search.
  What is unread is bold with the accent dot; what is read is quiet.
- **«حسابي»** has the task page's head floating over the page (`GlassPageHead` over `GlassHeadedPage`): the way back and ONE pill with
  «حسابي». Under it the person (the picture, or the initial on a disc of the accent's faint fill), the name, the @name left to right, the
  job and the e-mail; «تغيير كلمة المرور»; the themes as rows, each with a swatch of its colours and a mark on the current one; the sessions
  with their device's mark (the current one in the accent); «اطلع من كل الأجهزة» in the danger colour.
- The colours of the four pages keep their contrast in all eight themes: a test measures them (`test/more_contrast_test.dart`).
- ⚠️ The site's menu shows the person's rank in the capsule; the phone's `/api/me` does not send the rank, so the job stands there.
  🔧 An optional field on `/api/me`: the owner's word, as every server change (`docs/STATE.md`, «بيستنى أحمد»).
- The independent review found nothing high, one medium finding and seven low ones. Each finding in the code was answered with a test that
  failed before its fix; the sign-out test's assertion was tightened (it passes before as after: the screen did not change, the test now
  proves its name), and the claim about the boxes is a rewording. The
  medium one: the lists' title was cut on a narrow phone («مكتبة مساحة…» on a phone 320 wide at the usual letters, and from 1.3 on wider
  ones) where Material's bar had shown it whole. It now takes up to three lines with the round buttons on its first line (the search still
  opens without moving the way back), and grows with the letters only as far as Material's bar let its title (1.34) — measured with the
  real fonts on phones 320, 360 and 392 wide at 1 to 2 (`test/golden/head_fit_test.dart`; the narrow picture above). The low ones:
  - «المزيد», opened by the chat list's «⋮», had lost the way back Material's bar drew there; it has it again, and «⋮» now says «المزيد», not
    «الرئيسية».
  - «رفع ملف» stood in the page, and a toast covered it. It is in the page's floating place again, and the toast lifts it.
  - The button that dismisses a failed upload said «امسح البحث»; it now says «إزالة …».
  - The drawn ⚠️ and 🔧 said nothing to a screen reader; they say «تنبيه» and «الحل», and each line is read as one.
  - At twice the letters, the person's initial was cut by its disc, and a screen reader read it before the name. It now keeps its size, as a
    picture does, and is silent.
  - The job got at most half the line beside the @name. The two now take what they need, and the job goes under the @name when both do not fit.
  - The sign-out test now proves its name: nothing comes after «تسجيل الخروج».
  - The claim that the phone's font draws the signs as boxes was the screenshots' alone; it is reworded.

- The last look at those fixes found nothing high, one medium finding and four low ones, answered in a small pull request of their own after
  the step was merged. Each one in the code has a test that failed before its fix:
  - The medium one: a title of one word broke inside it — «الإشعارا» on a line and «ت» alone under it, beside the way back and a pill of three
    on a phone 320 wide from 1.3 up (the pictures above). A word wider than its line now draws the title a little smaller until it fits whole,
    and every word stands on one line (real fonts, phones 320, 360 and 392 wide, letters 1 to 2). A title that fills its room keeps 6 points
    from the pill.
  - The four places' titles stopped matching above 1.34: «مهامي» and «المزيد» stopped growing there, «الدردشة» and «اليوم» did not. All four
    now stop at the same limit, at one size on one line (real fonts, letters 1, 1.6 and 2).
  - «المزيد»'s way back was decided by the whole router: a dialog over the page and anything that drew the page again could leave a stray way
    back. It is decided as Material's bar decided it — a page under it in its own navigator — which also draws the page again when that changes.
  - The note above claimed that every finding had a test that failed before its fix; it is reworded.
  - «رفع ملف» came in growing and turning even when the phone asks for less motion; then it now comes in whole and at once (D1 §5).

  ⚠️ Noticed there, not fixed in this step: the bar at the bottom spills 7 px at twice the letters (its places' column, `glass_tabs.dart`),
  the avatars' letter (`ZkAvatar`) grows with the letters past its circle, and the filter's «filter on» note still writes ⚠️ and 🔧 as
  text. 🔧 Their own step.

- The last look at that pull request found nothing high and nothing medium, and two low findings, answered in another small pull request:
  - The title was measured word by word between its spaces, but the text engine breaks wherever its own rules allow. A space's name of
    hyphens drew «المشاريع» at 17.3 instead of 26 on a phone 320 wide; a name joined by no-break spaces still broke inside a word; with the
    phone's bold letters a long name was measured regular, drawn bold, and broke. The title is now measured on the spans it is drawn from,
    bold when the phone asks for it, by the engine's own widest unbreakable run; a space's name longer than the line is broken rather than
    drawing the title below three quarters of the size the person's letters give it (the last look at this answer found the floor fixed:
    at twice the letters the title fell to 19.5, under the 26 of the usual letters; it is now at least 26.1 there). Each of the five has a
    test that failed before (real fonts, the projects' head on a phone 320 wide).
  - The 6 points between the title and the pill take a second line on a phone 360 wide: «مكتبة مساحة العمل» needs 205.14 of its 206 points.
    It is meant: without them the title touches the glass and reads as cut (the reviewer's picture of the base showed it). GLASS.md says so,
    and a golden of the library at 360 pins it.

![a space's name of hyphens on a phone 320 wide, before: «المشاريع» drawn smaller for it](review/before/head_hyphens.png)
![the same, after: «المشاريع» at its size, the name broken at its hyphens](review/after/head_hyphens.png)
![a long name with the phone's bold letters at 1.3, before: «Internationalizatio» and «n» alone under it](review/before/head_bold.png)
![the same, after: the name whole](review/after/head_bold.png)
![the library on a phone 360 wide: the title on two lines, 6 points from the pill rather than touching it](review/after/library_360.png)

## After — the pages opened from «المزيد» (step 7e)

Left «ليل», right «تيليجرام نهاري». From the golden tests (`test/golden/rest_screens_test.dart`: twenty-six pages — every page of the step
but the calendar, whose month is today's — and one space of the chat list); eight of them here, each before and after.

![the approvals, before: Material's bar with its flat arrow, the three views written as their keys](review/before/rest_approvals.png)
![the approvals, after: the chat list's head, the three views in the site's words](review/after/rest_approvals.png)
![one approval, before: Material's bar](review/before/rest_approval.png)
![one approval, after: the way back and ONE pill with its title](review/after/rest_approval.png)
![the ideas, before: Material's bar and a square «new» button](review/before/rest_ideas.png)
![the ideas, after: the chat list's head and the round accent «إضافة فكرة» at the bottom end](review/after/rest_ideas.png)
![one customer, before: Material's bar with its menu](review/before/rest_customer.png)
![one customer, after: its name in the pill, «⋯» a round glass button, the round «فرصة جديدة»](review/after/rest_customer.png)
![one document, before: Material's bar with a tick and a bin](review/before/rest_document.png)
![one document, after: its title in the pill, «حفظ» quiet glass while nothing changed, «حذف» round glass](review/after/rest_document.png)
![one campaign, before: Material's bar](review/before/rest_campaign.png)
![one campaign, after: its name in the pill](review/after/rest_campaign.png)
![an article of the guide, before: Material's bar](review/before/rest_guide_article.png)
![an article of the guide, after: its title in the pill](review/after/rest_guide_article.png)
![a space of the chat list, before: Material's bar](review/before/rest_space.png)
![a space of the chat list, after: the chat list's head over its topics](review/after/rest_space.png)

- Every list opened from «المزيد» has the chat list's head in the place of Material's bar (`GlassHeadBar` holding `GlassListHead`): the way
  back in round glass and the title beside it — the calendar, the documents, the product sheets, the campaigns, the people, the spaces, the
  team's growth, the goals, the check-ins, the time, the guide, the production, the departments, the analytics, the requests, the watch, the
  approvals, the tickets, the ideas, the CRM, and one space of the chat list over its topics. Each page keeps its body, its refresh and its
  floating button; only the bar changes, and every key, route and door stays.
- One thing opened from a list has the task page's head (`GlassPageHead`): the way back and ONE pill with its name — one approval, one ticket
  (its number), one customer, one product sheet, one campaign, one article of the guide, one document. Its own buttons are round glass beside
  the pill: the customer's «⋯» opens the same edit and delete menu at its button; the document's «حفظ» is the accent only while it can be
  pressed — quiet glass while nothing changed and while a save is on its way; «حذف» is round glass. Its name keeps one line, cut with «…»
  when it is long, as Material's bar did; the page under it shows it whole.
- The page's name is heard as its name: the title of both heads is a heading that names the page, as Material's bar marked its title, so
  TalkBack says it when the page opens (`namesPage`; it also covers «مهامي», «المزيد», the library, the notifications, the projects and
  every other page with these heads).
- The phone's status bar follows the theme: its clock and battery dark over a light theme and light over a dark one (`statusBarOf`, at the
  app's root). Material's bar set them; without it nothing did, since the first glass screens.
- Every «new» button — «طلب موافقة», «إضافة فكرة», «عميل جديد», «فرصة جديدة», «مستند جديد» — is the round 56 accent glass button at the
  bottom end, as the chat list's and the library's, and comes in still when the phone asks for less motion (the CRM's too when it comes back
  from «الفرص»).
- At twice the letters on a phone 320 wide, every list's title and the space's name stay whole inside the head and the page starts under it;
  the name of one thing stays inside its pill (`test/rest_glass_test.dart`).
- Found on the way: the approvals' three views showed their keys («approvals.view.waiting»): their words were never sent to the app. They
  say «بانتظاري», «طلباتي» and «كل الطلبات» now (`src/lib/i18n/flutter.ts`, with a test).

⚠️ Noticed, not fixed in this step:
- At twice the letters on a phone 320 wide some pages' own rows spill: the approvals' chain row and empty note, the tickets' status row, a
  product sheet, the check-ins, the requests, the watch's failure note, the CRM, the topics of a space (`chat_row_tile.dart`), the
  calendar's note (`work_widgets.dart`). 🔧 Their own step; the head is measured on them, the page is not.
- The calendar has no golden: its month and its day are today's. 🔧 Its head is measured in the tests.
- The conversation's selection and search bars and the media viewer still use Material's bar. 🔧 They belong to the conversation: its own
  step. ✅ Step 7f (below).
- A word the app builds from a key at run time, as the approvals' views were, is checked by no test. 🔧 A test over every such family: its
  own step.
- A document saves its title without the spaces at its ends but keeps them in the field, so after saving «خطة جديدة » the page still says
  «في تعديلات لسا ما انحفظت» and «حفظ» stays the accent (`document_screen.dart`, since the documents were built). 🔧 Its own fix.
- `GlassSpec.fab` (56) stands beside four screens' own 56 (`ChatListMetrics.fab`, `TodayLook.fab`, `LibraryLook.upload`,
  `ProjectsLook.create`). 🔧 One constant, in their own step.

The independent review found nothing high, two medium findings and three low ones, each answered before the pull request:
- Medium: the test at twice the letters read the first paragraph of the head — the way back's arrow — not the title, so a title cut to one
  line passed. It reads the title by its words now (held to one line, seven pages fail it), and the space and the single things have their
  own tests at twice the letters.
- Medium: a screen reader no longer heard the page's name: Material's bar marked its title as a heading naming the page, the glass heads did
  not. Both heads do now (above); a test asks it of every page of the step (each failed before).
- Low: nothing set the status bar's icons any more (Material's bar did): on a light theme they could be white on white. They follow the
  theme now (above; a test in «تيليجرام نهاري» and «ليل», each failed before). ⚠️ Not seen on a real phone. 🔧 Ahmad's phone.
- Low: the docs said what the code does not: «twenty-six» pages (twenty lists with the calendar, seven single things, and the space), the
  «new» buttons' words, «أرشفة» for a button that says «حذف», two missing spills; and the document's «حفظ» stayed the accent while its save was
  on its way, which the rule of the step («a button that cannot be pressed is clear glass») forbids — it is quiet glass then now (a test
  that failed before). The CRM's button coming back from «الفرص» with less motion asked has its test.
- Low: «the title is whole» held for the lists, not for one thing opened from a list, whose name keeps one line with «…» as Material's bar
  did. Said so above.

## After — the conversation's selection, its search and the picture viewer (step 7f)

Left «ليل», right «تيليجرام نهاري». From the golden tests (`test/golden/screens_test.dart`: `conversation_select`, `conversation_search`,
`viewer`, `viewer_tall`), each before and after. The golden pictures draw no clock: the band at the top of the last pair is where the
phone puts it.

![two messages picked, before: Material's bar over the messages, delete in red, forward pointing back](review/before/conversation_select.png)
![two messages picked, after: the way out, the count and the three actions in glass, the messages under it](review/after/conversation_select.png)
![the conversation searched, before: Material's bar with a bare field](review/before/conversation_search.png)
![the conversation searched, after: the way out in round glass and the field in a glass pill, the hits under it](review/after/conversation_search.png)
![a picture opened, before: the bar's words and its cross straight on the picture's black](review/before/viewer.png)
![a picture opened, after: the way out and «1 من 2» in glass over it](review/after/viewer.png)
![a tall white picture (a phone's screenshot), before: Material's bar, its 60% scrim over the status bar and 56 points more](review/before/viewer_tall.png)
![the same, after: the way out in glass, and a band of the scrim only as tall as the status bar, under the phone's clock](review/after/viewer_tall.png)

- While messages are picked, the selection's head (`ConversationSelectionHead`) stands in the glass header's place and the messages pass
  under it, as under the header: the way out in round glass, how many are picked in ONE pill, and forward, copy and delete in one glass
  pill — the site's selection bar (`selection-bar.tsx`) in glass. Its icons are the glass's text colour: the danger colour does not keep
  3:1 on glass in five themes (2.02 to 2.98), and deleting still asks first, in the danger colour. Delete is quiet while nothing picked
  may be deleted (somebody else's message, for somebody who does not moderate).
- While the conversation is searched, the search's head (`ConversationSearchHead`): the way out in round glass (it closes the search; the
  conversation stays) and the field in a glass pill, as the lists' search, with the keyboard open at once. The pill is 44 high and grows
  with large letters, and the last hits end above the phone's own bar.
- The picture viewer has no bar over the picture: the way out in round glass, and «1 من 2» in a glass pill beside it when the message has
  more than one. Material's bar set the phone's clock and battery light and laid its 60% scrim under them and 56 points more. Without it
  they stay light (`statusBarOverPicture`), and a flat band of the scrim at the same 60% lies under them, exactly as tall as the status
  bar (`MediaViewer.statusScrim`): over the dark scrim it does not show; over a picture that reaches the top (a phone's screenshot, a picture
  zoomed in) it keeps the clock at 4.5:1 in all eight themes, white picture or black. They are the theme's own again once it closes.
- Each names the page as Material's bars did, so TalkBack says it (`namesPage`): the conversation's name, read with the line under it as one,
  without its picture's letter before it («س سارة»); how many are picked while picking; the picture's place in the viewer.
- «تحويل» in the message's menu is an arrow that turns with the reading direction (`Icons.forward_rounded`, as in the selection's head): it
  pointed back, toward the start of the line.
- Tests: `chat_menus_test.dart`, `chat_search_test.dart` and `chat_attachments_test.dart` ask for each head and its glass, the colours of the
  three actions, the page's name and the viewer's status bar in «تيليجرام نهاري»; `chat_screens_test.dart` the conversation's name. Against
  the step's base, the heads in glass, the conversation's name and the count heard as the page's name, and the forward arrow fail. The
  viewer's light clock and its page name do NOT: Material's bar already gave both, so that test guards what the step keeps without the bar,
  and it fails at the step's own first commit, which had lost them. The band, the search's pill and the last hits fail without their fixes
  (below).

### The independent review of step 7f, answered

1. (medium) Over a picture that reaches the top, the white clock had nothing under it: white on a white screenshot, where Material's bar had
   kept it at about 5.3:1. Now the band above (`viewer-status-scrim`), proven at 4.5:1 or more in all eight themes, and the `viewer_tall` pair.
2. The last hits could end under the phone's three-button bar: the list's own padding had dropped the system's inset. Now 16 plus the inset.
3. The docs called a `PillIcon` "the same 44 target" as a round button; it is 40 (the pill's 2 points around it take no tap). The docs say
   so now. ⚠️ Every pill's icons are 40 targets (the conversation's call buttons since step 2, the lists' filter and search, the selection's
   three actions), under the round buttons' 44. 🔧 Pills 48 high with 44 icons, on every screen with a pill, in a step of its own.
4. At twice the letters the search field did not fit its 44-high pill (it needs 56): the pill grows now, as the count's pill does.
5. The test of the viewer's place under the status bar compared against a status bar of 0, so it could not fail: it now has one of 24 (it
   fails with the head's `SafeArea` taken away). This section and the owner's line claimed a "before" the step's base never had (a dark
   clock); both now say what was there.
6. Found and left (not made worse here): the count is cut with «…» on a phone 320 wide from ×1.6 (one message) or ×2 (any count), as
   Material's bar's title was.
7. A blank line at the end of `conversation_header.dart`: gone.

⚠️ Noticed, not fixed in this step:
- The picture's letter (`ZkAvatar`) is silent in the conversation's head only: the chat list's rows, the search, the forward and new-chat
  sheets, a group's bubbles, the call screens and the task's comments still read it before the name beside it. 🔧 Silenced place by place
  in its own step.
- The icons in pills are 40 targets (point 3 above). 🔧 Their own step.
- From before this step, not made worse (the independent review): swiping back while searching leaves the conversation instead of closing
  the search; the message menu's row of reactions spills 12 points on a phone 320 wide; in a light theme the lock screen shown over the
  viewer keeps its light clock, as Material's bar did. 🔧 Each its own small fix.

## After — the floating things that are not glass: a menu, a dialog and the toast (step 7g)

Left «ليل», right «تيليجرام نهاري». From the golden test `test/golden/floating_screens_test.dart`: one file of the library — its menu, the
question before deleting it, and the toast after — each before and after.

![a file's menu, before: Material's, over the button that opened it, without an edge in «ليل»](review/before/floating_menu.png)
![a file's menu, after: under its button, surface-1 with the border, 12 round, «حذف» in the danger colour](review/after/floating_menu.png)
![the question before deleting, before: Material's, as narrow as its words, 28 round, without an edge](review/before/floating_dialog.png)
![the question before deleting, after: the whole width but 16 on each side, surface-1 with the muted ring, 12 round, the words quiet](review/after/floating_dialog.png)
![the toast, before: a bar along the bottom edge, «رفع ملف» pushed up above it](review/before/floating_toast.png)
![the toast, after: a floating pill in the site's colours, «رفع ملف» where it was](review/after/floating_toast.png)

- Every dialog of the app (fourteen, in eleven screens: the questions before deleting, «اطلع من كل الأجهزة», the forms of a customer and an
  opportunity, the conversation's three questions ...) is the site's (`src/components/ui/dialog.tsx`), from the theme alone (`dialogTheme`):
  - surface-1, 12 round, over the scrim at 60%;
  - its edge is the site's muted ring: the border alone is under 2:1 against surface-1, and the dimmed page would swallow the dialog's edge;
  - it takes the whole width but 16 on each side, up to the site's 448 on a wide screen. Material's was as narrow as its words (down to 280),
    28 round, on surface-2. Material's own pickers (a day, a range of days) keep their own size (`keepPickerSize`): a day 360 wide standing
    and 496 lying down, a range the whole screen;
  - the title is the site's h2: the headings face (Reem Kufi in «ليل», «نهار» and «إسلامي ملحمي», as on the site), 16, semibold, with the
    site's wider gap between its words (0.18em, as the door's title: Reem Kufi's own space runs a title's words together). The words are
    fg-muted at 14.
- Every menu that opens from a button — the four menu buttons (a file, a notification, an idea, a card of a board) and the customer's «⋯»
  — is the site's (`dropdown-menu.tsx`, `popupMenuTheme`):
  - surface-1, 12 round with the border, 4 around its lines;
  - a line is the site's `text-sm`: 14 on a line of 20, at the body's weight (Material 3 drew its own, 14 medium and spaced out);
  - it opens under the button that opened it, as the site's does. Material's covered the button: the dots stay in sight now, and the
    customer's round glass button opens its menu the same way (`showMenuAt`);
  - a line that deletes is in the danger colour, as the site's `tone="danger"` (`dangerMenuItem`): the file's, the notification's, the
    idea's and the customer's «حذف».
- The toast (every message after an action: `toast()` and the six that call Material directly) is the site's pill (`toast.tsx`,
  `snackBarTheme`):
  - 16 round and floating, 16 from the sides;
  - on a light theme the text colour with the page's colour on it, on a dark one surface-2 with the text colour (`toastOf`): 4.5:1 or more
    in all eight themes, 11.6:1 at the lowest today. A close «×», when a toast shows one, is the same ink (Material's was the page's
    surface: 1.2:1 on a dark theme's pill);
  - it floats above the round button that stands in its page's floating place (the library's «رفع ملف»), which stays where it was.
    Material's bar along the bottom pushed «رفع ملف» up above it; the test that held that push now holds the opposite
    (`test/more_glass_test.dart`).
- Why not glass: a dialog stands over the dimmed page, and a menu or a toast for a moment over whatever is there — a busy list, a picture.
  Their words are what is read, and glass over a busy page cannot promise 4.5:1. The site draws them solid; so does the app, with D1's one soft
  shadow. Every word in them keeps 4.5:1 and the dialog's ring 3:1 in all eight themes (`test/floating_test.dart`).

### The independent review of step 7g, answered

Nothing high, two medium findings, three low ones and five small ones. Each one in the code is answered with a test that failed before:
1. (medium) A menu's line was never drawn in the theme's words: Material 3 reads `labelTextStyle` only, so the lines stayed Material's
   (14 medium, spaced out) while a test held the `textStyle` nothing reads. Now `labelTextStyle` is the site's `text-sm` at the body's
   weight, and the test reads the line as it is drawn.
2. (medium) The site's 448 also reached Material's own pickers (a task's due day, a milestone's day, a task's later day, a list's days): a
   day's picker grew from 360 to 398 on a phone 430 wide and shrank from 496 to 448 lying down, and a list's range became a strip of 448
   on a wide screen. Now each picker is opened with `keepPickerSize`, Material's own rule: two tests measure a picker on its screen, and
   one holds every picker of the app to it.
3. (low) The dialog's title had no word gap: the site's h1-h3 add 0.18em (`globals.css`), as the app's door does. Now the same, and the
   two pictures of the dialog are drawn again (the change was under the 0.2% a picture may move, so the old ones still passed).
4. (low) The toast of «اليوم» covers more of «مهمة جديدة» than Material's bar did: said below (⚠️), and step 7h fixes it.
5. (low) "Every menu" also claimed the quick add's drop-down, which keeps Material's look: the text says what it covers now, and the
   drop-down is noticed below.
6. The small ones: the notes gave 11.6:1 and 6:1 as held by the test, which holds 4.5:1 (both are said now); a toast's close «×» was
   Material's colour, 1.2:1 on a dark theme's pill (now the toast's ink, drawn in a test); a repeated comment is gone; this text called
   Material's dialog tinted (it was surface-2). The menu's narrowest width and the toast's on a wide screen are noticed below.

⚠️ Noticed, not fixed in this step:
- The site's toast stands at the top of a phone, under its bar; the app's stays at the bottom, floating, where Material and Telegram put it
  on Android. 🔧 If Ahmad wants it at the top: one place (`toast()`), under each page's head, in a step of its own.
- ✅ Fixed by step 7h (the next section). On the four places of the bar a toast belonged to the bar's frame (`nav_shell.dart`), which did not
  know the place's round button: on «اليوم» after a tick, on a phone 392 wide, it covered 43 of the 56 points of «مهمة جديدة» (Material's
  bar covered 32).
- The site's toast has an icon by its kind (done, failed, for information) and a close button 44 wide, and can carry an action; `toast()`
  takes the words alone. 🔧 A kind on `toast()`, every call site saying which: a step of its own.
- The site's dialog has a footer with a line above it and a close «×» in its corner, and its delete button is the danger colour
  (`variant="danger"`); the app's dialogs keep Material's buttons, the accent for «حذف». 🔧 The dialogs' buttons, in a step of their own.
- The question before deleting a file of the library asks «حذف هذا الإصدار؟», and the toast after says «حُذف الملف»; the site deletes a file
  without asking (`files-view.tsx`). 🔧 The words are the site's: a decision for Ahmad, then one key.
- ✅ The comment that describes `materialThemeOf` sat above `statusBarOf` (since step 7e): moved in a change of its own,
  [#494](https://github.com/iahmed30004000-wq/zaki-workspace/pull/494).
- The quick add of «اليوم» picks its project in Material's drop-down (`DropdownButton`): the canvas colour, square corners, and it opens
  over its button. 🔧 Its colour and corners (`dropdownColor`, `borderRadius`), in a step of its own.
- The site's menu is at least 192 wide (`min-w-[12rem]`); the app's keeps Material's 112. 🔧 A width on each menu button (`constraints:`),
  in a step of its own.
- On a wide screen the toast takes the whole width but 32 (968 on 1000); the site's stops at 384, and at 448 from a tablet up. 🔧 A width for
  wide screens, in a step of its own.

## After — the toast on the four places of the bar (step 7h)

Left «ليل», right «تيليجرام نهاري». From the golden test `test/golden/floating_screens_test.dart`, before and after: «اليوم» just after a
tick, then «اليوم» back from a task opened from it that said something (the review's second finding; «before» is the step as reviewed,
and main drew it the same).

![«اليوم» after a tick, before: the toast covers «مهمة جديدة», a sliver of it above the toast](review/before/today_toast.png)
![«اليوم» after a tick, after: the toast floats above «مهمة جديدة», which stays where it was](review/after/today_toast.png)

![«اليوم» back from a task that said something, before: that toast covers «مهمة جديدة»](review/before/today_toast_back.png)
![«اليوم» back from a task that said something, after: that toast floats above «مهمة جديدة» too](review/after/today_toast_back.png)

- On the four places of the bar («الدردشة», «اليوم», «مهامي», «المزيد») a toast floats above the place's round button and above the bar,
  never over them, as the library's floats above «رفع ملف»; the button stays where it was.
  - Material floats a toast above the floating place and the bar of the Scaffold that shows it. On the four places that is the bar's
    frame (`nav_shell.dart`), which held the bar but not the place's button: the button lay in the page, under the frame's toast.
  - Now the round button of the place on screen («جديد» of the chat list, `NewChatButton`; «مهمة جديدة» of «اليوم», `TodayNewTaskButton`,
    by the day's own rule `todayQuickAdd`) stands in the frame's floating place: 16 from the end and 16 above the bar, as before. The app
    keeps ONE messenger, so every toast of the places floats there: the place's own, and the one a page over the places (a task, a
    conversation, «المزيد» opened from the list) sent before the person came back. One toast at a time, and on the places the newest:
    every word of the places goes through `toast()` (or `toastTo()`, with the messenger taken before an await), which takes the one on
    screen away first. A conversation's own words still wait their turn (noticed below).
  - When the person changes place, Material lets one button go in 200 ms, then grows the other in 200 ms (both at once when the phone asks
    for less motion, `floatingMotion`); a toast on screen stays in the frame, and drops to the bar once a button has gone.
  - While a popup of the places is open the button steps aside with the bar, its room kept, so nothing behind moves.
  - When the room above the button cannot hold a toast of two lines at the person's text size (`roomForPlaceButton`, `toastRoom`: a phone
    lying down, the keyboard up), the button leaves the floating place and the toast stands above the keyboard, on screen; it comes back
    with the keyboard down. It is kept alive meanwhile (`Offstage`), so what it opened still finishes and says so, and it takes no focus
    (`ExcludeFocus`). When the day stops offering the quick add while its sheet is open, «مهمة جديدة» goes, and the word of where the task
    landed still comes: the button took the app's messenger before the sheet opened.
- Measured on a phone 392 wide, «اليوم» after a tick: the toast from 655 to 704 and the button from 714 to 770, as before; the bar from
  786. On «مهامي» and «المزيد», which have no round button, the toast ends at 776, above the bar. With the keyboard up on a phone standing,
  «جديد» stands 16 above it, as before. On a phone lying down with a cutout or the phone's keys on the left, the button stands 16 from
  them (64 with 48), as Material's floating place does; it stood 16 from the glass, under them.
- When «مهمة جديدة» appears after the page has opened (once «اليوم» has arrived), it comes in as the library's «رفع ملف» does: in 200 ms,
  and at once when the phone asks for less motion.

### The independent review of step 7h, answered

Nothing high, two medium findings, three low ones and three small ones. The step's first answer gave the places a messenger of their own
and handed them the bar's room as `viewPadding`; the review found what a second messenger costs, so the answer changed: the round button
moved into the bar's frame instead (above), and the app keeps one messenger. Each of the five findings (1 to 5) has a test in
`test/toast_room_test.dart` that fails on the reviewed code and passes now, and a new picture shows the second. Of the small ones, the
cutout's test fails on main (16 where 64 is right) and passes on the reviewed code too; the others are answered in words.
1. (medium) Two toasts at once: a toast a page over a place sent (the app's messenger) stood in the frame while the place's own (its
   messenger) stood in the page, the old one over the new on «مهامي» and «المزيد». One messenger: the newest replaces the one on screen.
2. (medium) A toast a page over a place sent floated, once the person was back, over the place's round button, while this text said
   "never over them" and the owner's line had dropped its ⚠️. Now that toast floats above the button too (the frame holds both), and the
   owner's line says what is left: ⚠️ a toast floats over the row above the button for its four seconds; 🔧 a swipe down takes it away (a
   test swipes it).
3. (low) A toast a place sent while a page covered the places waited, frozen, for the person to come back (Material runs a messenger's
   clock only while its page is on top). The app's messenger stands above every page: the toast is said at once, on the page the person is
   on, and goes in its four seconds.
4. (low) «المزيد»'s lock took the places' messenger before the phone's question and could answer into a dead one (a debug assertion, the
   word lost). The app's messenger lives as long as the app.
5. (low) On a phone lying down with the keyboard up the toast went above «جديد» and off the top of the screen (Material: "Floating
   SnackBar presented off screen"). The button now leaves the floating place when the room above it cannot hold a toast of two lines at the
   person's text size; `toastRoom` is held to what Material draws, at one line and two, at the normal and the double text size.
6. The small ones: the button moved off a cutout or the phone's keys on the side (16 from them, said above, and a test holds it). When the
   person changes place a toast no longer slides with the page: it stays in the frame (above). Two of the step's tests (the two places
   without a button, and the keyboard on a phone standing) pass on main too: they hold what was, and are said to; the test that guarded
   `viewPadding` is gone with the second messenger.

### The last look at step 7h, answered

Nothing high and nothing medium; two low findings and five small ones. Each fix has a test that fails before it, by assertion.
1. (low) «مهمة جديدة» lost its word when the day stopped offering the quick add while its sheet was open: the button left, and its
   context with it; on main the day itself said it. The button now takes the app's messenger before the sheet opens (`toastTo` in
   `work_widgets.dart`), and the word of where the task landed comes.
2. (low) "One toast at a time, the newest" said more than the code did: the chat list's two refusals (a private chat that cannot be made,
   a pin refused) and «المزيد»'s lock showed their word through Material directly, so it waited up to four seconds behind the one on
   screen. They go through `toast()` / `toastTo()` now and replace it at once; a test each. A conversation's own words still wait their
   turn, as on main (noticed below), and the text says so.
3. (small) A round button out of the floating place could still take focus: a keyboard or a switch moving through the chat list's search
   landed on the hidden «جديد» at the eleventh step. `ExcludeFocus` while it has no room.
4. (small) The text: the small findings' tests are said as they are (above), the change of place as 200 ms out and then 200 ms in, and the
   7 points of overflow at double text size as the bar's four places, where they are.
5. (small) Three small ones are noticed, not fixed (below): the frame rebuilds more often, the button of a place being left still takes a
   tap for its 200 ms, and a toast of three lines at double text size can still go off the top in a narrow band.

A short second look at this answer found the fixes right and nothing broken, and two small ones: the owner's line said "the newest" for
every toast, so it keeps a ⚠️ for a conversation's own words now, with its 🔧; and a toast over a conversation's composer, the same before
this step, is noticed below.

⚠️ Noticed, not fixed in this step:
- A toast sent from inside a sheet or a dialog over the whole app (the root navigator) is drawn by the frame, under that sheet. None of the
  places' own sheets does today. 🔧 Such a sheet hands its toast to the page that opened it, as the quick add does.
- «رسالة جديدة» on a phone lying down with the keyboard up overflows by 60: its column does not scroll (the same on main). 🔧 A scroll in the
  sheet, as the quick add has.
- At double text size the chat list's row overflows by 23 (`chat_row_tile.dart`) and the bar's four places by 7 each (`_BarTab`,
  `glass_tabs.dart`), the same on main (seen by the review). 🔧 Their heights from the text size, in a step of their own.
- A conversation's own words (`conversation_screen.dart`, `composer.dart`, the forward sheet) still show through Material directly: one
  waits up to four seconds behind a toast on screen, as on main, and may follow the person back to the list. The owner's line says so.
  🔧 Through `toast()`, in a step of its own.
- On a conversation a toast floats over the composer for its four seconds, the conversation's own and a late one from the list or the
  lock: the composer stands in the page's body, under Material's floating place. The same before this step. 🔧 The composer as the page's
  bottom bar, so the toast floats above it, in a step of its own.
- The round button of a place the person leaves still takes a tap for the 200 ms Material takes to let it go (Material's floating place
  does so in every app): a tap there opens «مهمة جديدة» or «رسالة جديدة» over the next place. On main it took none. 🔧 A button
  whose place is gone ignores taps, in a step of its own.
- At double text size, on a phone lying down with a keyboard of 119 to 137 points, a toast of three lines still goes off the top of the
  screen: the rule keeps room for two. 🔧 Room for three lines at a large text size.
- The frame now builds again with every frame of the keyboard and every answer of the day, the bar with it; nothing on screen shows it.
  🔧 The room rule in a small widget of its own, and a quick add that compares equal.

## After — the toast on the conversation page (step 7i)

**What was wrong.** Material floats a page's toast at the foot of the page's BODY, and the composer stood in the body (the `Column` of the
conversation), so every toast of the page covered it; «للأحدث» stood in the body too. The words were said through `showSnackBar` directly
(the page's 22, the composer's own), so a second word waited up to four seconds behind the first.

**What it is now.**
- The words go through `toast()` of `work/ui/work_widgets.dart`, as the places since 7h: the newest replaces the one on screen.
- The composer (or the «لا تقدر تكتب» bar) is the page's own foot (`bottomNavigationBar`), lifted by the keyboard (`viewInsets`), so the
  body ends above it and the toast floats above it. The wallpaper moved behind the whole `Scaffold` (its background transparent), so the
  composer still floats on it and the tile starts at the same top: every golden of the conversation is unchanged, pixel for pixel.
- «للأحدث» is the page's round button, under ONE key that never changes (the button, or nothing), no animation, at a place of its own
  (`_AboveComposer`: 12 from the end, 12 above the composer — measured on `main` first: 12, 682 to 56, 726 on a 400 x 800 phone). Material
  floats a toast above it only while it shows.

**The tests** (`test/conversation_toast_test.dart`, six; each of the first four fails on `main`): the toast above the composer, which does not
move; the same with the keyboard up; «للأحدث» where it stood, and the toast above it and the composer; it comes and goes without moving the
composer; a newer word replaces the older (the composer's own «اضغط مطوّلاً» included); a home indicator under the keyboard. The independent review: no blocker; its should-fix (the page rebuilt on every keyboard frame) is answered by `_KeyboardLift`, which reads the inset alone. The whole suite: 1041 passed.

⚠️ Also noticed: the composer's picker toasts after an `await` without a `mounted` check (as before this step). 🔧 `toastTo` with a messenger taken before the await, own small step.

⚠️ **Noticed, not fixed.** The forward sheet's «chatfwd.max» is still drawn by the page UNDER the sheet, which covers most of the screen:
nobody sees it (the same on `main`). 🔧 Said inside the sheet, in its own small step. A phone lying down with the keyboard up leaves no room
above the composer for a toast of two lines (the places have `roomForPlaceButton` for it). 🔧 The same guard here, in its own step.
Before and after pictures: not taken in this step (the layout is the same by its goldens); ⚠️ مش مفحوص على جوال حقيقي.
## After — the bottom sheets (step 7j)

Left before, right after («ليل»): the quick add «مهمة جديدة» over «اليوم» (`test/golden/screens_test.dart`).

![the quick add sheet, before: Material's, 28 round, the page dimmed with black at 54%, no edge](review/before/sheet_quick_add.png)
![the quick add sheet, after: surface-1 with the muted ring, 16 round on top, the page dimmed at 60% with the theme's scrim, the grip in the muted ink](review/after/sheet_quick_add.png)

- Every bottom sheet of the app (fifteen calls in twelve files: the message menu, the forward sheet, «رسالة جديدة», the calls, the chat list's
  menus, the file's versions, the attach sheet, the filters, the task sheets, the quick add, the approvers, the departments) is the site's sheet on a phone
  (`src/components/ui/sheet.tsx`), from the theme alone (`bottomSheetTheme`): solid surface-1, 16 round on top (`rounded-t-2xl`) with the muted
  ring, one soft shadow, the page behind dimmed with the theme's own scrim at the site's 60% (Material's was black at 54%), the app's grip in the muted ink
  (the three small menus — the file's versions, two of the chat list's — have none, as before). No sheet's own code changed.
- Why solid and not glass: the same as 7g. A sheet is read, not looked through; glass over a busy list cannot promise 4.5:1.
- Tests: `test/floating_test.dart` — the theme of every one of the eight, and a sheet drawn for real in two themes (colour, shape, ring, scrim,
  full width, pinned to the bottom). The only goldens that moved are the two of the quick add, for the reasons above.

⚠️ **Noticed, not fixed.** The site's sheet is at most 85% of the screen high; Material's modal sheet that is `isScrollControlled` may be the
whole screen. 🔧 `constraints` need the screen's height, which a theme does not have: a small wrapper in the one place that opens sheets, in
its own step. On a wide screen the site makes a side panel; the app keeps Material's centred sheet of at most 640. مش مفحوص على جوال حقيقي.

## After — the sheets' two limits (step 7k)

The site's sheet (`sheet.tsx`) is a bottom sheet of at most 85% of the screen on a phone and, from 768 wide, a panel of 28rem from the end edge. Step 7j drew
its look; this step gives it its two limits, from ONE door: `showZkSheet` (`lib/src/theme/sheets.dart`), which the fifteen sheets of the app now open through
(the same words as `showModalBottomSheet`).

- **Under 768 wide:** a bottom sheet capped at 85% of the height (a ceiling: a short sheet stays as high as its words), at most 640 wide as Material's own.
  The page shows above it, whatever the sheet holds — the scroll-controlled ones (new chat, forward, the filters, the message menu, the quick add) could
  reach the status bar before.
- **From 768 wide** (a tablet, a folded phone, or a phone lying down): a panel 448 wide from the END edge (the left in Arabic), the whole height, solid
  surface-1 with the muted ring on its start side and 16 round there, coming in from the edge (instantly with less motion asked for), the scrim at 60%, the
  keyboard lifting what is in it. It hands back what it pops with and a tap on the page closes it with null.
- The keyboard: the sheets that hold a field (new chat, forward, the quick add) pad themselves by the keyboard inside the sheet, so the cap is 85% of the
  height PLUS the keyboard (less the grip's 48): what the person sees above the keyboard stays the 85%. In the panel the sheet's own padding is the only lift.
- Tests: `test/sheets_test.dart` (nine; the source test fails on a new `showModalBottomSheet` outside the helper; the keyboard tests fail on a fixed cap and
  on a panel that pads twice). The independent review's two blockers (the cap measured without the keyboard; the lift doubled in the panel) are answered
  by them. The whole suite: 1054 passed.

⚠️ **Noticed, not fixed.** A phone lying down (850 wide) now gets the panel, as the site's `md` does; a form in it has little height above the keyboard.
🔧 Judged on a real phone. The sheets' own drag-to-close does not exist in the panel (as the site: «لا سحب»; a tap on the page or the system's back).
## After — the composer's toast after an `await` (step 7m)

The picker (gallery, camera, video, files) and the microphone answer after the person may have left the conversation; a refused file then asked the toast of a
page that was gone (`ScaffoldMessenger.of` on a deactivated page: an error, noticed in 7i). A refusal of a file the person just chose is now said through the
messenger taken before the picker opened (the policy of 7h), so it is still said, once, on the page he is on; the composer's other words (the microphone's) say
nothing when the page is gone. `test/chat_attachments_test.dart` › «the person leaves the conversation while the picker is open…» fails before («the State no
longer has a context») and asserts the word is said once. The independent review's should-fixes are answered.
مش مفحوص على جوال حقيقي.
## After — the forward sheet says «الحد الأقصى» inside itself (step 7l)

The tenth place taken and an eleventh tried: the word was a toast of the page, which stands UNDER the forward sheet (it covers most of the screen), so nobody
saw it (noticed in 7i). It is now the first line of the sheet's send bar, 14 semibold (a live region, so a screen reader says it as the toast used to be said),
that goes the moment a pick is taken back or another is made.
`test/chat_menus_test.dart` › «at most ten places…» now asserts the word is inside the sheet, no toast stands, and it goes when a pick is taken back (it fails
on the toast). مش مفحوص على جوال حقيقي.
## After — back while searching closes the search (step 7n)

Noticed in 7f: swiping back while the conversation's search is open left the conversation instead of closing the search (the selection already closed first).
Back now closes what the person opened over the conversation — the picked messages, then the search — and only then leaves. `test/chat_search_test.dart` ›
«back while searching closes the search and stays in the conversation» fails before (the composer was gone: the person had left). ⚠️ Noticed, not fixed: the chat LIST's own search has the same habit (back leaves the list
instead of closing the search). 🔧 Its own small step. مش مفحوص على جوال حقيقي.
## After — «رسالة جديدة» scrolls when it is tight (step 7o)

Noticed in 7h: on a phone lying down with the keyboard up the sheet overflowed (by 67 in the test at 640 x 360): its column did not scroll. With room (the
sheet 420 high or more) it is as before; under it the whole sheet scrolls, the people's list at a height of its own (240), so the form is never squeezed and the
«إنشاء» button is reachable above the keyboard. The three parts (the form, the list, the button) keep a GlobalKey each, so when the keyboard turns the column into
a scroll while a field is being typed in, the field is the same field: its text and focus stay (the independent review's blocker; a second test fails without it). `test/chat_list_menu_test.dart` › «مجموعة جديدة on a phone lying down…» fails before («RenderFlex overflowed by 67
pixels»). مش مفحوص على جوال حقيقي.
## After — the message menu's reactions fit a narrow phone (step 7p)

Noticed in 7f: on a phone 320 wide the six reactions and «+» spilled 12 points (7 x 44 + the 24 around them). They now share the width: 44 each where there is
room, 42 on a 320 phone, never under a 40 target (seven at 40 need 280 wide: no supported phone is narrower); the emoji grows and shrinks with its circle. `test/chat_menus_test.dart` › «on a phone 320 wide the six reactions
and «+» fit the row…» fails before («RenderFlex overflowed by 12 pixels on the right»). مش مفحوص على جوال حقيقي.

## After — the bottom bar as the site draws it (step 8a)

The owner's word of 15/12: «بدي التطبيق متل نسخة الجوال من الموقع». The site at 390 is the reference; the first row of the table above (6.1) is done:

- **The six places of the site, in its order** (`PLACES_V1`, `src/lib/nav/places.ts`): اليوم · الدردشة · الشغل · المكتبة · نتفرّج سوا · الإدارة, the first on the right. «الشغل» is «مهامي», «المكتبة» the library, «نتفرّج سوا» the watch page, «الإدارة» the list of everything else (the app's «المزيد» page, until each place has its tabs). The library and the watch page are places of the bar now (their way back is shown only when something is under them).
- **The bar's own look**, from `bottom-nav.tsx`: flat, the width of the screen, `surface-1` with a hairline over it, no corner and no gap, 56 per place; the icon in a 48×28 pill (the accent at 15% with the accent on the icon when chosen), the name 12 under it (semibold, in the text colour, when chosen); the count on the pill's top end corner. The icons are Material's nearest outlined ones to lucide's house, message-circle, list-checks, library, clapperboard and building-2. The names are the site's own words (`nav.place.*`, added to the generator's list).
- **«رفع ملف»** moved from the library's page to the bar frame's floating place (as «جديد» on the chat and «مهمة جديدة» on «اليوم»), so a toast floats above it and the bar never covers it.
- Before / after: `review/before/bar8a_*.png` · `review/after/bar8a_*.png` (today, chat list, my tasks, more; the library after).
- ⚠️ Not done in this step, on purpose: the landing is still the chat list (the site opens on «اليوم»); the places' own tab strips (the site's «الشغل» has «مهامي · المشاريع · …»); the floating «واحد متصل» line. 🔧 They are the next rows of the table. مش مفحوص على جوال حقيقي.
- Noticed, not fixed (the independent review): the bar always draws all six places, while the site's bar drops a place the person has no right to or whose feature is off (`requires` / `feature` in `PLACES_V1`) — 🔧 the screens say «مقفل» meanwhile; to follow with the rights the app already reads. The name of a place shrinks to fit its cell (never cut with dots) at the largest letters the bar allows (1.5 times); a test holds it at 360 wide.

![before](review/before/bar8a_today.png) ![after](review/after/bar8a_today.png)

## After — the top bar as the site draws it (step 8b)

The second row of the order of 15/12 (6.2): the bar over every place is the site's phone bar (`src/components/shell/top-bar.tsx`).

- **The bar**: the mark (to «اليوم»), the space's name (dropped under 380 wide, as the site drops it), «ليل / نهار» (saves the other theme for the person through the account's own door and the phone follows at once), «؟» (the guide), the bell with how many are unread, the gold «جديد», the person's avatar (to the account) — 44 targets, 6 above and below — and «وين بدك تروح؟» on a line of its own under them, a hairline at the foot. It stands over «اليوم» · الدردشة · الشغل · المكتبة · نتفرّج سوا · الإدارة; a page over the places (a conversation, a task, the account) covers it, as on the site. While the keyboard is up the bar steps out of the way.
- **«جديد»** is a sheet of what the app has a place for, in the site's order (مهمة · مشروع · ملف · مستند · رسالة · نتفرّج سوا): «مهمة» only while the day offers the quick add, «رسالة» opens the new-chat sheet, the others open their place. ⚠️ Like the site's, it is discoverability only: each form is refused by the server on its own.
- **«وين بدك تروح؟»** lists the places and the pages of «المزيد» by name; from two letters it asks the site's own search (`GET /api/search`) and lists what comes back (tasks, projects, boards, topics, messages, documents, ideas, tickets, customers, files — each only if the person could open it, decided on the site).
- **The app opens on «اليوم»**, the site's first place (it opened on the chat list).
- Before / after: `review/before/top8b_*.png` · `review/after/top8b_*.png` (today, chat list, my tasks; before = after step 8a).
- ⚠️ Not done in this step, on purpose: the bar still draws all six places for everybody — the site drops a place the person lacks the right to or whose feature is off, and no door the app already reads says which, so the screen says «مقفل» meanwhile (a new door waits for Ahmad); the search does not offer people (the site's list opens no page for a person). 🔧 مش مفحوص على جوال حقيقي.

![before](review/before/top8b_today.png) ![after](review/after/top8b_today.png)

## After — the conversation's messages as the site draws them (step 8c)

The third row of the order of 15/12 (6.3, first half): the bubbles and the ground of a conversation are the site's phone look (`src/components/chat/message/message-item.tsx`, the grouped look the site opens with).

- **The bubble**: 16 round with the corner nearest the speaker 6, a hairline all round, 12 across and 8 down inside, the words 14 on 1.6, the time 12 inside it; at most 85% of the row. Mine is the accent's tenth over the surface with an accent hairline; the other person's is the surface with the border colour. Both read as the ordinary ink, in all eight themes (4.5:1, tested).
- **Which side**: the other person's messages start at the inline start (the right in Arabic), mine at the end (the left) — as the site draws them; before they were the other way round (the old Telegram-like side). The name of the other person in a group sits over the first of a run (12, semi-bold, muted), the picture (28) beside the last of the run.
- **The ground** is the plain surface — no wallpaper pattern. The voice's play button is the accent in both.
- Before / after: `review/before/conv8c_*.png` · `review/after/conv8c_*.png` (the conversation, the selection head; before = after step 8b).
- ⚠️ Not done in this step, on purpose: the header is still the floating glass head and the composer the glass pill — the flat header with a hairline and the site's composer are the next small request (8d). 🔧 مش مفحوص على جوال حقيقي.

![before](review/before/conv8c_chat.png) ![after](review/after/conv8c_chat.png)

## After — the conversation's header and composer as the site draws them (step 8d)

The third row of the order of 15/12 (6.3, second half): the head and the foot of a conversation are the site's phone ones (`conversation-header.tsx`, `chat-composer.tsx`), flat on the page's surface — no more floating glass.

- **The header**: a strip of the page's surface with a hairline under it: the way back «→» at the start, the name (the topic's emoji before it) with the last seen or the number of people under it — a tap opens the details where the app has them —, the video and the voice call (plain outline icons), and «⋮» whose menu holds the search (the site's phone menu; the app has no board or settings to put there). While messages are picked, or the chat is searched, the same strip carries the selection's head or the search's field (a bordered box, 16 round). The pinned bar and the notes stand under the strip. The round picture of the person no longer stands in the header (the site's has none).
- **The composer**: a hairline over it on the page's surface; «+» in a bordered circle at the start (the attach sheet), the field (bordered, 16 round, 44 high and growing) and the accent circle at the end — the mic, or send, or ✓ while editing; the danger colour while a recording is about to be thrown away. The emoji panel the site's field has not stays, as a small icon at the field's end (a feature is marked, not removed). The context line (reply, edit) and the tray of files are flat plates.
- **The words**: «المزيد» (`chatc.more`) added to the generated keys; no sentence written by hand.
- Before / after: `review/before/conv8d_*.png` · `review/after/conv8d_*.png` (the conversation, the picked messages, the search; before = after step 8c).
- ⚠️ Not done in this step, on purpose: the site's «⋮» also holds the board and the topic settings, the sound switch and «لخّصلي» sit in its header, and the «+» menu holds the poll and «/» commands — the app has no place for them yet, so the menu has only the search. The date pills and system lines were not touched. 🔧 مش مفحوص على جوال حقيقي.

![before](review/before/conv8d_chat.png) ![after](review/after/conv8d_chat.png)

## After — the bar leaves out a place the site does not offer (step 9a)

From the order of 15/12 (a server door is allowed now): `GET /api/me/places` (`src/server/services/places-app.ts`) hands the phone the site's own map for the person — the same `buildNav` over the same `navSubjectOf` as the (app) layout — as keys and addresses. The bar (`visibleNavPlaces`) draws only the places in it: no right to one, or the company switched its feature off, and it is not there, as on the site. «المزيد» (the app's own list) is always drawn. With no answer (an older server, the line down, not read yet) all six are drawn, so a failure never takes a place away. This closes the «مقفل» note of 8a/8b. ⚠️ Discoverability only: every page and route still refuses for itself. 🔧 مش مفحوص على جوال حقيقي.

## Order of the fixes

1. ✅ The review, the screenshot harness, the glass system (with its contrast proof in every theme), the mock screens, and the chat list's
   wandering times.
2. ✅ The conversation: the glass header (back «→», picture, name, last seen, video and call), the composer pill with the mic always there,
   ONE jump button above the composer, the folded call lines, the reply colour on my bubble, the wallpaper; every back arrow «→».
   Then, from the owner's phone (13/12): a voice message says why it cannot be heard, and every note's wave has its shape.
3. ✅ The chat list and the bar at the bottom in glass; the selection colour back to the accent everywhere. Brought before the calls: the owner
   asked for the look first, and the calls need two real phones to measure.
4. ✅ The call screen on the existing doors with the LiveKit package (F5a), and its foreground service. No new server door.
5. ✅ The ring (F5b): the site's live line (`/api/rt`) while the app is open, and the ringing screen with «ردّ» and «رفض». No new server door.
6. ✅ Sign-in and the onboarding on the site's door: the logo, the stars, the form on glass. Then the owner's approved logo everywhere, with
   the app's adaptive launcher icon and its launch screen (its own pull request, the section after step 6).
7. The work screens, one pull request each, each with its before and after pictures:
   - 7a. ✅ «اليوم» and «مهامي»; the sheets over the whole app; the independent review answered (the section above).
   - 7b. ✅ One task: the glass head pinned at the top, the capsules, «إكمال», the comments as bubbles, the glass comment box (the section above).
   - 7c. ✅ The projects, a project and its board: the chat list's head, the floating head of the task page, rows not cards, the raised
     cards of the board (the section above).
   - 7d. ✅ «المزيد», the library, the notifications and the account: the chat list's head on the lists, the person on the accent, the
     task page's head on the account, a warning and its fix in one note (the section above).
   - 7e. ✅ The pages opened from «المزيد» that still had Material's bar (twenty-seven, and one space of the chat list): the chat list's head on
     the lists, the task page's head on one thing opened from a list, the round accent «new» buttons (the section above).
   - 7f. ✅ The conversation's selection, its search and the picture viewer: their heads in glass in the header's place, nothing of
     Material's bar left in the chat; the page's name heard; the status bar light over a picture (the section above).
   - 7g. ✅ The floating things that are not glass, as the site draws them: every dialog, every menu (under its button, «حذف» in the danger
     colour) and the toast (a floating pill that leaves the page's button where it was); the independent review answered (the section above).
   - 7h. ✅ The toast on the four places of the bar: above their round button and above the bar, never over them, whichever page said it;
     one toast at a time, the places' own words in place of the one on screen; the independent review and its last look answered (the
     sections above).
   - 7i. ✅ The toast on the conversation page: above the composer and above «للأحدث», one at a time (the section above).
   - 7j. ✅ The bottom sheets as the site draws them: solid surface-1, 16 round on top with the ring, the page dimmed at 60% (the section above).
   - 7k. ✅ The sheets' limits: 85% of the height on a phone, a 448 side panel from 768 wide, one door for all fifteen (the section above).
   - 7l. ✅ The forward sheet says «الحد الأقصى» inside itself (the section above).
   - 7m. ✅ The composer's toast after an `await` says nothing when the page is gone (the section above).
   - 7n. ✅ Back while searching closes the search first (the section above).
   - 7o. ✅ «رسالة جديدة» scrolls when it is tight (the section above).
   - 7p. ✅ The message menu's reactions fit a phone 320 wide (the section above).
   - 8a. ✅ The bottom bar as the site draws it: six places, flat, the same icons and words (the section above).
   - 8b. ✅ The top bar as the site draws it, «جديد», the search, and the app opening on «اليوم» (the section above).
   - 8c. ✅ The conversation's bubbles and ground as the site draws them (the section above).
   - 8d. ✅ The conversation's header and composer as the site draws them, flat (the section above).
