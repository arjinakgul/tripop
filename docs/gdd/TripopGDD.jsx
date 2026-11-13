/**
 * TripopGDD — Tripop oyununun Game Design Document'ı, tek dosyalık React bileşeni.
 *
 * Portföye drop-in:
 *   import TripopGDD from "./TripopGDD";
 *   <TripopGDD />
 *
 * Bağımlılık yok (Tailwind/UI kütüphanesi gerektirmez). Stiller bileşen
 * içinde scoped olarak enjekte edilir. Tüm değerler oyunun gerçek
 * GameConfig / enum sabitlerinden türetildi.
 */
import React from "react";

/* ------------------------------------------------------------------ */
/* Veri — oyunun gerçek sabitlerinden                                  */
/* ------------------------------------------------------------------ */

const META = [
  ["Tür", "Casual Puzzle"],
  ["Mod", "Endless / Survival"],
  ["Platform", "iOS · Android"],
  ["Engine", "Flutter + Flame"],
  ["Oturum", "1–3 dk"],
];

const LOOP = [
  ["Seç", "Bir sütunun üst kutusuna dokun"],
  ["Taşı", "Komşu sütuna bırak"],
  ["Eşleş", "3+ aynı renk dikey patlar"],
  ["Zincir", "Yerçekimi yeni eşleşmeler doğurur"],
  ["Hayatta kal", "Yeni satır gelmeden boşalt"],
];

const MECHANICS = [
  ["🔼", "Seç & Taşı", "Yalnızca sütunun en üstündeki kutu hareket eder. Aynı sütuna ikinci dokunuş seçimi iptal eder; dolu sütuna taşıma denemesi sütunu sallar. Üç ayrı ses: tap, deselect, drop."],
  ["🧱", "Eşleşme", "Bir sütunda dikey 3+ aynı renk ardışık gelince patlar. Çok sütunlu eşleşmeler tek karede toplanıp birlikte çözülür."],
  ["⬇️", "Yerçekimi & Zincir", "Patlamadan sonra üstteki kutular düşer ve yeni hizalanmalar oluşabilir. Her ardışık otomatik eşleşme chainCount'u artırır ve skoru katlar."],
  ["⏱️", "Time Bar", "Ekran altındaki bar dolunca yeni bir satır en alttan iter. Süre, eklenen toplam satır sayısına göre kısalır."],
  ["⚡", "Basılı Tut → Hızlandır", "Herhangi bir sütuna basılı tutmak time bar'ı 4× hızlandırır. Skoru hızlı pompalamak için kasıtlı risk-ödül."],
  ["⌫", "Input Queue", "Animasyon oynarken yapılan dokunuş kuyruğa alınıp animasyon biter bitmez işlenir — hiçbir girdi kaybolmaz."],
];

const SPECIALS = [
  ["col", "💥", "Column Bomb", "0.25", "Bulunduğu tüm sütunu temizler. Tek başına bir kuleyi yere indirir."],
  ["row", "➖", "Row Bomb", "0.25", "Bulunduğu satırı üç sütun boyunca siler."],
  ["freeze", "❄️", "Time Freezer", "0.25", "Time bar'ı 3 saniye dondurur — yeni satır gelmez, nefes alma anı."],
  ["remover", "🧹", "Row Remover", "0.20", "Diğer sütunların en alt kutusunu çeker; tüm kule bir kademe iner."],
  ["adder", "➕", "Row Adder", "0.05", "Nadir tuzak: ekstra bir satır ekler. Skor vermez, baskıyı artırır."],
];

const SCORING = [
  ["Temel eşleşme (3 kutu)", "100", "Her eşleşme grubu için baz puan"],
  ["Ekstra kutu (4+)", "+50 / kutu", "3'ün üstündeki her kutu bonus"],
  ["Zincir çarpanı", "× chain", "Ardışık otomatik eşleşmeler skoru katlar"],
  ["Ardışık hamle combo", "+100 × (streak−1)", "Üst üste eşleşme üreten hamlelerde, 2. hamleden itibaren"],
  ["Özel efekt", "+200", "Row Adder hariç her tetiklenen özel kutu"],
  ["All Clear bonusu", "+1000", "Tahta tamamen boşaldığında"],
];

