// Android の apk を作る
//   1. ひな形の apk (エンジンだけが入った空のアプリ) を読む
//   2. AndroidManifest.xml のアプリ名と ID を書きかえ、ゲームのファイルを足す
//   3. APK 署名 v2 (ECDSA P-256 + SHA-256) で署名する
// 外のツール (Android SDK や Java) は使わない
#include "apk.h"
#include "third_party/uecc/uECC.h"
#include "platform.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>

// ---------- 伸びるバッファ ----------
typedef struct { unsigned char *d; size_t len, cap; } B;
static void put(B *b, const void *p, size_t n) {
    if (b->len + n > b->cap) { b->cap = (b->len + n) * 2 + 1024; b->d = realloc(b->d, b->cap); }
    if (n) memcpy(b->d + b->len, p, n);
    b->len += n;
}
static void put8(B *b, unsigned v) { unsigned char c = (unsigned char)v; put(b, &c, 1); }
static void put16(B *b, unsigned v) { unsigned char c[2] = { (unsigned char)v, (unsigned char)(v >> 8) }; put(b, c, 2); }
static void put32(B *b, uint32_t v) { unsigned char c[4] = { (unsigned char)v, (unsigned char)(v >> 8), (unsigned char)(v >> 16), (unsigned char)(v >> 24) }; put(b, c, 4); }
static void put64(B *b, uint64_t v) { put32(b, (uint32_t)v); put32(b, (uint32_t)(v >> 32)); }
static void putLen(B *b, const B *x) { put32(b, (uint32_t)x->len); put(b, x->d, x->len); }   // 長さ付きで入れる
static void set32(unsigned char *p, uint32_t v) { p[0] = (unsigned char)v; p[1] = (unsigned char)(v >> 8); p[2] = (unsigned char)(v >> 16); p[3] = (unsigned char)(v >> 24); }
static uint32_t rd16(const unsigned char *p) { return (uint32_t)p[0] | (uint32_t)p[1] << 8; }
static uint32_t rd32(const unsigned char *p) { return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24; }

#define FAIL(...) do { if (err) snprintf(err, errCap, __VA_ARGS__); goto fail; } while (0)

