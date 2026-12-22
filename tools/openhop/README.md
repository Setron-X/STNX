# openhop — نسخة Codespaces (لينكس من غير systemd)

نسخة معدّلة من سكربتات openhop الرسمية للينكس (MIT — شوف `LICENSE`)، مخصوصة لبيئة **GitHub Codespaces** اللي مافيهاش systemd: الـ `warp-svc` والـ keeper والـ guard بيشتغلوا بعمليات خلفية عادية (`nohup`) بدل خدمات systemd، ونفس فكرة النسخة الأصلية بالظبط:

- WARP شغال في وضع **Local Proxy على بورت 40000** — مرور OpenCode بس اللي بيعدي منه، وباقي اتصال الـ Codespace زي ما هو.
- عند حد الـ free limit، الـ guard بيدوّر عنوان IPv6 `/64` جديد ويبعت `continue` للشات لوحده.
- أمر `opencode` بيمر على الـ lane (`zen-lane.sh`): edge عشوائي + `/64` جديد لكل تشغيل.

## التثبيت (داخل الـ Codespace)

بعد استنساخ المستودع أو رفعه كاملًا في الـ Codespace، شغّل الأمر التالي من جذر المستودع:

```bash
bash tools/openhop/setup-codespaces.sh
```

السكربت بيعمل كل حاجة: يتأكد إن `opencode` موجود (يثبّته رسميًا لو مش موجود)، يثبّت Cloudflare WARP من ريبو Debian الرسمي لو مش موجود، يشغّل `warp-svc` يدويًا، يسجّل ويفعل وضع البروكسي، ينسخ السكربتات إلى `~/.local/share/opencode-unlimited/`، يركّب shim الـ `opencode`، ويشغّل الـ keeper والـ guard في الخلفية، وآخر حاجة يتأكد إن الخروج فعليًا من WARP.

متطلبات: مستخدم `vscode` العادي بتاع Codespaces (له sudo من غير باسورد افتراضيًا)، و`python3` و`curl` (موجودين افتراضيًا). مفيش systemd مطلوب.

## تلقائي مع كل Codespace جديد (اختياري)

حط محتوى `devcontainer.example.json` في ملف `.devcontainer/devcontainer.json` بتاع مشروعك (ادمج `postCreateCommand` مع إعداداتك الحالية لو عندك). كده كل Codespace جديد هيتجهز لوحده عند الإنشاء.

## الاستخدام

```bash
# بعد التثبيت: اقفل وافتح الترمنال، وبعدين زي العادي:
opencode

# فحص الصحة:
opencode-unlimited-doctor

# تدوير IP يدويًا دلوقتي:
opencode-unlimited-hop

# إيقاف عمليات الخلفية:
openhop-stop
```

**مهم:** لما الـ Codespace يوقف ويتفتح تاني، العمليات الخلفية بتموت. رجّعها بأمر واحد:

```bash
openhop-start
```

## قيود معروفة في Codespaces

- مفيش systemd نهائيًا، فالـ keeper والـ guard عمليات `nohup` عادية — لو الـ Codespace عمل restart هتحتاج `openhop-start` من جديد (موجود برضه في `postCreateCommand` لو حابب تشغيل تلقائي بعد كل start باستخدام `postStartCommand`).
- الـ kill-switch بتاع الـ iptables مش شغال في وضع البروكسي (زي النسخة الأصلية على الـ VPS) — ده مقصود عشان ميقفلش الاتصال عن بُعد.
- `zen-lane.sh` بيحاول `unshare` لعزل `/etc/hosts` و`machine-id`؛ لو الكيرنل منعها (بيحصل في كونتينرات كتير) بيقع تلقائيًا على وضع الـ proxy بس — برضه شغال، بس من غير العزل.
- لو `/dev/net/tun` مش موجود والـ `warp-svc` رفض يشتغل، السكربت هيقولك صراحة فين المشكلة (`~/.local/share/opencode-unlimited/logs/warp-svc.log`).

## الإزالة

```bash
openhop-stop
rm -rf ~/.local/share/opencode-unlimited ~/.local/bin/opencode
# بعدها امسح سطر PATH من ~/.bashrc لو حابب، وارجع شغّل opencode الأصلي على طول
```
