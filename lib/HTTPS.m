#import "HTTPS.h"
#include "https_kern.h"
// Voor @available(): dit toestel draait 8.4
int32_t __isPlatformVersionAtLeast(uint32_t p, uint32_t maj, uint32_t min, uint32_t sub);
int32_t __isPlatformVersionAtLeast(uint32_t p, uint32_t maj, uint32_t min, uint32_t sub) { return maj < 8 || (maj == 8 && min <= 4); }
int32_t __isOSVersionAtLeast(int32_t maj, int32_t min, int32_t sub);
int32_t __isOSVersionAtLeast(int32_t maj, int32_t min, int32_t sub) { return maj < 8 || (maj == 8 && min <= 4); }

@implementation HTTPSAntwoord
- (NSString *)tekst {
  if (!self.data) return @"";
  return [[NSString alloc] initWithData:self.data encoding:NSUTF8StringEncoding]
      ?: [[NSString alloc] initWithData:self.data encoding:NSISOLatin1StringEncoding];
}
- (id)json { return self.data.length ? [NSJSONSerialization JSONObjectWithData:self.data options:NSJSONReadingAllowFragments error:NULL] : nil; }
@end

@interface HTTPSOntvanger : NSObject
@property (nonatomic, strong) NSMutableData *data;
@property (nonatomic, strong) NSFileHandle *bestand;
@property (nonatomic, copy) void (^voortgang)(double);
@property (nonatomic) long long ontvangen;
@property (nonatomic) CFAbsoluteTime laatst;
@end
@implementation HTTPSOntvanger
@end

static int ontvang(void *ctx, int status, const void *d, size_t n, long long totaal) {
  @autoreleasepool {
    HTTPSOntvanger *o = (__bridge HTTPSOntvanger *)ctx;
    if (o.bestand && status >= 200 && status < 300) {
      @try { [o.bestand writeData:[NSData dataWithBytesNoCopy:(void *)d length:n freeWhenDone:NO]]; }
      @catch (NSException *e) { return 1; }
    } else [o.data appendBytes:d length:n];
    o.ontvangen += (long long)n;
    CFAbsoluteTime nu = CFAbsoluteTimeGetCurrent();
    if (o.voortgang && (nu - o.laatst > 0.15 || o.ontvangen == totaal)) {
      o.laatst = nu; double deel = totaal > 0 ? (double)o.ontvangen / totaal : -1; void (^v)(double) = o.voortgang;
      dispatch_async(dispatch_get_main_queue(), ^{ v(deel); });
    }
  }
  return 0;
}
@implementation HTTPS
+ (NSData *)certificaten {
  static NSData *d; static dispatch_once_t t;
  dispatch_once(&t, ^{
    NSMutableData *m = [NSMutableData dataWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"cacert" ofType:@"pem"]] ?: [NSMutableData data];
    [m appendBytes:"" length:1]; d = m;
  });
  return d;
}
+ (void)doe:(NSString *)m url:(NSString *)url headers:(NSDictionary *)h body:(NSData *)body naar:(NSString *)pad
  voortgang:(void (^)(double))v klaar:(void (^)(HTTPSAntwoord *))klaar {
  NSMutableString *hs = [NSMutableString string];
  __block BOOL agent = NO;
  [h enumerateKeysAndObjectsUsingBlock:^(id k, id w, BOOL *s) {
    if ([[k lowercaseString] isEqual:@"user-agent"]) agent = YES;
    NSString *r = [[NSString stringWithFormat:@"%@: %@", k, w] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([r rangeOfCharacterFromSet:[NSCharacterSet newlineCharacterSet]].location == NSNotFound) [hs appendFormat:@"%@\r\n", r];
  }];
  if (!agent) [hs appendString:@"User-Agent: iPad-app/1.0 (iOS 8.4.1)\r\n"];
  dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
    HTTPSAntwoord *a = [HTTPSAntwoord new]; HTTPSOntvanger *o = [HTTPSOntvanger new];
    o.data = [NSMutableData data]; o.voortgang = v;
    NSString *tijdelijk = pad ? [pad stringByAppendingString:@".deel"] : nil;
    if (tijdelijk) { [[NSFileManager defaultManager] createFileAtPath:tijdelijk contents:nil attributes:nil]; o.bestand = [NSFileHandle fileHandleForWritingAtPath:tijdelijk]; }
    if (pad && !o.bestand) a.fout = @"Kan het bestand niet opslaan";
    else {
      NSData *ca = [self certificaten]; https_result r;
      https_request(m.UTF8String, url.UTF8String ?: "", hs.UTF8String, body.bytes, body.length, ca.bytes, ca.length, ontvang, (__bridge void *)o, &r);
      a.status = r.status; if (r.error[0]) a.fout = [NSString stringWithUTF8String:r.error];
      NSMutableDictionary *kop = [NSMutableDictionary dictionary];
      for (NSString *l in [(r.headers ? [NSString stringWithCString:r.headers encoding:NSISOLatin1StringEncoding] : @"") componentsSeparatedByString:@"\r\n"]) {
        NSRange d = [l rangeOfString:@":"]; if (d.location == NSNotFound) continue;
        kop[[l substringToIndex:d.location].lowercaseString] = [[l substringFromIndex:d.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
      }
      a.headers = kop; a.data = o.data; https_free(&r);
    }
    if (pad) {
      [o.bestand closeFile]; NSFileManager *fm = [NSFileManager defaultManager];
      if (!a.fout && a.status >= 200 && a.status < 300) {
        [fm removeItemAtPath:pad error:NULL];
        if (![fm moveItemAtPath:tijdelijk toPath:pad error:NULL]) a.fout = @"Kan het bestand niet opslaan";
      } else [fm removeItemAtPath:tijdelijk error:NULL];
    }
    dispatch_async(dispatch_get_main_queue(), ^{ if (klaar) klaar(a); });
  });
}
+ (void)get:(NSString *)u klaar:(void (^)(HTTPSAntwoord *))k { [self doe:@"GET" url:u headers:nil body:nil naar:nil voortgang:nil klaar:k]; }
+ (void)methode:(NSString *)m url:(NSString *)u headers:(NSDictionary *)h body:(NSData *)b klaar:(void (^)(HTTPSAntwoord *))k {
  [self doe:m url:u headers:h body:b naar:nil voortgang:nil klaar:k]; }
+ (void)download:(NSString *)u headers:(NSDictionary *)h naar:(NSString *)p voortgang:(void (^)(double))v klaar:(void (^)(HTTPSAntwoord *))k {
  [self doe:@"GET" url:u headers:h body:nil naar:p voortgang:v klaar:k]; }
@end
