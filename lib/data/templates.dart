import '../models/project_models.dart';

const List<SiteTemplate> builtInTemplates = [
  SiteTemplate(
    id: 'portfolio',
    titleAr: 'موقع شخصي احترافي',
    titleEn: 'Personal Portfolio',
    descAr: 'صفحة تعريفية عصرية مع قسم الأعمال وروابط التواصل.',
    descEn: 'Modern bio page with projects showcase and contact links.',
    tag: 'HTML / CSS',
    files: {
      'project.json': '{"name":"my-portfolio","type":"static","language":"HTML/CSS/JS","entry_point":"index.html","needs_db":false}',
      'index.html': '''<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>موقعي الشخصي</title>
<style>
*{box-sizing:border-box;margin:0;padding:0;font-family:system-ui,-apple-system,sans-serif}
body{background:#0f172a;color:#f8fafc;line-height:1.7;padding:24px}
.wrap{max-width:760px;margin:0 auto}
.hero{background:linear-gradient(135deg,#1e293b,#0b1120);border:1px solid #334155;border-radius:20px;padding:36px;text-align:center;margin-bottom:24px}
h1{font-size:2rem;color:#38bdf8;margin-bottom:8px}
p.muted{color:#94a3b8}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:16px;margin-top:20px}
.card{background:#1e293b;border:1px solid #334155;border-radius:16px;padding:20px}
.btn{display:inline-block;margin-top:18px;padding:12px 28px;border-radius:12px;background:#3b82f6;color:#fff;text-decoration:none;font-weight:700}
footer{text-align:center;margin-top:32px;color:#64748b;font-size:.9rem}
</style>
</head>
<body>
<div class="wrap">
  <div class="hero">
    <h1>مرحباً، أنا مطوّر ويب</h1>
    <p class="muted">أصمم وأبني تجارب رقمية سريعة ومتجاوبة مع كل الشاشات.</p>
    <a class="btn" href="#contact">تواصل معي</a>
  </div>
  <div class="grid">
    <div class="card"><h3>مشروع 1</h3><p class="muted">تطبيق ويب سريع لإدارة المهام اليومية.</p></div>
    <div class="card"><h3>مشروع 2</h3><p class="muted">متجر إلكتروني متجاوب بواجهة عربية أنيقة.</p></div>
    <div class="card"><h3>مشروع 3</h3><p class="muted">صفحة هبوط لمنتج تقني بمعدل تحويل مرتفع.</p></div>
  </div>
  <footer id="contact">تم النشر بواسطة ZipSite</footer>
</div>
</body></html>''',
    },
  ),
  SiteTemplate(
    id: 'landing',
    titleAr: 'صفحة هبوط لمنتج',
    titleEn: 'Product Landing Page',
    descAr: 'تصميم تسويقي جذاب لعرض تطبيقك أو خدمتك مع زر طلب مباشر.',
    descEn: 'High-converting showcase page for your app or service.',
    tag: 'Landing Page',
    files: {
      'project.json': '{"name":"product-launch","type":"static","language":"HTML/CSS/JS","entry_point":"index.html","needs_db":false}',
      'index.html': '''<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>إطلاق المنتج</title>
<style>
*{box-sizing:border-box;margin:0;padding:0;font-family:system-ui,sans-serif}
body{background:#090e1a;color:#f8fafc;padding:20px}
.box{max-width:720px;margin:40px auto;text-align:center}
.badge{display:inline-block;padding:6px 14px;border-radius:99px;background:rgba(34,211,238,.15);color:#22d3ee;font-size:.85rem;margin-bottom:16px}
h1{font-size:2.3rem;margin-bottom:14px}
p{color:#94a3b8;font-size:1.1rem;margin-bottom:28px}
.cta{padding:14px 36px;border:none;border-radius:14px;background:#3b82f6;color:#fff;font-size:1rem;font-weight:700;cursor:pointer}
.features{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:14px;margin-top:40px;text-align:right}
.f{background:#111827;border:1px solid #1f2937;border-radius:14px;padding:18px}
</style>
</head>
<body>
<div class="box">
  <span class="badge">متاح الآن</span>
  <h1>حوّل فكرتك إلى واقع بسرعة</h1>
  <p>منصة بسيطة تساعدك على إطلاق خدمتك والوصول لعملائك من أي جهاز.</p>
  <button class="cta" onclick="alert('شكراً لاهتمامك! يمكنك تعديل هذا الزر لرابطك.')">ابدأ الآن مجاناً</button>
  <div class="features">
    <div class="f"><h3>سريع وخفيف</h3><p style="font-size:.9rem;margin:6px 0 0">تحميل فوري على الجوال.</p></div>
    <div class="f"><h3>تصميم عصري</h3><p style="font-size:.9rem;margin:6px 0 0">ألوان متناسقة وخطوط واضحة.</p></div>
    <div class="f"><h3>جاهز للتعديل</h3><p style="font-size:.9rem;margin:6px 0 0">عدّل النصوص والألوان بسهولة.</p></div>
  </div>
</div>
</body></html>''',
    },
  ),
  SiteTemplate(
    id: 'whatsapp-store',
    titleAr: 'متجر واتساب بسيط',
    titleEn: 'WhatsApp Mini-Store',
    descAr: 'كتالوج منتجات متكامل يرسل طلب الزبون مباشرة إلى واتساب.',
    descEn: 'Clean product catalog that sends orders directly to WhatsApp.',
    tag: 'Store',
    files: {
      'project.json': '{"name":"mini-store","type":"static","language":"HTML/CSS/JS","entry_point":"index.html","needs_db":false}',
      'index.html': '''<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>متجر سريع</title>
<style>
*{box-sizing:border-box;margin:0;padding:0;font-family:system-ui,sans-serif}
body{background:#0f172a;color:#f8fafc;padding:20px}
.wrap{max-width:760px;margin:0 auto}
header{display:flex;justify-content:space-between;align-items:center;margin-bottom:24px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:16px}
.card{background:#1e293b;border:1px solid #334155;border-radius:16px;padding:18px}
.price{color:#10b981;font-weight:700;font-size:1.1rem;margin:8px 0}
button{width:100%;padding:11px;border:none;border-radius:10px;background:#10b981;color:#fff;font-weight:700;cursor:pointer}
</style>
</head>
<body>
<div class="wrap">
  <header><h2>متجرنا الإلكتروني</h2><span style="color:#22d3ee">اطلب عبر واتساب</span></header>
  <div class="grid" id="list"></div>
</div>
<script>
const PHONE = "967700000000"; // عدّل الرقم هنا
const products = [
  {name:"ساعة ذكية",price:"25\$"},
  {name:"سماعات لاسلكية",price:"18\$"},
  {name:"حقيبة ظهر عملية",price:"22\$"}
];
const list = document.getElementById("list");
products.forEach(p=>{
  const el = document.createElement("div");
  el.className="card";
  el.innerHTML = `<h3>\${p.name}</h3><div class="price">\${p.price}</div><button>اطلب الآن</button>`;
  el.querySelector("button").onclick=()=>{
    const msg = encodeURIComponent(`مرحباً، أريد طلب: \${p.name} (\${p.price})`);
    window.open(`https://wa.me/\${PHONE}?text=\${msg}`, "_blank");
  };
  list.appendChild(el);
});
</script>
</body></html>''',
    },
  ),
];