const DIFFICULTY = [
  ["0", "3.0 sn", "Isınma, plan kurma"],
  ["5", "2.6 sn", "Tempo yükseliyor"],
  ["12", "2.2 sn", "Sürekli karar baskısı"],
  ["20", "1.8 sn", "Refleks bölgesi"],
  ["30", "1.5 sn", "Taban (minimum süre)"],
];

const COLORS = [
  ["Blue", "#3B82F6", "● circle"],
  ["Red", "#EF4444", "▲ triangle"],
  ["Yellow", "#F59E0B", "■ square"],
  ["Green", "#22C55E", "◆ diamond"],
  ["Purple", "#8B5CF6", "★ star"],
];

const VISUAL = [
  "Derin lacivert arka plan #0f0f23 + gradient orb'lar",
  "Gradient kutular: glow, glass-shine ve drop shadow",
  "Glassmorphism sütunlar, blur overlay'ler",
  "Patlamada renge özel parçacık efektleri",
  "Skor sayaç animasyonu + bump, combo elastic bounce",
];

const AUDIO = [
  "ElevenLabs SFX v2 ile üretilmiş minimal/soft set",
  "Ayrı sesler: tap · deselect · drop",
  "Match, special ve combo için farklı patlama sesleri",
  "Uyarı (warning) ve game over jingle",
  "Ses açma/kapama kalıcı (SharedPreferences)",
];

const MONETIZATION = [
  ["🎁", "Rewarded Continue", "Game over'da reklam izleyen oyuncu ikinci şans alır: her sütunun üstünden 8 kutu temizlenir, skor korunur. Run başına 1 kez."],
  ["📺", "Interstitial", "Her 5 oyunda bir, en az 90 sn aralıkla gösterilir — akışı boğmadan dengeli frekans."],
  ["🔓", "Ad-Free Kodları", "Easter-egg promosyon kodları reklamı kalıcı kapatır. Kod listeden çıksa bile mevcut unlock korunur."],
];

const KPI = [
  ["Flutter", "3.32.7 / Dart 3.8.1"],
  ["Flame", "1.35.1 engine"],
  ["3", "sütun · 5 renk"],
  ["60fps", "hedef akış"],
];

const ARCH = [
  ["TripopGame", "durum, döngü, input ve orkestrasyon"],
  ["Spawner", "satır/kutu üretimi, tutorial layout, özel kutu rolü"],
  ["MatchResolver", "eşleşme tespiti"],
  ["SpecialEffectsHandler", "özel efektler + zincir"],
  ["AudioService / StorageService", "ses + kalıcılık"],
];

const DESIGN_NOTES = [
  "İlk oyunda garantili tek-hamle-match tutorial layout'u",
  "Yeni satırlar asla anında eşleşme üretmez (adil spawn)",
  "Callback-tabanlı servis enjeksiyonu (test edilebilirlik)",
  "Tüm dengeleme değerleri tek GameConfig dosyasında",
  "Animasyon-state koruması: kuyruk + isAnimating flag",
];

const ROADMAP = [
  ["done", "v1.0 · Yayında", "Çekirdek oyun + polish", "Tüm MVP mekanikleri, görsel/işitsel polish, özel kutular, reklam altyapısı, çok platform app icon."],
  ["", "v1.1 · Planlanan", "Erişilebilirlik & ayarlar", "Renk körü modu (sembol sistemi hazır), ayarlar ekranı, ek özel kutu varyasyonları."],
  ["", "v1.2 · Backlog", "Analitik & retention", "Firebase Analytics, günlük ödül döngüsü, liderlik tablosu / sosyal paylaşım."],
];

/* ------------------------------------------------------------------ */
/* Küçük yardımcı bileşenler                                           */
/* ------------------------------------------------------------------ */

