#import <Foundation/Foundation.h>
// Piepklein webservertje voor het aanmelden. 'verzoek' komt op de hoofdthread;
// antwoord met html, of met een adres om naar door te sturen.
@interface Server : NSObject
+ (NSString *)wifiAdres;
- (BOOL)start:(int)poort verzoek:(void (^)(NSString *pad, NSDictionary *velden, void (^antwoord)(NSString *html, NSString *naar)))verzoek;
- (void)stop;
@end
