# Apps voor een iPad mini 1 op iOS 8.4.1

Je maakt of verandert precies één app: de map die in de opdracht staat (`apps/<id>/`). Verander niets daarbuiten.
De eigenaar typt zijn wens op de iPad en krijgt een .ipa terug. Hij kan tussendoor niets beantwoorden: kies bij
twijfel zelf iets verstandigs en vermeld die keuze op het einde.

## Een app-map
- `app.json`: `naam` (kort, past onder een pictogram), `stand` (`staand`, `liggend`, `beide`), `startkleur` (#RRGGBB),
  eventueel `infoPlist` (extra Info.plist-sleutels, bv. gebruiksbeschrijvingen of `UIBackgroundModes`). Laat `bundleId` en `versie` staan.
- `icoon.svg`: vierkant pictogram van rand tot rand (iOS rondt zelf af). Maak altijd een eigen ontwerp, zonder tekst of `<text>`.
- `src/`: Objective-C of C. Elk `.m`-, `.mm`-, `.c`- en `.cpp`-bestand wordt meegebouwd, met ARC. Frameworks worden gelinkt op basis van je `#import <X/X.h>`.
- `res/`: bestanden die in de app komen (html, afbeeldingen, geluid, gegevens).

Bouw met `bash tools/bouw.sh apps/<id>` en herhaal tot er `GELUKT` staat. Los ook waarschuwingen op.

## Het toestel
- iPad mini 1: 1024×768 punten op 1x (dus geen retina), A5-chip (armv7, 32-bit), 512 MB RAM. Houd animaties, blur, schaduwen en grote afbeeldingen licht.
- `NSInteger` en `CGFloat` zijn 32-bit: gebruik `long long` voor milliseconden en grote getallen.
- Geen Metal, Touch ID, Force Touch of Split View. OpenGL ES 2, SpriteKit, SceneKit, AVFoundation en CoreBluetooth werken wel.
- Alleen API's tot en met iOS 8.4. Dus geen `UIStackView`, layout anchors, `CNContact`, `UNUserNotificationCenter`, SF Symbols, storyboards of Swift.
- Er is geen simulator en je kunt het scherm niet zien. Reken indelingen na voor 1024×768 én 768×1024, met de statusbalk (20 punten) en
  het toetsenbord (352 punten hoog liggend, 264 staand) erbij. Knoppen zijn minstens 44×44.

## Internet
- Gebruik `#import "HTTPS.h"` (staat in `lib/`), nooit `NSURLSession`, `NSURLConnection` of `dataWithContentsOfURL:`. De beveiliging van iOS 8 is te oud voor de meeste sites.
- Ook een webpagina in de app mag niet zelf met `XMLHttpRequest` naar https-sites: laat native code ophalen en het resultaat doorgeven.
- Toon altijd iets nuttigs als er geen internet is of een dienst een fout geeft.
- Controleer een API met WebSearch/WebFetch voordat je ze gebruikt, en kies bij voorkeur een dienst zonder sleutel. Is een sleutel nodig, maak dan een plek in de app om hem in te vullen.

## Webpagina in de app
- Native UIKit heeft de voorkeur. Anders: `UIWebView` (`WKWebView` kan op iOS 8 geen lokale bestanden laden).
- Safari 8: enkel ES5 (`var`, `function`), geen `fetch`, `let`, `const` of pijlfuncties; flexbox met `-webkit-`; geen CSS grid, `gap` of CSS-variabelen.

## Kwaliteit
- Maak de app af: geen lege knoppen, voorbeeldgegevens die echt lijken of "binnenkort". Bewaar gegevens van de gebruiker zodat ze er na herstarten nog zijn.
- Bij een verandering aan een bestaande app: behoud wat werkt en ook de bewaarde gegevens.
- Interface in de taal van de opdracht. Verzorgd, eigen ontwerp dat bij het onderwerp past.
- Kan iets echt niet op dit toestel, maak dan de beste versie die wel kan en zeg eerlijk wat ontbreekt.

## Je slotantwoord
Dit verschijnt op de iPad. Maximaal vijf korte zinnen gewone tekst in de taal van de opdracht, zonder opmaak, code of bestandsnamen:
wat de app nu kan, welke keuze je maakte en wat niet kon of niet getest is.