const SecHead = ({ n, children }) => (
  <div className="tp-sec-head">
    <span className="tp-sec-num">{n}</span>
    <h2>{children}</h2>
  </div>
);

const Card = ({ icon, title, children, className = "" }) => (
  <div className={`tp-card ${className}`}>
    {icon && <span className="tp-icon">{icon}</span>}
    {title && <h3>{title}</h3>}
    {children}
  </div>
);

/* ------------------------------------------------------------------ */
/* Ana bileşen                                                         */
/* ------------------------------------------------------------------ */

export default function TripopGDD() {
  return (
    <div className="tp-root">
      <style>{CSS}</style>

      {/* Hero */}
      <header className="tp-hero">
        <div className="tp-wrap">
          <span className="tp-badge"><span className="tp-dot" /> Game Design Document · v1.0</span>
          <div className="tp-logo-row">
            {["blue", "red", "yellow", "green", "purple"].map((c) => (
              <span key={c} className={`tp-chip ${c}`} />
            ))}
          </div>
          <h1 className="tp-title">Tripop</h1>
          <p className="tp-tagline">
            Üç sütun, beş renk, tek parmak. Eşleştir, patlat, zinciri yakala — saat hep aleyhine işliyor.
          </p>
          <div className="tp-meta-strip">
            {META.map(([k, v]) => (
              <div key={k} className="tp-m"><b>{k}</b> · {v}</div>
            ))}
          </div>
        </div>
      </header>

      <main className="tp-wrap">
        {/* 01 Konsept */}
        <section>
          <SecHead n="01">Yüksek Konsept</SecHead>
          <p className="tp-lead">
            Tripop, tek elle oynanan bir renk-eşleştirme survival oyunudur. Üç sütundaki kutuların en
            üstündekini komşu sütuna taşırsın; aynı renkten 3+ kutu dikey hizalanınca patlar. Altta
            sürekli yeni satırlar belirir — sütunlardan biri tavana dayandığı an oyun biter.
          </p>
          <div className="tp-grid c3">
            <Card icon="🎯" title="Tek mekanik, derin tavan"><p>Kurallar 5 saniyede öğrenilir; zincirleme, combo ve özel kutular ustalık tavanını yükseltir.</p></Card>
            <Card icon="⏱️" title="Sürekli baskı"><p>Dolan time bar her döngüde yeni bir satır iter. Oyun yavaşlamaz — oyuncu yavaşlarsa kaybeder.</p></Card>
            <Card icon="👍" title="Tek parmak, dikey"><p>Tüm girdi sütuna dokunmaktan ibaret. Toplu taşımada, sırada, tek elle oynanır.</p></Card>
          </div>
        </section>

        {/* 02 Loop */}
        <section>
          <SecHead n="02">Çekirdek Oyun Döngüsü</SecHead>
          <div className="tp-loop">
            {LOOP.map(([h, p], i) => (
              <div key={h} className="tp-step">
                <div className="tp-n">{i + 1}</div>
                <h4>{h}</h4>
                <p>{p}</p>
              </div>
            ))}
          </div>
          <p style={{ marginTop: 26 }}>
            Döngü saniyeler içinde dönüyor: her hamle anında geri bildirim (ses + parçacık + skor bump)
            veriyor, ardından gravity tekrar değerlendirme yapıp olası zincirleri tetikliyor. Oyuncunun
            beyni "bir sonraki hamleyi" planlarken time bar sessizce doluyor.
          </p>
        </section>

        {/* 03 Mekanikler */}
        <section>
          <SecHead n="03">Mekanikler</SecHead>
          <div className="tp-grid c2">
            {MECHANICS.map(([icon, t, d]) => (
              <Card key={t} title={`${icon} ${t}`}><p>{d}</p></Card>
            ))}
          </div>
          <div className="tp-card" style={{ marginTop: 16 }}>
            <h3>🏁 Oyun Sonu</h3>
            <p>
              Herhangi bir sütun <code>maxColumnHeight = 16</code> kutuyu aştığında oyun biter.{" "}
              <code>warningThreshold = 13</code> kutudan itibaren sütun kırmızı pulse uyarısı verir.
              Başlangıçta <code>3</code> satır dizilidir.
            </p>
          </div>
        </section>

        {/* 04 Özel kutular */}
        <section>
          <SecHead n="04">Özel Kutular</SecHead>
          <p>
            Toplam <b>3 satır</b> eklendikten sonra, her yeni kutunun <b>%12</b> ihtimalle özel olma
            şansı vardır. Tip, ağırlıklı tabloya göre seçilir. Özel kutu bir eşleşmenin parçası olarak
            patladığında efekti tetiklenir — ve bir özel kutu başka bir özel kutuyu patlatırsa{" "}
            <b>zincirleme</b> devam eder.
          </p>
          <div className="tp-grid c2" style={{ marginTop: 8 }}>
            {SPECIALS.map(([cls, icon, t, w, d]) => (
              <div key={t} className={`tp-card tp-special ${cls}`}>
                <span className="tp-wt">ağırlık {w}</span>
                <h3>{icon} {t}</h3>
                <p>{d}</p>
              </div>
            ))}
          </div>
          <p className="tp-fine">
            Row Adder dışındaki her özel efekt <b>+200</b> puan kazandırır. Ağırlıklar{" "}
            <code>specialWeights</code>, şans <code>specialSpawnChance = 0.12</code>, eşik{" "}
            <code>specialMinRowsAdded = 3</code> sabitlerinden okunur.
          </p>
        </section>

        {/* 05 Puanlama */}
        <section>
          <SecHead n="05">Puanlama Sistemi</SecHead>
          <table className="tp-table">
            <thead><tr><th>Olay</th><th>Değer</th><th>Not</th></tr></thead>
            <tbody>
              {SCORING.map(([e, v, n]) => (
                <tr key={e}><td>{e}</td><td className="tp-num"><b>{v}</b></td><td>{n}</td></tr>
              ))}
            </tbody>
          </table>
          <p style={{ marginTop: 18 }}>
            İki ayrı "combo" katmanı var: (1) <b>chainCount</b> — tek hamleden doğan ardışık yerçekimi
            eşleşmeleri, çarpan olarak uygulanır; (2) <b>consecutive streak</b> — birbirini izleyen{" "}
            <i>hamlelerin</i> her birinin eşleşme üretmesi, ekstra bonus ve combo göstergesini tetikler.
            İkisi birlikte ustalık için tavan açıyor.
          </p>
        </section>

        {/* 06 Zorluk */}
        <section>
          <SecHead n="06">Zorluk Eğrisi</SecHead>
          <p>Oyun ilerledikçe "yeni satır" daha sık gelir. Time bar süresi, eklenen toplam satır sayısına göre kademeli kısalır:</p>
          <table className="tp-table">
            <thead><tr><th>Eklenen satır ≥</th><th>Time bar süresi</th><th>His</th></tr></thead>
            <tbody>
              {DIFFICULTY.map(([r, t, f]) => (
                <tr key={r}><td className="tp-num">{r}</td><td className="tp-num"><b>{t}</b></td><td>{f}</td></tr>
              ))}
            </tbody>
          </table>
          <p style={{ marginTop: 16 }}>
            Eğri kasıtlı olarak yumuşak başlayıp sertleşiyor: yeni oyuncu ilk dakikada rahat öğreniyor,
            deneyimli oyuncu 1.5 saniyelik tavanda hayatta kalma savaşı veriyor. Basılı-tut hızlandırma,
            zorluğu isteyerek öne çekme seçeneği sunarak skor avcılarına ayrı kulvar açıyor.
          </p>
        </section>

        {/* 07 Renkler */}
        <section>
          <SecHead n="07">Renk &amp; Sembol Sistemi</SecHead>
          <p>
            Beş renk paleti mevcut; standart oyun <b>3 renk</b> ile başlar (zorluk için renk sayısı
            ayarlanabilir). Her renge ileride renk körü desteği için ayrı bir sembol eşlenmiştir.
          </p>
          <table className="tp-table">
            <thead><tr><th>Renk</th><th>Hex</th><th>Sembol</th></tr></thead>
            <tbody>
              {COLORS.map(([name, hex, sym]) => (
                <tr key={name}>
                  <td><span className="tp-swatch" style={{ background: hex }} />{name}</td>
                  <td><code>{hex}</code></td>
                  <td>{sym}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>

        {/* 08 Juice */}
        <section>
          <SecHead n="08">Görsel Dil &amp; Juice</SecHead>
          <div className="tp-grid c2">
            <Card title="🎨 Görsel">
              <ul className="tp-clean">{VISUAL.map((x) => <li key={x}>{x}</li>)}</ul>
            </Card>
            <Card title="🔊 Ses">
              <ul className="tp-clean">{AUDIO.map((x) => <li key={x}>{x}</li>)}</ul>
            </Card>
          </div>
          <p style={{ marginTop: 16 }}>
            Animasyonlar bilinçli olarak <b>hızlı</b>: hareket 0.12 sn, patlama 0.18 sn, yerçekimi 0.08 sn.
            Juice var ama oynanışı yavaşlatmıyor. Tüm boyutlandırma responsive: kutular ekran yüksekliğine
            göre hesaplanıyor, yatay dikdörtgen (~3:1) formda.
          </p>
        </section>

        {/* 09 Monetizasyon */}
        <section>
          <SecHead n="09">Monetizasyon</SecHead>
          <div className="tp-grid c3">
            {MONETIZATION.map(([icon, t, d]) => (
              <Card key={t} title={`${icon} ${t}`}><p>{d}</p></Card>
            ))}
          </div>
          <p className="tp-fine">
            Reklam altyapısı: Google Mobile Ads + UMP consent + iOS ATT. Consent akışı non-blocking;
            reklamlar preload edilir. GDPR formu önce, ATT sonra — kullanıcıya net izin context'i için
            kritik sıralama.
          </p>
        </section>

        {/* 10 Teknik */}
        <section>
          <SecHead n="10">Teknik Mimari</SecHead>
          <div className="tp-grid c4">
            {KPI.map(([big, lbl]) => (
              <div key={lbl} className="tp-card tp-kpi"><div className="tp-big">{big}</div><div className="tp-lbl">{lbl}</div></div>
            ))}
          </div>
          <div className="tp-grid c2" style={{ marginTop: 16 }}>
            <Card title="Sorumluluk Ayrımı">
              <ul className="tp-clean">{ARCH.map(([k, v]) => <li key={k}><b>{k}</b> — {v}</li>)}</ul>
            </Card>
            <Card title="Tasarım Notları">
              <ul className="tp-clean">{DESIGN_NOTES.map((x) => <li key={x}>{x}</li>)}</ul>
            </Card>
          </div>
        </section>

        {/* 11 Roadmap */}
        <section>
          <SecHead n="11">Yol Haritası</SecHead>
          <div className="tp-timeline">
            {ROADMAP.map(([state, ver, title, desc]) => (
              <div key={ver} className={`tp-tl-item ${state}`}>
                <div className="tp-ver">{ver}</div>
                <h4>{title}</h4>
                <p>{desc}</p>
              </div>
            ))}
          </div>
        </section>
      </main>

      <footer className="tp-footer">
        <div className="tp-wrap">
          Tripop — Game Design Document · v1.0 · Flutter + Flame · Tasarım &amp; geliştirme tek kişilik portföy projesi
        </div>
      </footer>
    </div>
  );
}

/* ------------------------------------------------------------------ */
/* Scoped stiller                                                      */
/* ------------------------------------------------------------------ */

const CSS = `
.tp-root {
  --bg:#0f0f23; --bg2:#16162e; --panel:rgba(255,255,255,.04); --pb:rgba(255,255,255,.08);
  --ink:#e8e9f3; --dim:#a4a6c0; --faint:#6c6f93; --purple:#8B5CF6;
  --radius:18px;
  color:var(--ink); line-height:1.65;
  font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Inter,system-ui,sans-serif;
  background:
    radial-gradient(1200px 600px at 12% -5%, rgba(139,92,246,.18), transparent 55%),
    radial-gradient(1000px 600px at 100% 0%, rgba(59,130,246,.16), transparent 50%),
    radial-gradient(900px 700px at 80% 110%, rgba(34,197,94,.10), transparent 55%),
    var(--bg);
  -webkit-font-smoothing:antialiased;
}
.tp-root *{box-sizing:border-box;}
.tp-wrap{max-width:1080px;margin:0 auto;padding:0 24px;}

.tp-hero{padding:96px 0 56px;text-align:center;}
.tp-badge{display:inline-flex;align-items:center;gap:8px;font-size:12px;letter-spacing:.14em;
  text-transform:uppercase;color:var(--dim);border:1px solid var(--pb);background:var(--panel);
  padding:7px 14px;border-radius:999px;margin-bottom:26px;}
.tp-dot{width:8px;height:8px;border-radius:50%;background:#22C55E;box-shadow:0 0 12px #22C55E;}
.tp-logo-row{display:flex;gap:10px;justify-content:center;margin-bottom:22px;}
.tp-chip{width:46px;height:22px;border-radius:7px;box-shadow:0 6px 18px rgba(0,0,0,.35),inset 0 1px 0 rgba(255,255,255,.35);}
.tp-chip.blue{background:linear-gradient(160deg,#60a5fa,#3B82F6);}
.tp-chip.red{background:linear-gradient(160deg,#f87171,#EF4444);}
.tp-chip.yellow{background:linear-gradient(160deg,#fbbf24,#F59E0B);}
.tp-chip.green{background:linear-gradient(160deg,#4ade80,#22C55E);}
.tp-chip.purple{background:linear-gradient(160deg,#a78bfa,#8B5CF6);}
.tp-title{font-size:clamp(48px,9vw,92px);line-height:.95;margin:0 0 18px;letter-spacing:-.03em;
  font-weight:800;background:linear-gradient(120deg,#fff 20%,#b9bce6 55%,#8B5CF6 120%);
  -webkit-background-clip:text;background-clip:text;-webkit-text-fill-color:transparent;}
.tp-tagline{font-size:clamp(17px,2.4vw,22px);color:var(--dim);max-width:620px;margin:0 auto 36px;}
.tp-meta-strip{display:flex;flex-wrap:wrap;justify-content:center;gap:10px;}
.tp-m{border:1px solid var(--pb);background:var(--panel);border-radius:12px;padding:10px 16px;font-size:13px;color:var(--dim);}
.tp-m b{color:var(--ink);font-weight:600;}

.tp-root section{padding:40px 0;border-top:1px solid var(--pb);}
.tp-sec-head{display:flex;align-items:baseline;gap:14px;margin-bottom:28px;}
.tp-sec-num{font-size:13px;color:var(--faint);font-variant-numeric:tabular-nums;letter-spacing:.1em;}
.tp-root h2{font-size:clamp(24px,4vw,34px);margin:0;letter-spacing:-.02em;font-weight:700;}
.tp-root h3{font-size:18px;margin:0 0 10px;font-weight:650;color:var(--ink);}
.tp-root h4{margin:0 0 4px;}
.tp-root p{color:var(--dim);margin:0 0 14px;}
.tp-lead{font-size:18px;color:var(--ink)!important;}
.tp-fine{margin-top:16px;font-size:13.5px;color:var(--faint)!important;}

.tp-grid{display:grid;gap:16px;}
.tp-grid.c2{grid-template-columns:repeat(2,1fr);}
.tp-grid.c3{grid-template-columns:repeat(3,1fr);}
.tp-grid.c4{grid-template-columns:repeat(4,1fr);}

.tp-card{border:1px solid var(--pb);background:var(--panel);border-radius:var(--radius);padding:22px;backdrop-filter:blur(8px);}
.tp-icon{font-size:22px;margin-bottom:10px;display:block;}
.tp-card p{font-size:14.5px;margin:0;}

.tp-loop{display:grid;grid-template-columns:repeat(5,1fr);gap:12px;}
.tp-step{text-align:center;position:relative;}
.tp-n{width:42px;height:42px;border-radius:50%;margin:0 auto 12px;display:grid;place-items:center;
  font-weight:700;color:var(--bg);background:linear-gradient(150deg,#fff,#c7c9ef);}
.tp-step h4{font-size:15px;}
.tp-step p{font-size:13px;margin:0;}
.tp-step:not(:last-child)::after{content:"→";position:absolute;right:-10px;top:8px;color:var(--faint);}

.tp-table{width:100%;border-collapse:collapse;font-size:14.5px;}
.tp-table th,.tp-table td{text-align:left;padding:13px 14px;border-bottom:1px solid var(--pb);}
.tp-table th{color:var(--faint);font-weight:600;font-size:12px;text-transform:uppercase;letter-spacing:.08em;}
.tp-table td{color:var(--dim);}
.tp-table td b{color:var(--ink);font-weight:600;}
.tp-table tr:last-child td{border-bottom:none;}
.tp-num{font-variant-numeric:tabular-nums;}
.tp-swatch{display:inline-block;width:14px;height:14px;border-radius:4px;vertical-align:-2px;margin-right:8px;}

.tp-special{border-left:3px solid var(--pb);}
.tp-special.col{border-left-color:#EF4444;}
.tp-special.row{border-left-color:#3B82F6;}
.tp-special.freeze{border-left-color:#38bdf8;}
.tp-special.remover{border-left-color:#22C55E;}
.tp-special.adder{border-left-color:#8B5CF6;}
.tp-wt{float:right;font-size:13px;color:var(--faint);font-variant-numeric:tabular-nums;}
.tp-special h3{margin-bottom:6px;}

.tp-kpi{text-align:center;}
.tp-big{font-size:30px;font-weight:800;color:var(--ink);letter-spacing:-.02em;}
.tp-lbl{font-size:13px;color:var(--faint);margin-top:2px;}

.tp-clean{list-style:none;padding:0;margin:0;}
.tp-clean li{padding:8px 0 8px 26px;position:relative;color:var(--dim);border-bottom:1px solid var(--pb);font-size:14.5px;}
.tp-clean li:last-child{border-bottom:none;}
.tp-clean li::before{content:"▹";position:absolute;left:4px;color:var(--purple);}

.tp-timeline{position:relative;padding-left:24px;}
.tp-timeline::before{content:"";position:absolute;left:6px;top:6px;bottom:6px;width:2px;background:var(--pb);}
.tp-tl-item{position:relative;padding:0 0 22px 8px;}
.tp-tl-item::before{content:"";position:absolute;left:-23px;top:6px;width:12px;height:12px;border-radius:50%;
  background:var(--bg2);border:2px solid var(--purple);}
.tp-tl-item.done::before{background:#22C55E;border-color:#22C55E;}
.tp-ver{font-size:12px;color:var(--faint);letter-spacing:.08em;text-transform:uppercase;}
.tp-tl-item h4{margin:2px 0 4px;font-size:16px;}

.tp-root code{font-family:"SF Mono",ui-monospace,Menlo,monospace;font-size:.9em;color:#c4b5fd;
  background:rgba(139,92,246,.10);padding:2px 7px;border-radius:6px;}

.tp-footer{padding:50px 0 70px;text-align:center;color:var(--faint);font-size:13px;border-top:1px solid var(--pb);}

@media (max-width:760px){
  .tp-grid.c2,.tp-grid.c3,.tp-grid.c4{grid-template-columns:1fr;}
  .tp-loop{grid-template-columns:1fr 1fr;}
  .tp-step::after{display:none;}
  .tp-hero{padding:64px 0 40px;}
}
`;
