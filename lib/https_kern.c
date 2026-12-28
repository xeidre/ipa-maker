#include "https_kern.h"
#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
#include "mbedtls/ctr_drbg.h"
#include "mbedtls/entropy.h"
#include "mbedtls/error.h"
#include "mbedtls/platform_time.h"
#include "mbedtls/ssl.h"
#include "mbedtls/x509_crt.h"
#include "psa/crypto.h"

#define WACHT_MS 60000
#define MAX_HEADERS 65536

mbedtls_ms_time_t mbedtls_ms_time(void) {
  struct timeval t; gettimeofday(&t, NULL);
  return (mbedtls_ms_time_t)t.tv_sec * 1000 + t.tv_usec / 1000;
}

typedef struct {
  int fd, tls;
  mbedtls_ssl_context ssl; mbedtls_ssl_config conf; mbedtls_x509_crt ca;
  mbedtls_entropy_context ent; mbedtls_ctr_drbg_context rng;
  char buf[16384]; size_t pos, len;
} conn;

static pthread_once_t eenmalig = PTHREAD_ONCE_INIT;
static void begin(void) { signal(SIGPIPE, SIG_IGN); psa_crypto_init(); }

static int wacht(int fd, short ev, int ms) {
  struct pollfd p = { fd, ev, 0 }; int r;
  do r = poll(&p, 1, ms); while (r < 0 && errno == EINTR);
  return r > 0;
}
static int bio_send(void *c, const unsigned char *b, size_t n) {
  int fd = ((conn *)c)->fd;
  for (;;) {
    ssize_t r = send(fd, b, n, 0);
    if (r >= 0) return (int)r;
    if (errno == EINTR) continue;
    if ((errno == EAGAIN || errno == EWOULDBLOCK) && wacht(fd, POLLOUT, WACHT_MS)) continue;
    return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
  }
}
static int bio_recv(void *c, unsigned char *b, size_t n) {
  int fd = ((conn *)c)->fd;
  for (;;) {
    ssize_t r = recv(fd, b, n, 0);
    if (r >= 0) return (int)r;
    if (errno == EINTR) continue;
    if (errno == EAGAIN || errno == EWOULDBLOCK) {
      if (wacht(fd, POLLIN, WACHT_MS)) continue;
      return MBEDTLS_ERR_SSL_TIMEOUT;
    }
    return MBEDTLS_ERR_SSL_INTERNAL_ERROR;
  }
}
static int verbind(const char *host, const char *port, char *err, size_t en) {
  struct addrinfo h, *l = NULL, *a; memset(&h, 0, sizeof h);
  h.ai_socktype = SOCK_STREAM; h.ai_family = AF_UNSPEC;
  if (getaddrinfo(host, port, &h, &l)) { snprintf(err, en, "Geen internet, of %s bestaat niet", host); return -1; }
  int fd = -1;
  for (a = l; a; a = a->ai_next) {
    fd = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
    if (fd < 0) continue;
    fcntl(fd, F_SETFL, fcntl(fd, F_GETFL, 0) | O_NONBLOCK);
    int een = 1; setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &een, sizeof een);
    if (connect(fd, a->ai_addr, a->ai_addrlen) == 0) break;
    if (errno == EINPROGRESS && wacht(fd, POLLOUT, 15000)) {
      int e = 0; socklen_t el = sizeof e; getsockopt(fd, SOL_SOCKET, SO_ERROR, &e, &el);
      if (!e) break;
    }
    close(fd); fd = -1;
  }
  freeaddrinfo(l);
  if (fd < 0) snprintf(err, en, "Kan %s niet bereiken", host);
  return fd;
}
static int schrijf(conn *c, const void *d, size_t n) {
  const unsigned char *p = d;
  while (n) {
    int r = c->tls ? mbedtls_ssl_write(&c->ssl, p, n) : bio_send(c, p, n);
    if (r == MBEDTLS_ERR_SSL_WANT_READ || r == MBEDTLS_ERR_SSL_WANT_WRITE) continue;
    if (r <= 0) return -1;
    p += r; n -= (size_t)r;
  }
  return 0;
}
// 1 = gegevens in buf, 0 = einde, -1 = fout
static int vul(conn *c) {
  if (c->pos < c->len) return 1;
  int r;
  do r = c->tls ? mbedtls_ssl_read(&c->ssl, (unsigned char *)c->buf, sizeof c->buf)
                : bio_recv(c, (unsigned char *)c->buf, sizeof c->buf);
  while (r == MBEDTLS_ERR_SSL_WANT_READ || r == MBEDTLS_ERR_SSL_WANT_WRITE
         || r == MBEDTLS_ERR_SSL_RECEIVED_NEW_SESSION_TICKET);
  if (r == 0 || r == MBEDTLS_ERR_SSL_PEER_CLOSE_NOTIFY || r == MBEDTLS_ERR_SSL_CONN_EOF) return 0;
  if (r < 0) return -1;
  c->pos = 0; c->len = (size_t)r; return 1;
}
static int regel(conn *c, char *o, size_t n) { // leest tot en met \n, zonder regeleinde
  size_t i = 0;
  for (;;) {
    if (vul(c) != 1) return -1;
    char k = c->buf[c->pos++];
    if (k == '\n') { if (i && o[i - 1] == '\r') i--; o[i] = 0; return (int)i; }
    if (i + 1 >= n) return -1;
    o[i++] = k;
  }
}
static int geef(conn *c, long long n, https_sink s, void *x, int st, long long tot) { // n < 0: tot het einde
  while (n) {
    int r = vul(c);
    if (r == 0 && n < 0) return 0;
    if (r != 1) return -1;
    size_t k = c->len - c->pos; if (n > 0 && (long long)k > n) k = (size_t)n;
    if (s && s(x, st, c->buf + c->pos, k, tot)) return -2;
    c->pos += k; if (n > 0) n -= (long long)k;
  }
  return 0;
}
static char *zoek_header(const char *h, const char *naam) {
  size_t n = strlen(naam);
  while (h && *h) {
    const char *e = strstr(h, "\r\n"); if (!e) break;
    if (!strncasecmp(h, naam, n) && h[n] == ':') {
      const char *v = h + n + 1; while (*v == ' ' || *v == '\t') v++;
      char *r = malloc((size_t)(e - v) + 1); if (!r) return NULL;
      memcpy(r, v, (size_t)(e - v)); r[e - v] = 0; return r;
    }
    h = e + 2;
  }
  return NULL;
}
typedef struct { int tls; char host[256], port[6]; const char *pad; } adres;
static int ontleed(const char *u, adres *a) {
  if (!strncasecmp(u, "https://", 8)) { a->tls = 1; u += 8; }
  else if (!strncasecmp(u, "http://", 7)) { a->tls = 0; u += 7; }
  else return -1;
  size_t n = strcspn(u, "/?#"), h = n;
  if (memchr(u, '@', n)) return -1;
  strcpy(a->port, a->tls ? "443" : "80");
  const char *d = memchr(u, ':', n);
  if (d) {
    h = (size_t)(d - u); size_t p = n - h - 1;
    if (!p || p > 5) return -1;
    memcpy(a->port, d + 1, p); a->port[p] = 0;
    if (strspn(a->port, "0123456789") != p) return -1;
  }
  if (!h || h >= sizeof a->host) return -1;
  memcpy(a->host, u, h); a->host[h] = 0; a->pad = u + n;
  for (const char *q = u; *q; q++) if ((unsigned char)*q <= ' ') return -1;
  return 0;
}
static char *zonder_auth(const char *h) {
  char *r = malloc(strlen(h) + 1), *w = r; if (!r) return NULL;
  while (*h) {
    const char *e = strstr(h, "\r\n"); size_t n = e ? (size_t)(e - h) + 2 : strlen(h);
    if (strncasecmp(h, "authorization:", 14) && strncasecmp(h, "cookie:", 7)) { memcpy(w, h, n); w += n; }
    h += n;
  }
  *w = 0; return r;
}
static void sluit(conn *c) {
  if (c->tls) { if (c->fd >= 0) mbedtls_ssl_close_notify(&c->ssl);
    mbedtls_ssl_free(&c->ssl); mbedtls_ssl_config_free(&c->conf); mbedtls_x509_crt_free(&c->ca);
    mbedtls_ctr_drbg_free(&c->rng); mbedtls_entropy_free(&c->ent); }
  if (c->fd >= 0) close(c->fd);
  free(c);
}
// Geeft 0 klaar, 1 doorverwijzing (nieuw adres in *naar), -1 fout
static int een_keer(const char *m, const char *url, const char *hd, const void *body, size_t bl,
                    const unsigned char *ca, size_t cl, https_sink sink, void *x, https_result *res, char **naar) {
  adres a; char *E = res->error; size_t EN = sizeof res->error;
  if (ontleed(url, &a)) { snprintf(E, EN, "Ongeldig adres"); return -1; }
  conn *c = calloc(1, sizeof *c); if (!c) { snprintf(E, EN, "Te weinig geheugen"); return -1; }
  int uit = -1, r; char *vz = NULL, *hs = NULL;
  if (a.tls) {
    c->tls = 1; mbedtls_ssl_init(&c->ssl); mbedtls_ssl_config_init(&c->conf); mbedtls_x509_crt_init(&c->ca);
    mbedtls_ctr_drbg_init(&c->rng); mbedtls_entropy_init(&c->ent);
  }
  c->fd = verbind(a.host, a.port, E, EN);
  if (c->fd < 0) goto einde;
  if (a.tls) {
    if (mbedtls_ctr_drbg_seed(&c->rng, mbedtls_entropy_func, &c->ent, NULL, 0)
        || mbedtls_x509_crt_parse(&c->ca, ca, cl) < 0
        || mbedtls_ssl_config_defaults(&c->conf, MBEDTLS_SSL_IS_CLIENT, MBEDTLS_SSL_TRANSPORT_STREAM, MBEDTLS_SSL_PRESET_DEFAULT)) {
      snprintf(E, EN, "Beveiliging kon niet starten"); goto einde;
    }
    mbedtls_ssl_conf_authmode(&c->conf, MBEDTLS_SSL_VERIFY_REQUIRED);
    mbedtls_ssl_conf_ca_chain(&c->conf, &c->ca, NULL);
    mbedtls_ssl_conf_rng(&c->conf, mbedtls_ctr_drbg_random, &c->rng);
    if (mbedtls_ssl_setup(&c->ssl, &c->conf) || mbedtls_ssl_set_hostname(&c->ssl, a.host)) { snprintf(E, EN, "Beveiliging kon niet starten"); goto einde; }
    mbedtls_ssl_set_bio(&c->ssl, c, bio_send, bio_recv, NULL);
    do r = mbedtls_ssl_handshake(&c->ssl); while (r == MBEDTLS_ERR_SSL_WANT_READ || r == MBEDTLS_ERR_SSL_WANT_WRITE);
    if (r) {
      uint32_t v = mbedtls_ssl_get_verify_result(&c->ssl);
      if (r == MBEDTLS_ERR_X509_CERT_VERIFY_FAILED && (v & (MBEDTLS_X509_BADCERT_EXPIRED | MBEDTLS_X509_BADCERT_FUTURE)))
        snprintf(E, EN, "Certificaat van %s is niet geldig op deze datum. Staat de datum van je iPad juist?", a.host);
      else if (r == MBEDTLS_ERR_X509_CERT_VERIFY_FAILED) snprintf(E, EN, "%s heeft geen vertrouwd certificaat", a.host);
      else snprintf(E, EN, "Beveiligde verbinding met %s mislukt (-0x%04x)", a.host, (unsigned)-r);
      goto einde;
    }
  }
  {
    size_t vn = strlen(m) + strlen(a.pad) + strlen(hd) + strlen(a.host) + 200;
    vz = malloc(vn); if (!vz) goto einde;
    const char *hek = strchr(a.pad, '#'); int pl = hek ? (int)(hek - a.pad) : (int)strlen(a.pad);
    int std = !strcmp(a.port, a.tls ? "443" : "80");
    int n = snprintf(vz, vn, "%s %s%.*s HTTP/1.1\r\nHost: %s%s%s\r\nConnection: close\r\nAccept-Encoding: identity\r\n%s",
                     m, *a.pad == '/' ? "" : "/", pl, a.pad, a.host, std ? "" : ":", std ? "" : a.port, hd);
    if (bl || !strcmp(m, "POST") || !strcmp(m, "PUT") || !strcmp(m, "PATCH")) n += snprintf(vz + n, vn - (size_t)n, "Content-Length: %zu\r\n", bl);
    n += snprintf(vz + n, vn - (size_t)n, "\r\n");
    if (schrijf(c, vz, (size_t)n) || (bl && schrijf(c, body, bl))) { snprintf(E, EN, "Versturen mislukt"); goto einde; }
  }
  hs = malloc(MAX_HEADERS); if (!hs) goto einde;
  {
    char l[16384]; int st;
    do {
      if (regel(c, l, sizeof l) < 0 || sscanf(l, "HTTP/%*s %d", &st) != 1) { snprintf(E, EN, "%s gaf geen geldig antwoord", a.host); goto einde; }
      size_t hn = 0; hs[0] = 0;
      while ((r = regel(c, l, sizeof l)) > 0) {
        if (hn + (size_t)r + 3 > MAX_HEADERS) { r = -1; break; }
        memcpy(hs + hn, l, (size_t)r); memcpy(hs + hn + r, "\r\n", 3); hn += (size_t)r + 2;
      }
      if (r < 0) { snprintf(E, EN, "Verbinding verbroken"); goto einde; }
    } while (st >= 100 && st < 200);
    if (st == 301 || st == 302 || st == 303 || st == 307 || st == 308) {
      char *loc = zoek_header(hs, "Location");
      if (loc) {
        if (strstr(loc, "://")) *naar = loc;
        else {
          size_t n = strlen(loc) + strlen(url) + 20; char *v = malloc(n); if (!v) { free(loc); goto einde; }
          const char *basis = a.tls ? "https" : "http";
          if (!strncmp(loc, "//", 2)) snprintf(v, n, "%s:%s", basis, loc);
          else if (*loc == '/') snprintf(v, n, "%s://%s:%s%s", basis, a.host, a.port, loc);
          else { int pl = (int)strcspn(a.pad, "?#"); while (pl > 0 && a.pad[pl - 1] != '/') pl--;
                 snprintf(v, n, "%s://%s:%s%.*s%s%s", basis, a.host, a.port, pl, a.pad, pl ? "" : "/", loc); }
          free(loc); *naar = v;
        }
        res->status = st; uit = 1; goto einde;
      }
    }
    res->status = st; free(res->headers); res->headers = hs;
    char *te = zoek_header(hs, "Transfer-Encoding"), *le = zoek_header(hs, "Content-Length");
    if (!strcmp(m, "HEAD") || st == 204 || st == 304) r = 0;
    else if (te && strcasestr(te, "chunked")) {
      for (;;) {
        if (regel(c, l, sizeof l) < 0) { r = -1; break; }
        char *ep; long long k = strtoll(l, &ep, 16);
        if (ep == l || k < 0) { r = -1; break; }
        if (!k) { while ((r = regel(c, l, sizeof l)) > 0) {} r = 0; break; }
        if ((r = geef(c, k, sink, x, st, -1))) break;
        if (regel(c, l, sizeof l) != 0) { r = -1; break; }
      }
    } else { long long k = le ? strtoll(le, NULL, 10) : -1; r = geef(c, k < 0 ? -1 : k, sink, x, st, k); }
    free(te); free(le); hs = NULL;
    if (r) { snprintf(E, EN, r == -2 ? "Gestopt" : "Verbinding verbroken tijdens het laden"); goto einde; }
    uit = 0;
  }
einde:
  free(vz); free(hs); sluit(c); return uit;
}
int https_request(const char *m, const char *url, const char *hd, const void *body, size_t bl,
                  const unsigned char *ca, size_t cl, https_sink sink, void *x, https_result *res) {
  pthread_once(&eenmalig, begin); memset(res, 0, sizeof *res);
  char *u = strdup(url), *h = strdup(hd ? hd : ""); int r = -1;
  for (int i = 0; u && h && i < 6; i++) {
    char *naar = NULL;
    r = een_keer(m, u, h, body, bl, ca, cl, sink, x, res, &naar);
    if (r != 1) break;
    adres oud, nw;
    if (ontleed(u, &oud) || ontleed(naar, &nw) || (oud.tls && !nw.tls)) { snprintf(res->error, sizeof res->error, "Onveilige doorverwijzing"); free(naar); r = -1; break; }
    if (strcasecmp(oud.host, nw.host) || strcmp(oud.port, nw.port)) { char *z = zonder_auth(h); free(h); h = z; }
    if (strcmp(m, "HEAD") && strcmp(m, "GET") && res->status < 307) { m = "GET"; body = NULL; bl = 0; }
    free(u); u = naar;
  }
  free(u); free(h);
  if (r == 1) { snprintf(res->error, sizeof res->error, "Te veel doorverwijzingen"); r = -1; }
  if (r && !res->error[0]) snprintf(res->error, sizeof res->error, "Verbinding mislukt");
  return r;
}
void https_free(https_result *r) { free(r->headers); r->headers = NULL; }
