#import <UIKit/UIKit.h>

UIColor *KleurAchter(void);
UIColor *KleurPaneel(void);
UIColor *KleurVlak(void);
UIColor *KleurTekst(void);
UIColor *KleurGrijs(void);
UIColor *KleurAccent(void);
void ThemaInstellen(void);
UIFont *Letter(CGFloat maat);
UIFont *Vet(CGFloat maat);
UILabel *Label(UIFont *f, UIColor *kleur);
UIButton *Pil(NSString *titel, BOOL gevuld);
NSString *Tijd(long long ms);
// Veilig door JSON lopen: Waarde(d, @"album.name"). NSNull en verkeerde types geven nil.
id Waarde(id d, NSString *pad);
NSString *Tekst(id d, NSString *pad);
NSArray *Reeks(id d, NSString *pad);
// "Artiest, Artiest" van een nummer of album
NSString *Namen(NSDictionary *d);

// Zelf getekende pictogrammen: speel pauze volgende vorige shuffle herhaal herhaal1 hart hartvol apparaat rij omlaag meer volume
UIImage *Teken(NSString *naam, CGFloat maat);
UIButton *Knop(NSString *teken, CGFloat maat, id doel, SEL actie);

// Afbeelding die zichzelf laadt (met geheugen- en schijfcache)
@interface Plaatje : UIImageView
- (void)laad:(NSString *)url;
@end
// Kies uit een Spotify-lijst met afbeeldingen de kleinste die minstens 'breed' is
NSString *Hoes(NSArray *images, int breed);

void Melding(NSString *tekst);
UIViewController *Bovenste(void);
