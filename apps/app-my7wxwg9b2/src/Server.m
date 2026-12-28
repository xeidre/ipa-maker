#import "Server.h"
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <ifaddrs.h>
#import <net/if.h>
#import <unistd.h>

static NSDictionary *Velden(NSString *s) {
  NSMutableDictionary *d = [NSMutableDictionary dictionary];
  for (NSString *deel in [s componentsSeparatedByString:@"&"]) {
    NSRange r = [deel rangeOfString:@"="]; if (r.location == NSNotFound) continue;
    NSString *w = [[deel substringFromIndex:r.location + 1] stringByReplacingOccurrencesOfString:@"+" withString:@" "];
    d[[deel substringToIndex:r.location]] = [w stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: @"";
  }
  return d;
}
static void Stuur(int s, NSString *html, NSString *naar) {
  NSData *body = [(html ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
  NSString *kop = naar ? [NSString stringWithFormat:@"HTTP/1.1 302 Found\r\nLocation: %@\r\nContent-Length: 0\r\nConnection: close\r\n\r\n", naar]
    : [NSString stringWithFormat:@"HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nContent-Length: %lu\r\nConnection: close\r\n\r\n", (unsigned long)body.length];
  NSMutableData *alles = [[kop dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
  if (!naar) [alles appendData:body];
  const char *p = alles.bytes; size_t rest = alles.length;
  while (rest) { ssize_t n = send(s, p, rest, 0); if (n <= 0) break; p += n; rest -= n; }
  close(s);
}

@implementation Server { int _luister; BOOL _open; }
+ (NSString *)wifiAdres {
  struct ifaddrs *lijst, *i; NSString *r = nil;
  if (getifaddrs(&lijst)) return nil;
  for (i = lijst; i; i = i->ifa_next) {
    if (!i->ifa_addr || i->ifa_addr->sa_family != AF_INET || !(i->ifa_flags & IFF_UP)) continue;
    if (strcmp(i->ifa_name, "en0")) continue;
    char b[INET_ADDRSTRLEN];
    inet_ntop(AF_INET, &((struct sockaddr_in *)i->ifa_addr)->sin_addr, b, sizeof b);
    r = [NSString stringWithUTF8String:b];
  }
  freeifaddrs(lijst);
  return r;
}
- (BOOL)start:(int)poort verzoek:(void (^)(NSString *, NSDictionary *, void (^)(NSString *, NSString *)))verzoek {
  int s = socket(AF_INET, SOCK_STREAM, 0); if (s < 0) return NO;
  int een = 1; setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &een, sizeof een);
  struct sockaddr_in a = {0}; a.sin_len = sizeof a; a.sin_family = AF_INET; a.sin_port = htons(poort); a.sin_addr.s_addr = htonl(INADDR_ANY);
  if (bind(s, (struct sockaddr *)&a, sizeof a) || listen(s, 8)) { close(s); return NO; }
  _luister = s; _open = YES;
  void (^v)(NSString *, NSDictionary *, void (^)(NSString *, NSString *)) = [verzoek copy];
  dispatch_async(dispatch_get_global_queue(0, 0), ^{
    for (;;) {
      int c = accept(s, NULL, NULL);
      if (c < 0) break;
      int ja = 1; setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &ja, sizeof ja);
      struct timeval t = {15, 0}; setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &t, sizeof t);
      dispatch_async(dispatch_get_global_queue(0, 0), ^{ [Server behandel:c verzoek:v]; });
    }
  });
  return YES;
}
+ (void)behandel:(int)c verzoek:(void (^)(NSString *, NSDictionary *, void (^)(NSString *, NSString *)))v {
  NSMutableData *d = [NSMutableData data]; char buf[2048];
  NSData *scheiding = [@"\r\n\r\n" dataUsingEncoding:NSASCIIStringEncoding];
  NSString *kop = nil, *body = @"";
  while (d.length < 32768) {
    ssize_t n = recv(c, buf, sizeof buf, 0); if (n <= 0) break;
    [d appendBytes:buf length:n];
    NSRange r = [d rangeOfData:scheiding options:0 range:NSMakeRange(0, d.length)];
    if (r.location == NSNotFound) continue;
    NSString *k = [[NSString alloc] initWithData:[d subdataWithRange:NSMakeRange(0, r.location)] encoding:NSISOLatin1StringEncoding];
    int lengte = 0;
    NSRange cl = [k.lowercaseString rangeOfString:@"content-length:"];
    if (cl.location != NSNotFound) lengte = MAX(0, [[k substringFromIndex:NSMaxRange(cl)] intValue]);
    if (lengte > 32768) break;
    if (d.length - NSMaxRange(r) < (NSUInteger)lengte) continue;
    kop = k;
    body = [[NSString alloc] initWithData:[d subdataWithRange:NSMakeRange(NSMaxRange(r), lengte)] encoding:NSUTF8StringEncoding] ?: @"";
    break;
  }
  NSArray *eerste = [[[kop componentsSeparatedByString:@"\r\n"] firstObject] componentsSeparatedByString:@" "];
  if (eerste.count < 2) { close(c); return; }
  NSString *url = eerste[1], *pad = url, *vraag = @"";
  NSRange q = [url rangeOfString:@"?"];
  if (q.location != NSNotFound) { pad = [url substringToIndex:q.location]; vraag = [url substringFromIndex:q.location + 1]; }
  NSDictionary *velden = Velden([eerste[0] isEqual:@"POST"] ? body : vraag);
  dispatch_async(dispatch_get_main_queue(), ^{
    v(pad, velden, ^(NSString *html, NSString *naar) {
      dispatch_async(dispatch_get_global_queue(0, 0), ^{ Stuur(c, html, naar); });
    });
  });
}
- (void)stop {
  if (!_open) return;
  _open = NO;
  shutdown(_luister, SHUT_RDWR); close(_luister);
}
- (void)dealloc { [self stop]; }
@end
