#import <UIKit/UIKit.h>

// Eén soort scherm voor alles: start, zoeken, bibliotheek, album, afspeellijst, artiest, wachtrij
@interface Lijst : UITableViewController
+ (Lijst *)start;
+ (Lijst *)zoeken;
+ (Lijst *)afspeellijsten;
+ (Lijst *)favorieten;
+ (Lijst *)albums;
+ (Lijst *)artiesten;
+ (Lijst *)wachtrij;
+ (Lijst *)detail:(NSDictionary *)ding; // album, playlist of artist
@end
