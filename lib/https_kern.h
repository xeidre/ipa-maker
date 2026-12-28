// Kleine HTTP(S)-client met eigen, moderne TLS (1.2 en 1.3). Werkt ook waar iOS 8 zelf te oud voor is.
#ifndef HTTPS_H
#define HTTPS_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
  int status;            // HTTP-status, 0 bij een verbindingsfout
  char *headers;         // ruwe antwoordheaders
  char error[200];       // leeg als er geen fout is
} https_result;
// Krijgt de inhoud in stukken. total is -1 als de grootte onbekend is. Geef iets anders dan 0 terug om te stoppen.
typedef int (*https_sink)(void *ctx, int status, const void *data, size_t len, long long total);
// ca_pem: PEM-tekst met vertrouwde certificaten, ca_len is inclusief de afsluitende nul.
// headers: regels "Naam: waarde\r\n". Geeft 0 bij een volledig antwoord (ook bij status 404 e.d.).
int https_request(const char *method, const char *url, const char *headers, const void *body, size_t body_len,
                  const unsigned char *ca_pem, size_t ca_len, https_sink sink, void *ctx, https_result *res);
void https_free(https_result *res);
#ifdef __cplusplus
}
#endif
#endif
