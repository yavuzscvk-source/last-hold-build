// Girilen anahtarların biçimini ve Apple'ın bunları kabul edip etmediğini söyler. Hiçbir değeri yazdırmaz.
import { createPrivateKey, sign } from 'node:crypto';
const { KEY_ID = '', ISSUER_ID = '', P8 = '', TEAM_ID = '', PAKET = '' } = process.env;
let sorun = 0;
const bak = (ad, iyi, ipucu) => { console.log(`${iyi ? 'TAMAM ' : 'SORUN '} ${ad}${iyi ? '' : ' -> ' + ipucu}`); if (!iyi) sorun++; };
const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i, on = /^[A-Z0-9]{10}$/;
for (const [ad, d] of [['APPSTORE_KEY_ID', KEY_ID], ['APPSTORE_ISSUER_ID', ISSUER_ID], ['APPSTORE_P8', P8], ['APPLE_TEAM_ID', TEAM_ID]]) bak(`${ad} dolu`, d.length > 0, 'secret boş ya da adı farklı yazılmış');
for (const [ad, d] of [['APPSTORE_KEY_ID', KEY_ID], ['APPSTORE_ISSUER_ID', ISSUER_ID], ['APPLE_TEAM_ID', TEAM_ID]]) bak(`${ad} başında/sonunda boşluk yok`, d === d.trim(), 'boşluk ya da satır sonu var');
bak('APPSTORE_KEY_ID biçimi', on.test(KEY_ID.trim()), uuid.test(KEY_ID.trim()) ? 'buraya Issuer ID yazılmış' : `10 karakter büyük harf/rakam olmalı (şu an ${KEY_ID.trim().length} karakter)`);
bak('APPSTORE_ISSUER_ID biçimi', uuid.test(ISSUER_ID.trim()), on.test(ISSUER_ID.trim()) ? 'buraya Key ID ya da Team ID yazılmış' : `8-4-4-4-12 biçiminde olmalı (şu an ${ISSUER_ID.trim().length} karakter)`);
bak('APPLE_TEAM_ID biçimi', on.test(TEAM_ID.trim()), `10 karakter olmalı (şu an ${TEAM_ID.trim().length})`);
bak('Key ID ile Team ID farklı', !KEY_ID || KEY_ID.trim() !== TEAM_ID.trim(), 'ikisine aynı değer yazılmış');
bak('APPSTORE_P8 başlığı', /-----BEGIN PRIVATE KEY-----/.test(P8) && /-----END PRIVATE KEY-----/.test(P8), 'dosyanın tamamı yapıştırılmamış (BEGIN ve END satırları dahil olmalı)');
let anahtar = null;
try { anahtar = createPrivateKey(P8); } catch {}
bak('APPSTORE_P8 okunuyor', !!anahtar && anahtar.asymmetricKeyType === 'ec', 'içerik bozuk: eksik satır ya da fazladan karakter');
if (anahtar) {
  const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url'), s = Math.floor(Date.now() / 1000);
  const g = `${b64({ alg: 'ES256', kid: KEY_ID.trim(), typ: 'JWT' })}.${b64({ iss: ISSUER_ID.trim(), iat: s, exp: s + 300, aud: 'appstoreconnect-v1' })}`;
  const j = `${g}.${sign('sha256', Buffer.from(g), { key: anahtar, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`;
  const al = async y => { const r = await fetch(`https://api.appstoreconnect.apple.com/v1/${y}`, { headers: { Authorization: `Bearer ${j}` } }); return [r.status, await r.json().catch(() => ({}))]; };
  const kod = x => (x.errors || []).map(e => e.code).join(', ');
  const [d1, u] = await al(`apps?filter[bundleId]=${PAKET}&fields[apps]=bundleId&limit=5`);
  bak(`Apple anahtarı kabul etti (cevap ${d1} ${kod(u)})`, d1 === 200, d1 === 401 ? 'Key ID, Issuer ID ve P8 birbirine ait değil ya da anahtar iptal edilmiş' : 'yetki ya da sözleşme sorunu');
  if (d1 === 200) {
    bak(`Uygulama kaydı (${PAKET})`, u.data.some(a => a.attributes.bundleId === PAKET), 'App Store Connect içinde bu Bundle ID ile uygulama yok');
    const [d2, c] = await al('certificates?limit=1'); bak(`İmza yetkisi (cevap ${d2} ${kod(c)})`, d2 === 200, 'anahtarın yetkisi Admin olmalı');
  }
}
console.log(sorun ? `\n${sorun} sorun var` : '\nHepsi tamam'); process.exit(sorun ? 1 : 0);
