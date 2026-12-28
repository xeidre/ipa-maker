#import <UIKit/UIKit.h>
@interface Apparaten : UITableViewController
// Toont de lijst. Met 'gekozen' krijgt de aanroeper de keuze; zonder verhuist het afspelen ernaartoe.
+ (void)toon:(void (^)(NSString *apparaatId))gekozen;
@end