// ---------- SHA-256 ----------
typedef struct { uint32_t h[8]; uint64_t n; unsigned char buf[64]; size_t bl; } Sha;
static const uint32_t K256[64] = {
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2 };
#define ROR(x, n) ((x) >> (n) | (x) << (32 - (n)))
static void shaBlock(Sha *s, const unsigned char *p) {
    uint32_t w[64], a, b, c, d, e, f, g, h;
    for (int i = 0; i < 16; i++) w[i] = (uint32_t)p[i * 4] << 24 | (uint32_t)p[i * 4 + 1] << 16 | (uint32_t)p[i * 4 + 2] << 8 | p[i * 4 + 3];
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = ROR(w[i - 15], 7) ^ ROR(w[i - 15], 18) ^ (w[i - 15] >> 3), s1 = ROR(w[i - 2], 17) ^ ROR(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    a = s->h[0]; b = s->h[1]; c = s->h[2]; d = s->h[3]; e = s->h[4]; f = s->h[5]; g = s->h[6]; h = s->h[7];
    for (int i = 0; i < 64; i++) {
        uint32_t t1 = h + (ROR(e, 6) ^ ROR(e, 11) ^ ROR(e, 25)) + ((e & f) ^ (~e & g)) + K256[i] + w[i];
        uint32_t t2 = (ROR(a, 2) ^ ROR(a, 13) ^ ROR(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
        h = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
    }
    s->h[0] += a; s->h[1] += b; s->h[2] += c; s->h[3] += d; s->h[4] += e; s->h[5] += f; s->h[6] += g; s->h[7] += h;
}
static void shaInit(Sha *s) {
    static const uint32_t H0[8] = { 0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19 };
    memcpy(s->h, H0, sizeof H0); s->n = 0; s->bl = 0;
}
static void shaAdd(Sha *s, const void *data, size_t n) {
    const unsigned char *p = data;
    s->n += n;
    if (s->bl) { size_t k = 64 - s->bl < n ? 64 - s->bl : n; memcpy(s->buf + s->bl, p, k); s->bl += k; p += k; n -= k; if (s->bl == 64) { shaBlock(s, s->buf); s->bl = 0; } }
    while (n >= 64) { shaBlock(s, p); p += 64; n -= 64; }
    if (n) { memcpy(s->buf, p, n); s->bl = n; }
}
static void shaEnd(Sha *s, unsigned char out[32]) {
    uint64_t bits = s->n * 8;
    unsigned char pad = 0x80, z = 0;
    shaAdd(s, &pad, 1);
    while (s->bl != 56) shaAdd(s, &z, 1);
    unsigned char L[8]; for (int i = 0; i < 8; i++) L[i] = (unsigned char)(bits >> (56 - i * 8));
    shaAdd(s, L, 8);
    for (int i = 0; i < 8; i++) { out[i * 4] = (unsigned char)(s->h[i] >> 24); out[i * 4 + 1] = (unsigned char)(s->h[i] >> 16); out[i * 4 + 2] = (unsigned char)(s->h[i] >> 8); out[i * 4 + 3] = (unsigned char)s->h[i]; }
}
static void sha256(const void *d, size_t n, unsigned char out[32]) { Sha s; shaInit(&s); shaAdd(&s, d, n); shaEnd(&s, out); }

// ---------- DER (証明書用) ----------
static void derHead(B *b, unsigned tag, size_t len) {
    put8(b, tag);
    if (len < 128) put8(b, (unsigned)len);
    else if (len < 256) { put8(b, 0x81); put8(b, (unsigned)len); }
    else { put8(b, 0x82); put8(b, (unsigned)(len >> 8)); put8(b, (unsigned)len); }
}
static void derWrap(B *b, unsigned tag, const B *in) { derHead(b, tag, in->len); put(b, in->d, in->len); }
static void derRaw(B *b, unsigned tag, const void *p, size_t n) { derHead(b, tag, n); put(b, p, n); }
static void derUInt(B *b, const unsigned char *p, size_t n) {   // 符号なしの大きな数
    while (n > 1 && p[0] == 0) { p++; n--; }
    B t = { 0 };
    if (p[0] & 0x80) put8(&t, 0);
    put(&t, p, n);
    derWrap(b, 0x02, &t); free(t.d);
}
static const unsigned char OID_ECDSA_SHA256[] = { 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x04, 0x03, 0x02 };
static const unsigned char OID_EC_PUBKEY[] = { 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01 };
static const unsigned char OID_P256[] = { 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07 };
static const unsigned char OID_CN[] = { 0x55, 0x04, 0x03 };

// 公開かぎ (SubjectPublicKeyInfo)
static void spki(B *b, const unsigned char pub[64]) {
    B alg = { 0 }, bits = { 0 }, all = { 0 };
    derRaw(&alg, 0x06, OID_EC_PUBKEY, sizeof OID_EC_PUBKEY);
    derRaw(&alg, 0x06, OID_P256, sizeof OID_P256);
    derWrap(&all, 0x30, &alg);
    put8(&bits, 0); put8(&bits, 4); put(&bits, pub, 64);
    derWrap(&all, 0x03, &bits);
    derWrap(b, 0x30, &all);
    free(alg.d); free(bits.d); free(all.d);
}
// ECDSA の署名 (r, s) を DER に
static void ecdsaDer(B *b, const unsigned char sig[64]) {
    B t = { 0 };
    derUInt(&t, sig, 32); derUInt(&t, sig + 32, 32);
    derWrap(b, 0x30, &t); free(t.d);
}
static bool signHash(const unsigned char priv[32], const unsigned char hash[32], B *out) {
    unsigned char sig[64];
    if (!uECC_sign(priv, hash, 32, sig, uECC_secp256r1())) return false;
    ecdsaDer(out, sig);
    return true;
}
// 自分で署名した証明書 (Android は中身の正しさまでは見ない。かぎが一致していればよい)
static bool makeCert(const unsigned char priv[32], const unsigned char pub[64], B *cert) {
    B tbs = { 0 }, t = { 0 }, name = { 0 }, x = { 0 }, y = { 0 }, alg = { 0 }, sig = { 0 }, all = { 0 };
    bool ok = false;
    // version [0] v3
    unsigned char v3[] = { 0x02, 0x01, 0x02 };
    derRaw(&tbs, 0xa0, v3, 3);
    unsigned char serial[8]; sha256(pub, 64, (unsigned char[32]){ 0 }); for (int i = 0; i < 8; i++) serial[i] = pub[i];
    serial[0] &= 0x7f; if (!serial[0]) serial[0] = 1;
    derUInt(&tbs, serial, 8);
    derRaw(&alg, 0x06, OID_ECDSA_SHA256, sizeof OID_ECDSA_SHA256);
    derWrap(&tbs, 0x30, &alg);
    // 名前 CN=Hopla
    derRaw(&x, 0x06, OID_CN, sizeof OID_CN); derRaw(&x, 0x0c, "Hopla", 5);
    derWrap(&y, 0x30, &x); free(x.d); x = (B){ 0 };
    derWrap(&x, 0x31, &y); free(y.d); y = (B){ 0 };
    derWrap(&name, 0x30, &x); free(x.d); x = (B){ 0 };
    put(&tbs, name.d, name.len);
    // 有効期間 2025〜2075 (Google Play は 2033 年より先までを求める)
    derRaw(&t, 0x17, "250101000000Z", 13); derRaw(&t, 0x18, "20750101000000Z", 15);
    derWrap(&tbs, 0x30, &t);
    put(&tbs, name.d, name.len);
    spki(&tbs, pub);
    B tbsSeq = { 0 }; derWrap(&tbsSeq, 0x30, &tbs);
    unsigned char h[32]; sha256(tbsSeq.d, tbsSeq.len, h);
    B ds = { 0 };
    if (signHash(priv, h, &ds)) {
        put8(&sig, 0); put(&sig, ds.d, ds.len);
        put(&all, tbsSeq.d, tbsSeq.len);
        derWrap(&all, 0x30, &alg);
        derWrap(&all, 0x03, &sig);
        derWrap(cert, 0x30, &all);
        ok = true;
    }
    free(ds.d); free(tbsSeq.d); free(tbs.d); free(t.d); free(name.d); free(alg.d); free(sig.d); free(all.d);
    return ok;
}

// かぎのファイル: "HKEY" 秘密かぎ32 公開かぎ64 証明書の長さ(4) 証明書
// 読めた: 1 / 無い: 0 / こわれている: -1
static int readKeyFile(const char *path, unsigned char priv[32], unsigned char pub[64], B *cert) {
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    unsigned char h[4 + 32 + 64 + 4];
    bool ok = fread(h, 1, sizeof h, f) == sizeof h && memcmp(h, "HKEY", 4) == 0;
    if (ok) {
        uint32_t n = rd32(h + 100);
        memcpy(priv, h + 4, 32); memcpy(pub, h + 36, 64);
        if (n > 0 && n < 8192) {
            free(cert->d);
            cert->d = malloc(n); cert->cap = n;
            cert->len = fread(cert->d, 1, n, f);
            ok = cert->len == n;
        } else ok = false;
    }
    fclose(f);
    return ok ? 1 : -1;
}
static bool writeKeyFile(const char *path, const unsigned char priv[32], const unsigned char pub[64], const B *cert) {
    size_t len = 4 + 32 + 64 + 4 + cert->len;
    unsigned char *d = malloc(len);
    if (!d) return false;
    memcpy(d, "HKEY", 4); memcpy(d + 4, priv, 32); memcpy(d + 36, pub, 64); set32(d + 100, (uint32_t)cert->len);
    memcpy(d + 104, cert->d, cert->len);
    bool ok = plat_write_file(path, d, len) != 0;   // 一時ファイルに書いてから入れかえる (途中で止まっても半分にならない)
    free(d);
    return ok;
}
// かぎは消えると二度と上書きインストールできないので、同じ物を <path>.backup にも置く。
// 片方がこわれていても、もう片方から戻す
static bool loadOrMakeKey(const char *path, unsigned char priv[32], unsigned char pub[64], B *cert) {
    char bak[2100]; snprintf(bak, sizeof bak, "%s.backup", path);
    int m = readKeyFile(path, priv, pub, cert);
    if (m == 1) {
        unsigned char p2[32], q2[64]; B c2 = { 0 };
        if (readKeyFile(bak, p2, q2, &c2) != 1 || memcmp(p2, priv, 32) != 0) writeKeyFile(bak, priv, pub, cert);   // 予備が無い・違う: 作り直す
        free(c2.d);
        return true;
    }
    int b = readKeyFile(bak, priv, pub, cert);
    if (b == 1) { writeKeyFile(path, priv, pub, cert); return true; }   // 本体が無い・こわれた: 予備から戻す
    if (m == -1 || b == -1) return false;   // こわれたかぎを勝手に作り直すと、上書きインストールできなくなるので止める
    if (!uECC_make_key(pub, priv, uECC_secp256r1())) return false;
    if (!makeCert(priv, pub, cert)) return false;
    if (!writeKeyFile(path, priv, pub, cert)) return false;   // 残せないかぎで署名しない (次から上書きできなくなる)
    writeKeyFile(bak, priv, pub, cert);
    return true;
}

// ---------- AndroidManifest.xml (バイナリ XML) の文字を差しかえる ----------
static const char *TPL_PACKAGE = "com.hopla.template";
static const char *TPL_LABEL = "Hopla Game Template";

static void utf8to16(const char *s, B *o, size_t *units) {   // UTF-16LE に
    *units = 0;
    const unsigned char *p = (const unsigned char *)s;
    while (*p) {
        uint32_t c;
        if (*p < 0x80) c = *p++;
        else if ((*p & 0xe0) == 0xc0 && p[1]) { c = (uint32_t)(*p & 0x1f) << 6 | (p[1] & 0x3f); p += 2; }
        else if ((*p & 0xf0) == 0xe0 && p[1] && p[2]) { c = (uint32_t)(*p & 0x0f) << 12 | (uint32_t)(p[1] & 0x3f) << 6 | (p[2] & 0x3f); p += 3; }
        else if ((*p & 0xf8) == 0xf0 && p[1] && p[2] && p[3]) { c = (uint32_t)(*p & 0x07) << 18 | (uint32_t)(p[1] & 0x3f) << 12 | (uint32_t)(p[2] & 0x3f) << 6 | (p[3] & 0x3f); p += 4; }
        else { c = '?'; p++; }
        if (c >= 0x10000) { c -= 0x10000; put16(o, 0xd800 | (c >> 10)); put16(o, 0xdc00 | (c & 0x3ff)); *units += 2; }
        else { put16(o, c); *units += 1; }
    }
}
static size_t utf16chars(const char *s) { B t = { 0 }; size_t u; utf8to16(s, &t, &u); free(t.d); return u; }

// 文字列プールの i 番目を UTF-8 で取り出す (比べるだけなので ASCII の範囲で十分)
static bool poolGet(const unsigned char *pool, bool utf8, uint32_t strStart, uint32_t off, char *out, size_t cap) {
    const unsigned char *p = pool + strStart + off;
    size_t n = 0;
    if (utf8) {
        if (*p & 0x80) p += 2; else p += 1;          // UTF-16 での長さ
        size_t len = *p & 0x80 ? ((size_t)(p[0] & 0x7f) << 8 | p[1]) : p[0];
        p += *p & 0x80 ? 2 : 1;
        if (len >= cap) return false;
        memcpy(out, p, len); out[len] = 0;
        return true;
    }
    size_t len = rd16(p); p += 2;
    if (len & 0x8000) { len = (len & 0x7fff) << 16 | rd16(p); p += 2; }
    for (size_t i = 0; i < len && n + 1 < cap; i++) { uint32_t c = rd16(p + i * 2); out[n++] = c < 0x80 ? (char)c : '?'; }
    out[n] = 0;
    return true;
}

static bool patchManifest(const unsigned char *x, size_t n, const char *label, const char *package, B *out, char *err, size_t errCap) {
    if (n < 8 + 28 || rd16(x) != 0x0003) FAIL("AndroidManifest.xml が読めません");
    const unsigned char *sp = x + 8;
    if (rd16(sp) != 0x0001) FAIL("AndroidManifest.xml の文字列表がありません");
    uint32_t hdr = rd16(sp + 2), size = rd32(sp + 4), count = rd32(sp + 8), styles = rd32(sp + 12), flags = rd32(sp + 16), strStart = rd32(sp + 20);
    if (styles != 0 || 8 + (size_t)size > n || hdr != 28) FAIL("AndroidManifest.xml の形が想定と違います");
    bool utf8 = (flags & 0x100) != 0;
    // 文字列を全部作り直す (中身はそのまま、ひな形の文字だけ差しかえ)
    B data = { 0 }, offs = { 0 };
    for (uint32_t i = 0; i < count; i++) {
        uint32_t off = rd32(sp + hdr + i * 4);
        const unsigned char *p = sp + strStart + off;
        char s[256]; bool small = poolGet(sp, utf8, strStart, off, s, sizeof s);
        const char *rep = NULL;
        if (small && strcmp(s, TPL_PACKAGE) == 0) rep = package;
        else if (small && strcmp(s, TPL_LABEL) == 0) rep = label;
        put32(&offs, (uint32_t)data.len);
        if (!rep) {   // 元のまま写す
            size_t len;
            if (utf8) {
                const unsigned char *q = p; q += (*q & 0x80) ? 2 : 1;
                size_t bl = *q & 0x80 ? ((size_t)(q[0] & 0x7f) << 8 | q[1]) : q[0];
                q += *q & 0x80 ? 2 : 1;
                len = (size_t)(q - p) + bl + 1;
            } else {
                size_t u = rd16(p), h = 2;
                if (u & 0x8000) { u = (u & 0x7fff) << 16 | rd16(p + 2); h = 4; }
                len = h + u * 2 + 2;
            }
            put(&data, p, len);
        } else if (utf8) {
            size_t u = utf16chars(rep), bl = strlen(rep);
            if (u >= 0x80) { put8(&data, 0x80 | (unsigned)(u >> 8)); put8(&data, (unsigned)u & 0xff); } else put8(&data, (unsigned)u);
            if (bl >= 0x80) { put8(&data, 0x80 | (unsigned)(bl >> 8)); put8(&data, (unsigned)bl & 0xff); } else put8(&data, (unsigned)bl);
            put(&data, rep, bl); put8(&data, 0);
        } else {
            B t = { 0 }; size_t u; utf8to16(rep, &t, &u);
            if (u >= 0x8000) { put16(&data, 0x8000 | (unsigned)(u >> 16)); put16(&data, (unsigned)u & 0xffff); } else put16(&data, (unsigned)u);
            put(&data, t.d, t.len); put16(&data, 0); free(t.d);
        }
    }
    while (data.len % 4) put8(&data, 0);
    B pool = { 0 };
    put16(&pool, 0x0001); put16(&pool, 28);
    put32(&pool, (uint32_t)(28 + offs.len + data.len));
    put32(&pool, count); put32(&pool, 0); put32(&pool, flags);
    put32(&pool, (uint32_t)(28 + offs.len)); put32(&pool, 0);
    put(&pool, offs.d, offs.len); put(&pool, data.d, data.len);
    const unsigned char *rest = sp + size;
    size_t restLen = n - 8 - size;
    put16(out, 0x0003); put16(out, 8); put32(out, (uint32_t)(8 + pool.len + restLen));
    put(out, pool.d, pool.len); put(out, rest, restLen);
    free(data.d); free(offs.d); free(pool.d);
    return true;
fail:
    return false;
}

// 要素の属性 (数で持つ物) を書きかえる: 画面の向き・バージョン番号
static void patchAttrs(B *x, int orientation, int versionCode) {
    unsigned char *d = x->d; size_t n = x->len;
    if (n < 16) return;
    size_t p = 8 + rd32(d + 8 + 4);   // 文字列表の後ろ
    uint32_t *ids = NULL; size_t idN = 0;
    while (p + 8 <= n) {
        uint32_t type = rd16(d + p), hs = rd16(d + p + 2), sz = rd32(d + p + 4);
        if (sz < 8 || p + sz > n) break;
        if (type == 0x0180) { ids = (uint32_t *)(void *)(d + p + 8); idN = (sz - 8) / 4; }
        if (type == 0x0102 && hs >= 16) {
            const unsigned char *ext = d + p + 16;
            uint32_t aStart = rd16(ext + 8), aSize = rd16(ext + 10), aCount = rd16(ext + 12);
            for (uint32_t i = 0; i < aCount; i++) {
                unsigned char *a = d + p + 16 + aStart + i * aSize;
                if (a + 20 > d + n) break;
                uint32_t name = rd32(a + 4);
                uint32_t rid = 0;
                if (ids && name < idN) rid = rd32((const unsigned char *)&ids[name]);
                if (rid == 0x0101001e && orientation >= 0) { a[15] = 0x10; set32(a + 16, (uint32_t)orientation); set32(a + 8, 0xffffffffu); }
                if (rid == 0x0101021b && versionCode > 0) { a[15] = 0x10; set32(a + 16, (uint32_t)versionCode); set32(a + 8, 0xffffffffu); }
            }
        }
        p += sz;
    }
}

// ---------- zip ----------
typedef struct {
    char name[512];
    unsigned method;
    uint32_t crc, csize, usize;
    const unsigned char *data;    // 圧縮されたまま (ひな形から) か、そのまま (足す物)
    unsigned char *own;           // 自分で確保した物
} Ent;

static uint32_t crc32z(const unsigned char *d, size_t n) {
    static uint32_t t[256]; static int ready = 0;
    if (!ready) { for (uint32_t i = 0; i < 256; i++) { uint32_t c = i; for (int k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320u ^ (c >> 1) : c >> 1; t[i] = c; } ready = 1; }
    uint32_t c = 0xFFFFFFFFu;
    for (size_t i = 0; i < n; i++) c = t[(c ^ d[i]) & 255] ^ (c >> 8);
    return c ^ 0xFFFFFFFFu;
}

static int readTemplate(const unsigned char *z, size_t n, Ent **outE, char *err, size_t errCap) {
    Ent *E = NULL; int cnt = 0;
    if (n < 22) FAIL("ひな形の apk が短すぎます");
    size_t e = n - 22;
    while (e > 0 && rd32(z + e) != 0x06054b50) e--;
    if (rd32(z + e) != 0x06054b50) FAIL("ひな形の apk が zip ではありません");
    uint32_t total = rd16(z + e + 10), cdOff = rd32(z + e + 16);
    E = calloc(total ? total : 1, sizeof(Ent));
    size_t p = cdOff;
    for (uint32_t i = 0; i < total; i++) {
        if (p + 46 > n || rd32(z + p) != 0x02014b50) FAIL("ひな形の apk の目次がこわれています");
        Ent *t = &E[cnt];
        t->method = rd16(z + p + 10); t->crc = rd32(z + p + 16); t->csize = rd32(z + p + 20); t->usize = rd32(z + p + 24);
        uint32_t nl = rd16(z + p + 28), xl = rd16(z + p + 30), cl = rd16(z + p + 32), lo = rd32(z + p + 42);
        if (nl >= sizeof t->name || p + 46 + nl > n) FAIL("ひな形の apk の名前が長すぎます");
        memcpy(t->name, z + p + 46, nl); t->name[nl] = 0;
        p += 46 + nl + xl + cl;
        if ((size_t)lo + 30 > n || rd32(z + lo) != 0x04034b50) FAIL("ひな形の apk の中身がこわれています");
        size_t d = (size_t)lo + 30 + rd16(z + lo + 26) + rd16(z + lo + 28);
        if (d + t->csize > n) FAIL("ひな形の apk の中身が足りません");
        t->data = z + d;
        if (strncmp(t->name, "META-INF/", 9) == 0) continue;   // 古い署名は捨てる
        cnt++;
    }
    *outE = E;
    return cnt;
fail:
    free(E);
    return -1;
}

static void writeEntries(B *z, B *cd, Ent *E, int cnt) {
    for (int i = 0; i < cnt; i++) {
        Ent *t = &E[i];
        size_t nl = strlen(t->name);
        uint32_t off = (uint32_t)z->len;
        // そのまま入れる物は 4 バイト (.so は 16KB) の区切りにそろえる (resources.arsc は必須)
        size_t align = t->method == 0 ? (nl > 3 && strcmp(t->name + nl - 3, ".so") == 0 ? 16384 : 4) : 1;
        size_t pad = 0;
        if (align > 1) { size_t dataAt = z->len + 30 + nl; pad = (align - dataAt % align) % align; }
        put32(z, 0x04034b50); put16(z, t->method == 0 ? 10 : 20); put16(z, 0x0800); put16(z, t->method);
        put16(z, 0); put16(z, 0x21);
        put32(z, t->crc); put32(z, t->csize); put32(z, t->usize); put16(z, (unsigned)nl); put16(z, (unsigned)pad);
        put(z, t->name, nl);
        for (size_t k = 0; k < pad; k++) put8(z, 0);
        put(z, t->data, t->csize);
        put32(cd, 0x02014b50); put16(cd, t->method == 0 ? 10 : 20); put16(cd, t->method == 0 ? 10 : 20); put16(cd, 0x0800); put16(cd, t->method);
        put16(cd, 0); put16(cd, 0x21);
        put32(cd, t->crc); put32(cd, t->csize); put32(cd, t->usize); put16(cd, (unsigned)nl);
        put16(cd, 0); put16(cd, 0); put16(cd, 0); put16(cd, 0); put32(cd, 0); put32(cd, off);
        put(cd, t->name, nl);
    }
}

// ---------- APK 署名 v2 ----------
static void chunkDigests(const unsigned char *d, size_t n, B *all, uint32_t *chunks) {
    for (size_t o = 0; o < n || (n == 0 && o == 0); o += 1048576) {
        if (n == 0) break;
        size_t k = n - o < 1048576 ? n - o : 1048576;
        Sha s; shaInit(&s);
        unsigned char h[5] = { 0xa5 }; set32(h + 1, (uint32_t)k);
        shaAdd(&s, h, 5); shaAdd(&s, d + o, k);
        unsigned char out[32]; shaEnd(&s, out);
        put(all, out, 32); (*chunks)++;
    }
}

static bool signV2(const unsigned char *entries, size_t entLen, const unsigned char *cd, size_t cdLen, unsigned char *eocd, size_t eocdLen,
                   const unsigned char priv[32], const unsigned char pub[64], const B *cert, B *block) {
    // 中身の要約 (3つの部分を 1MB ずつ)
    set32(eocd + 16, (uint32_t)entLen);   // 要約では 目次の場所 = 署名ブロックの場所
    B all = { 0 }; uint32_t chunks = 0;
    chunkDigests(entries, entLen, &all, &chunks);
    chunkDigests(cd, cdLen, &all, &chunks);
    chunkDigests(eocd, eocdLen, &all, &chunks);
    Sha s; shaInit(&s);
    unsigned char h[5] = { 0x5a }; set32(h + 1, chunks);
    shaAdd(&s, h, 5); shaAdd(&s, all.d, all.len);
    unsigned char digest[32]; shaEnd(&s, digest);
    free(all.d);

    const uint32_t ALG = 0x0201;   // ECDSA with SHA2-256
    B dg = { 0 }, dgs = { 0 }, certs = { 0 }, c1 = { 0 }, attrs = { 0 }, signedData = { 0 };
    put32(&dg, ALG); put32(&dg, 32); put(&dg, digest, 32);
    putLen(&dgs, &dg);
    putLen(&certs, cert);
    putLen(&signedData, &dgs); putLen(&signedData, &certs); putLen(&signedData, &attrs);
    (void)c1;
    unsigned char sh[32]; sha256(signedData.d, signedData.len, sh);
    B sig = { 0 }, sigEnt = { 0 }, sigs = { 0 }, pk = { 0 }, signer = { 0 }, signers = { 0 }, value = { 0 };
    bool ok = signHash(priv, sh, &sig);
    if (ok) {
        put32(&sigEnt, ALG); putLen(&sigEnt, &sig);
        putLen(&sigs, &sigEnt);
        spki(&pk, pub);
        putLen(&signer, &signedData); putLen(&signer, &sigs); putLen(&signer, &pk);
        putLen(&signers, &signer);
        put(&value, signers.d, signers.len);   // v2 の値 = 長さ付きの signer の並び
        B v2 = { 0 }; putLen(&v2, &signers);
        // ブロック: [大きさ8] [長さ8 ID4 値]... [大きさ8] "APK Sig Block 42"
        uint64_t pairLen = 4 + v2.len;
        uint64_t size = 8 + pairLen + 8 + 16;
        put64(block, size);
        put64(block, pairLen); put32(block, 0x7109871a); put(block, v2.d, v2.len);
        put64(block, size);
        put(block, "APK Sig Block 42", 16);
        free(v2.d);
    }
    free(dg.d); free(dgs.d); free(certs.d); free(attrs.d); free(signedData.d);
    free(sig.d); free(sigEnt.d); free(sigs.d); free(pk.d); free(signer.d); free(signers.d); free(value.d);
    return ok;
}

bool apk_build(const unsigned char *tmpl, size_t tmplLen, const ApkFile *add, int addN,
               const char *label, const char *package, int orientation, int versionCode, const char *keyPath,
               unsigned char **out, size_t *outLen, char *err, size_t errCap) {
    Ent *E = NULL; int cnt = -1;
    B z = { 0 }, cd = { 0 }, eocd = { 0 }, block = { 0 }, cert = { 0 }, mani = { 0 }, res = { 0 };
    unsigned char priv[32], pub[64];
    cnt = readTemplate(tmpl, tmplLen, &E, err, errCap);
    if (cnt < 0) goto fail;
    E = realloc(E, sizeof(Ent) * (size_t)(cnt + addN + 1));
    // アプリ名と ID
    for (int i = 0; i < cnt; i++) if (strcmp(E[i].name, "AndroidManifest.xml") == 0) {
        if (E[i].method != 0) FAIL("ひな形の AndroidManifest.xml が圧縮されています");
        if (!patchManifest(E[i].data, E[i].csize, label, package, &mani, err, errCap)) goto fail;
        patchAttrs(&mani, orientation, versionCode);
        E[i].own = mani.d; mani.d = NULL;
        E[i].data = E[i].own; E[i].csize = E[i].usize = (uint32_t)mani.len;
        E[i].crc = crc32z(E[i].data, mani.len);
    }
    // ゲームのファイルを足す・差しかえる (圧縮しないで入れる)
    for (int a = 0; a < addN; a++) {
        Ent *t = NULL;
        for (int i = 0; i < cnt; i++) if (strcmp(E[i].name, add[a].name) == 0) t = &E[i];
        if (!t) { t = &E[cnt++]; memset(t, 0, sizeof *t); snprintf(t->name, sizeof t->name, "%s", add[a].name); }
        if (t->own) { free(t->own); t->own = NULL; }
        t->method = 0; t->data = add[a].data; t->csize = t->usize = (uint32_t)add[a].len;
        t->crc = crc32z(add[a].data, add[a].len);
    }
    writeEntries(&z, &cd, E, cnt);
    put32(&eocd, 0x06054b50); put16(&eocd, 0); put16(&eocd, 0); put16(&eocd, (unsigned)cnt); put16(&eocd, (unsigned)cnt);
    put32(&eocd, (uint32_t)cd.len); put32(&eocd, (uint32_t)z.len); put16(&eocd, 0);
    if (!loadOrMakeKey(keyPath, priv, pub, &cert)) FAIL("署名のかぎ (%s) が読めないか、作れません", keyPath);
    if (!signV2(z.d, z.len, cd.d, cd.len, eocd.d, eocd.len, priv, pub, &cert, &block)) FAIL("署名に失敗しました");
    set32(eocd.d + 16, (uint32_t)(z.len + block.len));   // 目次の場所は署名ブロックの後ろ
    put(&res, z.d, z.len); put(&res, block.d, block.len); put(&res, cd.d, cd.len); put(&res, eocd.d, eocd.len);
    *out = res.d; *outLen = res.len; res.d = NULL;
    for (int i = 0; i < cnt; i++) free(E[i].own);
    free(E); free(z.d); free(cd.d); free(eocd.d); free(block.d); free(cert.d);
    return true;
fail:
    if (E && cnt > 0) for (int i = 0; i < cnt; i++) free(E[i].own);
    free(E); free(z.d); free(cd.d); free(eocd.d); free(block.d); free(cert.d); free(mani.d); free(res.d);
    return false;
}

void apk_package_from_title(const char *title, char *out, size_t cap) {
    char w[40]; size_t n = 0;
    for (const unsigned char *p = (const unsigned char *)title; *p && n < sizeof w - 1; p++) {
        if (*p >= 'A' && *p <= 'Z') w[n++] = (char)(*p - 'A' + 'a');
        else if ((*p >= 'a' && *p <= 'z') || (*p >= '0' && *p <= '9')) w[n++] = (char)*p;
    }
    w[n] = 0;
    if (!n || (w[0] >= '0' && w[0] <= '9')) {   // 日本語だけの題名など: 題名から作った番号で
        unsigned char h[32]; sha256(title, strlen(title), h);
        snprintf(w, sizeof w, "g%02x%02x%02x%02x", h[0], h[1], h[2], h[3]);
    }
    snprintf(out, cap, "com.hopla.game.%s", w);
}
