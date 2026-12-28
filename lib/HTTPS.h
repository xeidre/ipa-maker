#import <Foundation/Foundation.h>
// Internet voor iOS 8.4.1. Gebruik dit in plaats van NSURLSession/NSURLConnection: die mislukken bij veel sites
// omdat iOS 8 te oude certificaten en versleuteling heeft. Alle blocks komen terug op de hoofdthread.
@interface HTTPSAntwoord : NSObject
@property (nonatomic) NSInteger status;            // 0 = geen verbinding, zie fout
@property (nonatomic, copy) NSString *fout;        // nil als er een antwoord kwam (ook bij 404)
@property (nonatomic, copy) NSDictionary *headers; // namen in kleine letters
@property (nonatomic, strong) NSData *data;        // leeg bij een download naar een bestand
- (NSString *)tekst;
- (id)json;                                        // nil als het geen JSON is
@end
@interface HTTPS : NSObject
+ (void)get:(NSString *)url klaar:(void (^)(HTTPSAntwoord *a))klaar;
+ (void)methode:(NSString *)methode url:(NSString *)url headers:(NSDictionary *)headers body:(NSData *)body
          klaar:(void (^)(HTTPSAntwoord *a))klaar;
// Rechtstreeks naar een bestand. deel loopt van 0 tot 1, of is -1 als de grootte onbekend is.
+ (void)download:(NSString *)url headers:(NSDictionary *)headers naar:(NSString *)pad
       voortgang:(void (^)(double deel))voortgang klaar:(void (^)(HTTPSAntwoord *a))klaar;
@end
