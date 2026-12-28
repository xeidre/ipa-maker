#import <UIKit/UIKit.h>

extern NSString *const SpotifyAanmeldingVeranderd;
extern NSString *const SpotifySpelerVeranderd;
extern NSString *const SpotifyTik;
extern NSString *const SpotifyRedirect;

NSString *Codeer(NSString *s);

@interface Spotify : NSObject
+ (Spotify *)deel;
@property (nonatomic, readonly) BOOL aangemeld;
@property (nonatomic, copy) NSString *clientId;
@property (nonatomic, copy) NSString *aanmeldReden; // waarom je opnieuw moet aanmelden
@property (nonatomic, readonly) NSString *mijnId;

- (NSURL *)aanmeldURL;
- (void)rondAf:(NSString *)geplakt klaar:(void (^)(NSString *fout))klaar;
- (void)afmelden;

// pad begint met "/" (onder api.spotify.com/v1) of is een volledige URL
- (void)api:(NSString *)methode pad:(NSString *)pad body:(id)body klaar:(void (^)(id json, NSString *fout, NSInteger status))klaar;
// GET met bewaarde kopie voor als er geen internet is
- (void)haal:(NSString *)pad klaar:(void (^)(id json, NSString *fout, NSInteger status, BOOL oud))klaar;

// ---- speler ----
@property (nonatomic, readonly) NSDictionary *nummer;
@property (nonatomic, readonly) NSDictionary *apparaat;
@property (nonatomic, readonly) BOOL speelt, shuffle, favoriet;
@property (nonatomic, readonly) NSString *herhaal; // off, context, track
@property (nonatomic, readonly) long long positie, duur;
- (void)start;
- (void)stop;
- (void)ververs;
- (void)speelPauze;
- (void)volgende;
- (void)vorige;
- (void)spring:(long long)ms;
- (void)zetShuffle:(BOOL)aan daarna:(void (^)(void))daarna;
- (void)wisselHerhaal;
- (void)zetVolume:(int)procent;
- (void)wisselFavoriet;
- (void)speel:(NSDictionary *)body;
- (void)aanWachtrij:(NSString *)uri;
- (void)kiesApparaat:(NSString *)apparaatId;
- (void)bibliotheek:(BOOL)bewaren uri:(NSString *)uri klaar:(void (^)(BOOL gelukt))klaar;
- (void)bevat:(NSString *)uri klaar:(void (^)(BOOL ja))klaar;
@end
