# Layrix – Hinweise für Claude Code

Fabriklayout-Planer auf Unreal Engine 5.8. Kein CAD-Ersatz: relevant sind Außenkontur,
Abmessungen, Bedienseite, Sicherheitsbereiche und Materialfluss – nicht jedes Bauteil.

## Die Architekturregel, die nicht verhandelbar ist

Die Domänenschicht enthält **keine Unreal-Abhängigkeit**. Kein `#include` aus der Engine,
kein `FString`, `TArray`, `UObject` oder `UPROPERTY` – nur Standard-C++. Sie liegt in:

```
Source/Layrix/Public/Layrix/Core/    Header
Source/Layrix/Private/Core/          Implementierung
```

Neue Fachlogik (Fördertechnik-Generator, Materialfluss, Serialisierung, Layout-Regeln) gehört
dorthin. Neue Darstellung, Eingabe und UI in den Rest von `Source/Layrix/`.

### Der Compiler erzwingt das nicht mehr – das Prüfskript tut es

```bash
powershell -ExecutionPolicy Bypass -File Tools\Check-CorePurity.ps1
```

**Nach jeder Änderung an der Domänenschicht ausführen.** Es meldet fremde Includes und
Unreal-Bezeichner und liefert Exit-Code 1.

Warum nötig: Der Kern war ursprünglich ein eigenes Modul `LayrixCore` mit leeren
Abhängigkeitslisten – da war jeder Engine-Include ein Compilerfehler. Das musste zurückgebaut
werden, siehe unten. Seitdem wird der geteilte PCH in jede `.cpp` des Moduls zwangsweise
eingebunden, ein `FString` im Kern würde also anstandslos übersetzen.

### Warum der Kern kein eigenes Modul mehr ist

UBT baut jedes Modul im Editor-Build als eigene DLL. Ein Modul ohne Unreal-Abhängigkeit hat
nicht UEs globales `operator new`/`delete` (das kommt über `PerModuleInline` und zeigt auf
`GMalloc`) und allokiert stattdessen über das CRT. Sobald ein besitzender STL-Typ die
Modulgrenze überquerte, wurde er mit dem einen Allokator angelegt und mit dem anderen
freigegeben:

```
EXCEPTION_ACCESS_VIOLATION
  UnrealEditor_Layrix!operator delete()  [HAL\PerModuleInline.inl:9]
  UnrealEditor_Layrix!ULayrixProjectSubsystem::RunRuleCheck()
```

Das traf jeden `std::vector` und `std::string` über die Grenze und war nicht reparierbar,
solange der Kern eine eigene DLL war. **Den Kern nicht wieder in ein eigenes Modul auslagern**,
ohne dieses Problem zu lösen. Ausführliche Fassung in `Layrix/Core/Api.h`.

`LAYRIX_CORE_API` ist deshalb heute leer. Das Makro bleibt an den öffentlichen Funktionen
stehen und markiert, was zur Kernschnittstelle gehört.

## Konventionen, die bei Verstoß stille Fehler erzeugen

**Millimeter im Kern, Zentimeter in Unreal.** Umrechnung ausschließlich über
`Source/Layrix/Public/LayrixUnits.h`. Ein Faktor `0.1` oder `10.0` für Einheiten irgendwo
sonst im Code ist ein Bug – solche verstreuten Faktoren erzeugen Layouts, die um genau eine
Zehnerpotenz danebenliegen.

**Objektursprung = Mittelpunkt der Standfläche**, nicht Volumenmittelpunkt. Der
Engine-Würfel ist um seinen Volumenmittelpunkt zentriert; `ALayrixObjectActor::ApplyFromCore`
gleicht das mit einem Offset von halber Höhe aus. Wer eine neue Mesh-Darstellung baut, muss
denselben Ausgleich vornehmen.

**Lokale Achsen** (identisch zur Unreal-Konvention, damit die Brücke keine Achsen tauscht):
`+X` = vorne / Bedienseite, `+Y` = rechts, `+Z` = oben.

**`Layrix::Project` ist die einzige Wahrheit.** `ALayrixObjectActor` ist eine Projektion ohne
eigenen Zustand außer der Id. Actor-Transform direkt zu setzen, ohne in den Kern
zurückzuschreiben, lässt beide Seiten auseinanderlaufen. Der Abgleich läuft über
`Project::Revision()`, nicht über Rückrufe – der Kern kennt Unreal nicht.

## Bauen

```bash
"D:\Epic Games\UE_5.8\Engine\Build\BatchFiles\Build.bat" LayrixEditor Win64 Development -Project="C:\Users\Angelo\Desktop\Laryx\Layrix.uproject" -WaitMutex
```

Der Rechner hat 4 physische Kerne – ein Full-Rebuild dauert entsprechend. Inkrementell sind es
rund 30 Sekunden. Nach Änderungen an `UCLASS`-Headern läuft UHT mit, das kostet zusätzlich Zeit.

**Ein laufender Editor blockiert den Build** mit `Unable to build while Live Coding is active`.
Editor und `LiveCodingConsole` vorher beenden.

Laufzeittest ohne Editor-GUI, gegen eine Engine-Vorlagenkarte:

```bash
"D:\Epic Games\UE_5.8\Engine\Binaries\Win64\UnrealEditor.exe" "C:\Users\Angelo\Desktop\Laryx\Layrix.uproject" /Engine/Maps/Templates/Template_Default -game -windowed -resx=1280 -resy=720 -nosplash
```

Danach `Saved/Logs/Layrix.log` nach `LogLayrix` filtern und `Saved/Crashes/` prüfen.

## Bearbeiten

**Werkzeuge statt Modi-Flags:** `ELayrixTool` (Select/Wall/Measure) im
`ALayrixPlayerController` bestimmt, was Klicks bedeuten; genau eines ist aktiv, Escape räumt
stufenweise auf (laufender Vorgang → Werkzeug → Auswahl). Ein neues Werkzeug wird als
Enum-Fall ergänzt, nicht als weiteres Bool – zwei unabhängige Modus-Flags waren der Fehler,
der hier vermieden wird. Die Palette in der Werkzeugleiste und die Vorschau (`ToolPreview`,
ein `ALayrixObjectActor` im PreviewMode) sind werkzeugneutral.

Auswahl und Verschieben liegen in `ALayrixPlayerController`: linke Maustaste wählt aus und
zieht, `R` dreht, `Entf` löscht, `Esc` hebt auf. Rechte und mittlere Maustaste gehören der
Kamera. Werkzeugwahl: `1`/`2`/`3`, `B` = Wand.

**Rahmen-Ziehen zur Auswahl**: linke Taste auf leerem Boden + Bewegung (> 6 px) zieht ein
Bodenrechteck (`ALayrixMarqueeActor`, Randstreifen 120 mm, Höhe 3,9 cm). Beim Loslassen
wählt `SelectInRegion` alles, dessen Außenhülle den Rahmen BERÜHRT; Gruppen kommen
komplett. Strg = additiv. WICHTIG: Die Leerklick-Aufhebung passiert seitdem beim
LOSLASSEN, nicht beim Drücken – sonst könnte kein Rahmen starten. Mini-Rahmen < 50 mm
zählt als Klick; Escape bricht den Zug stufenweise ab.

**Jede Bearbeitung geht durch den Kern.** `ULayrixProjectSubsystem::MoveObjectTo` rastet über
`Project::SnapToGrid` ein, schreibt über `Project::MoveTo` und lässt sich danach von
`SyncFromCore` neu setzen. Den Actor-Transform direkt zu setzen wäre der naheliegende
Kurzschluss und genau der Fehler, den die Architektur verhindern soll.

## Oberfläche

Slate, komplett in `Source/Layrix/{Public,Private}/UI/`. Erzeugt wird sie in
`ALayrixPlayerController::CreateUserInterface` über `AddViewportWidgetContent`.

**Zwei Dinge, die dabei leicht schiefgehen:**

Die Panels liegen im Overlay *innerhalb* des Viewports. Nicht behandelte Mausereignisse steigen
bis zum Viewport auf und lösen dort die 3D-Auswahl aus. Ein neues Panel muss deshalb von
`SLayrixPanel` umschlossen sein oder selbst `OnMouseButtonDown` mit `FReply::Handled()`
beantworten – sonst hebt ein Klick auf seine Fläche die Auswahl auf.

**Die Oberfläche darf nicht in `BeginPlay` eingehängt werden.** Der Game Viewport meldet dort –
und noch etliche Ticks danach – die Größe `0 x 0`. Ein Overlay mit leerer Geometrie bleibt
unsichtbar, bis irgendetwas ein Größenänderungs-Ereignis auslöst; in der Praxis erst, wenn der
Benutzer am Fensterrand zieht. `ALayrixPlayerController::TryCreateUserInterface` wartet deshalb
per Timer, bis `Client->Viewport->GetSizeXY()` gültig ist. Das war ein realer Fehler und sah
aus, als fehle die UI komplett.

Panels holen sich Änderungen über `GetRevision()` und `GetSelectionRevision()` im `Tick`, nicht
über Rückrufe. Wer eine neue Kernoperation ergänzt, muss dafür sorgen, dass sie `Touch()` im
Projekt auslöst – sonst merkt die Oberfläche nichts davon. Genau deshalb liegen `Rename`,
`SetFootprint`, `SetClearance` und `SetLocked` in `Layrix::Project` und nicht im Subsystem.

Farben und Stile stehen in `LayrixTheme` und brauchen kein Asset. `PropertyEditor` und die
Editor-Stile sind editor-only und stehen in einer ausgelieferten Anwendung nicht zur Verfügung.

## Undo: jede Kernoperation gehört in eine Klammer

`ULayrixProjectSubsystem::BeginEdit` / `EndEdit` fassen zusammengehörige Änderungen zu einem
Rückgängig-Schritt zusammen. **Eine neue mutierende Operation ohne diese Klammer landet nicht
in der Historie** – sie lässt sich dann nicht zurücknehmen, und ein späteres Undo springt über
sie hinweg.

Bei allem, was pro Frame läuft, gehört die Klammer nach außen, nicht in die Operation: das
Ziehen und Drehen klammert `ALayrixPlayerController` (`OnPrimaryPressed`/`CancelActiveDrag`),
die Zahlenfelder klammern `OnBeginSliderMovement`/`OnEndSliderMovement`. Verschachtelung ist
erlaubt und wird zusammengefasst. `Undo`/`Redo` verweigern sich bei offener Klammer –
Strg+Z mitten im Ziehen würde sonst den Schnappschuss-Stapel zerreißen.

Die drei Wege, die ungespeicherte Arbeit verwerfen (Neu, Öffnen, Beenden), laufen über
`SLayrixMainPanel::Request*` und dessen Nachfrage-Dialog, nicht direkt über das Subsystem –
auch die Tastenkürzel im Controller. Das Fenster-X umgeht die Nachfrage.

### Drei Fallstricke bei Menüs und Dialogen

**Reihenfolge in `MakeMenuEntry`: erst handeln, dann `DismissAllMenus()`.** Andersherum gibt
das zufallende Menü den Fokus an den Viewport zurück und überschreibt damit den Fokus, den
die Aktion gerade gesetzt hat – „Speichern unter…" bekäme sein Namensfeld nie fokussiert.

**Datei-Dialoge laufen über COM, nicht über `DesktopPlatform`.** Siehe
`Private/LayrixFileDialog.cpp`. Das Modul `DesktopPlatform` liegt unter `Source/Developer` und
fehlt im Shipping-Build – eine ausgelieferte Anwendung könnte damit nicht mehr speichern.
`FScopedSystemModalMode` von dort ist ohnehin editor-only und im Spiel wirkungslos; nötig ist
stattdessen `FSlateApplication::ExternalModalStart/Stop` um den Dialogaufruf.

**Das Subsystem öffnet keine Fenster.** `SaveLayout()` gibt `false` zurück, wenn es noch keinen
Speicherort gibt; den Dialog schiebt `SLayrixMainPanel::RequestSave` nach. So bleibt das
Subsystem ohne UI-Abhängigkeit und lässt sich weiterhin ohne Fenster testen.

**Escape für Dialoge gehört an den Dialog, nicht an die Spieleingabe.** `SEditableTextBox`
verarbeitet Escape selbst (Text zurücksetzen, Fokus abgeben) – die Taste erreicht den
`ALayrixPlayerController` danach nicht mehr. Deshalb `SupportsKeyboardFocus` plus `OnKeyDown`
am `SLayrixMainPanel` und zusätzlich ein `OnKeyDownHandler` am Namensfeld.

**Anwendungseinstellungen** (`FLayrixAppSettings`, Extras → Einstellungen…): dauerhaft in
`Saved/Config/Layrix.ini`, sofort wirksam, Verteilung ueber `GetSettingsRevision()` --
KEIN Undo-Schritt, KEIN Dirty-Flag. Neue Einstellung: Feld + Clamp + Load/Save in
`LayrixAppSettings`, Anwendung in `ApplyAppSettings` bzw. am Verbraucher, Zeile im Dialog
(`SLayrixMainPanel::MakeSettingsTabContent`). Aenderungen NUR ueber `ModifyAppSettings`.

## Wände und Gruppen

**Eine Wand ist ein gewöhnliches `LayoutObject` der Art `Building`** (Länge × Dicke als
Standfläche, gedreht entlang der Linie) – kein eigener Typ. `Layrix::MakeWallSegment` baut
sie, der Wandmodus im `ALayrixPlayerController` (Taste `B`) ist nur Eingabe. Dadurch erben
Wände Auswahl, Undo, Speichern und Regelprüfung gratis.

**Ein Wandzug ist eine Gruppe** (`LayoutObject::GroupId`, vergeben über
`Project::AllocateGroupId` – zustandslos Maximum+1, übersteht damit Laden und Undo ohne
eigenen Zähler). Gruppen wählen sich am Stück; die Erweiterung passiert in `SetSelectedId`/
`ToggleSelectedId`, NICHT in `SetSelection` – der Projektbaum kann Einzelsegmente weiterhin
gezielt wählen. Der ganze Zug ist EIN Undo-Schritt: die Klammer öffnet beim ersten Klick im
Controller und schließt bei `EndWallChain` (Esc, Moduswechsel, EndPlay). Während einer
offenen Kette ist Undo deshalb gesperrt.

**Gruppen drehen um den Anker** (`RotateSelectionTo` orbitiert Nicht-Anker-Mitglieder um
dessen Mittelpunkt) – sonst fiele ein Wandzug beim Drehen auseinander. `DuplicateSelection`
versetzt alle Kopien um EINEN gemeinsamen Vektor und vergibt frische Gruppennummern;
`DuplicateObject` (Einzelkopie) löst die Kopie aus der Gruppe.

**45°-Rastung** liegt in `ALayrixPlayerController::SnapWallEndpoint` (Sektorgrenze 22,5°,
Diagonalen in gleichen Rasterschritten auf beiden Achsen → Endpunkte bleiben auf dem Raster).
**Umschalt = Endpunktfang**: `TrySnapToWallEndpoints` zieht den Punkt magnetisch auf
vorhandene Wandenden (Punktfang 500 mm, sonst Achsausrichtung 400 mm; Kandidaten liefert
`ULayrixProjectSubsystem::GetWallEndpointsWorld` aus den Building-Mittellinien) – damit
schließt die letzte Wand einen Zug exakt. Der Start des laufenden Segments ist vom Fang
ausgenommen, sonst klappte der Endpunkt auf den eigenen Anfang. Alt = völlig frei. **Objektfarben**: `LayoutObject::ColorR/G/B` (−1 = Artfarbe), gesetzt über
`Project::SetColor`/`ClearColor`; die Farbfelder stehen in `LayrixTheme::ObjectSwatches`.

Zwei Konsequenzen, die man kennen muss: `RuleCheck` überspringt Kollisionen **zwischen zwei
Building-Objekten** (Kettenecken überlappen konstruktionsbedingt; Maschine gegen Wand bleibt
geprüft). Und die Wandvorschau ist ein `ALayrixObjectActor` im `SetPreviewMode()` (Kollision
aus) – was man beim Ziehen sieht, ist exakt das, was entsteht.

Sobald Türen/Fenster kommen, braucht es den parametrischen Wandzug; die Segmente von heute
überleben im Speicherformat als gewöhnliche Objekte.

## PDF-Export

`Layrix::ExportPlanPdf` (`Core/PlanExport.h`) schreibt den Hallenplan als **von Hand
erzeugtes Vektor-PDF** (A3 quer): Zeichnungsrahmen mit Koordinatenfeld 1–8/A–F, Draufsicht
(Papier rechts = Hallen-+Y, oben = +X wie im Plan-Tab), Gesamtmaße, Schriftfeld, Massstab
automatisch auf Normwerte (1:50, 1:100, …) gerundet. Keine Bibliothek, keine Engine –
Standard-14-Font Helvetica mit **WinAnsiEncoding** (Umlaute als Latin-1-Bytes, typografische
Zeichen wie der Gedankenstrich über die 0x80-0x9F-Zuordnung in `ToWinAnsi`). Zahlen immer
mit Punkt schreiben (`Num` ersetzt Locale-Kommas), sonst zerbricht der Content-Stream.

Weil der Export reiner Kern ist, lässt er sich **ohne Engine testen**: die Core-`.cpp`s plus
ein kleines `main` direkt mit `cl` kompilieren und das PDF ansehen – so wurde er verifiziert.

**Vorschau und PDF zeichnen dieselbe Liste.** `BuildPlanDrawing` erzeugt eine neutrale
Zeichnungsliste (`PlanDrawing`: Linien/Vierecke/Texte in Papier-mm); `ExportPlanPdf` schreibt
sie als PDF, `SLayrixPlanPreview` malt sie per `OnPaint` (Vierecke über `MakeCustomVerts`,
pro Primitive eine eigene Ebene – sonst sortiert das Batching Füllungen über Striche).
Die Vorschau KANN dadurch nicht vom Export abweichen. Einstellungen in `PlanExportOptions`
(Format A4–A1 über `PaperA`, Ausrichtung, Inhalt, fester ODER automatischer Maßstab –
ein fester Wert gilt EXAKT, Überstand fängt die Schere –, Graustufen, Strichstärke).
Bedient wird das alles über den Zeichnungsmodus (siehe unten); der Export läuft über
`LayrixFileDialog::SavePdfFile` (COM, PDF-Filter) → `ULayrixProjectSubsystem::ExportPlanPdf`.

## Zeichnungsmodus (Tab „Zeichnung")

**Modellbereich ↔ Zeichnungsbereich wie in CAD:** Im Projektmodus (Plan/3D) wird gebaut,
im Zeichnungs-Tab dokumentiert – dort ist das Modell unantastbar
(`ALayrixPlayerController::SetModelInputLocked` sperrt Entf/R/B/1/2/3/Strg+D/Strg+A;
Undo/Redo/Speichern bleiben frei, denn Blattoperationen hängen am Undo).

**Ein Projekt hat MEHRERE Blätter** (`Layrix::Sheet`, Liste in `Layrix::Project`):
Format A4–A1, Ausrichtung, Maßstab (0 = automatisch eingepasst, sonst EXAKTER Normwert),
Ausschnitt-Mittelpunkt, Inhaltsschalter, Bearbeiter/Firma. Immer mindestens ein Blatt
(„Uebersicht“); Ids zustandslos Maximum+1 wie Gruppennummern. Persistenz als
`sheet.<n>.<feld>`-Kopfzeilen VOR dem ersten `---` – alte Dateien laden mit Standardblatt,
alte Programmfassungen überlesen die Zeilen. Undo gratis über die Schnappschuss-History.

**Assoziativität ist strukturell:** `BuildPlanDrawing` erzeugt die Blattzeichnung bei jeder
Revision neu aus dem Modell (`SLayrixPlanPreview` im Editor-Modus pollt `GetRevision()`).
Fester Maßstab schneidet per **Schere** (`PlanDrawing::ClipStart/ClipEnd` + Rechteck):
das PDF setzt einen Clip-Pfad (q/re W n/Q), die Vorschau ein `PushClip` – beide können
nicht auseinanderlaufen. Gesamtmaße gibt es nur im Automatik-Maßstab (ein Ausschnitt
trägt keine Hallenmaße); Rahmen + Schriftfeld erscheinen auch bei leerem Projekt.

**Bedienung im Blatteditor:** Rad = Blattzoom (Ansicht – Zoomen darf das Blatt NICHT
verändern, das war ein realer Stolperer), Strg+Rad = Norm-Maßstabsstufe des Blatts,
Linksziehen bei festem Maßstab = Ausschnitt (Undo-Klammer um den Zug, Schreiben über
`SetSheetOptionsLive` – die geklammerte `SetSheetOptions`-Variante erzeugte je
Mausbewegung einen Undo-Schritt), mittlere Taste = Blatt verschieben. Die Gesamtmaße
sitzen immer an der ECHTEN Hallenlage (gleiche Abbildung wie der Inhalt): Automatik
außerhalb der Schere im Randband, fester Maßstab innerhalb (beschnitten) – sie
verschwinden beim Maßstabswechsel nicht mehr.

**Der frühere PDF-Export-Dialog ist ersatzlos entfernt** – „Exportieren als PDF…“
wechselt in den Zeichnungs-Tab, der Export-Knopf im Blatt-Panel exportiert das aktive
Blatt (`ExportActiveSheetPdf`, Schriftfeld-Angaben des Blatts vor der
Einstellungs-Vorbelegung). Die Export-Einstellungen sind die Schablone NEUER Blätter.

**Bemaßung auf Blättern** (`SheetDimension`, Blatt-Panel-Knopf „Bemaßen"): zwei Anker
mit Fang auf Objektecken/Wandenden (`AnchorPointMm`, Index 0–3 Ecken, 4–5
Mittellinien-Enden – DIE eine Eckenrechnung), dritter Klick legt den Abstand fest.
Anker mit `ObjectId` werden bei JEDEM Zeichnen live aufgelöst (assoziativ); Objekt
gelöscht → Rückfall auf den letzten Punkt, das Maß färbt rot. `OffsetMm` und Anker
liegen in HALLEN-mm – ein Maßstabswechsel lässt das Maß am selben Ort der Halle.
Ziehen ändert den Abstand (`SetSheetDimensionLive`, Klammer außen), Entf löscht,
Doppelklick öffnet „Bemaßung bearbeiten" als ECHTES OS-Fenster
(`SLayrixDimensionDialog`, `SWindow`/`AddWindow` – kein Viewport-Overlay; beim
UI-Abbau schließt der Editor-Destruktor es). Symbolpalette Ø ± ° × ² ³ ≈ – alles
WinAnsi, druckt garantiert. `PlanPrimitive.bVertical` wurde durch `AngleDeg` ersetzt:
PDF schreibt die volle Textmatrix, die Vorschau rotiert per `MakeChild` – ein Feld,
zwei identische Darstellungen. Der Blatteditor rechnet Papier↔Halle über die
Abbildungsparameter in `PlanDrawing` (`OriginXmm/MinModelXmm/UsedScale`) – exakt
dieselbe Abbildung wie der Kern, keine zweite Formel.

## Was es noch nicht gibt

Kein CAD-Import, keine Türen/Fenster in Wänden, keine Stockwerke, keine erzeugte
Fördertechnik. Fördertechnik-Objekte im Demo-Layout sind
Platzhalter-Quader. Das Panel-Layout ist fest, nicht dockbar.

## Darstellung

**Der Plan-Tab ist eine Papier-Zeichnung**: orthografische Draufsicht (Pitch exakt −90,
Orbit gesperrt, Orthobreite an die Zoom-Armlänge gekoppelt), alles selbstleuchtend in
Papierfarben – weiße Körper, fast schwarze Kanten, graues Raster; Farbe nur für Signale
(Auswahl, Verstoß, Freiflächen, Vorschau). Der Stil ist ANSICHTSZUSTAND:
`ULayrixProjectSubsystem::SetPlanViewStyle` verteilt an GroundActor, ObjectActors,
DimensionActor und Nebel (versteckt); neu gespawnte Actors erben ihn in `SyncFromCore`,
die Werkzeug-Vorschau zieht ihn der Controller nach. Kein Undo, kein Kern.

**Ortho-Falle:** `bAutoCalculateOrthoPlanes` (Engine-Vorgabe AN) spannt einen
Tiefenbereich von hunderten Metern auf – die mm-Höhenstaffelung der Bodenmarkierungen
fällt dann unter die Tiefenauflösung und FLACKERT bei Kamerabewegung.
`ALayrixCameraPawn::UpdateOrthoWidth` setzt deshalb feste enge Ebenen (Nah 0, Fern
Armlänge + 50 m). Die Himmelskuppel liegt damit bewusst hinter der Fernebene; im
Plan-Modus deckt der Umgebungsboden alles. Ein minimales Restschimmern subpixel-feiner
Rasterlinien ist Kantenglättung und akzeptiert – NICHT mit Raster-Umbau beim Zoomen
„beheben" (siehe Raster-Absatz unten).

Freiflächen, Auswahl und Drehring sind **aufgemalte Bodenmarkierungen** (`Plane` +
`EmissiveMeshMaterial`), keine `DrawDebugBox`-Linien mehr. Das ist nicht nur ansehnlicher, es
überlebt auch den Shipping-Build. Höhenstaffelung beachten: Boden 2.0 cm, Freifläche 3.0 cm,
Drehring 3.4 cm, Griff 3.6 cm, Auswahl 3.8 cm, Maßlinie 4.0 cm, Maßtext 4.2 cm – gleiche
Höhe heißt Z-Fighting. Die Bewegungspfeile sind 3D-Körper (Mittelachse 10 cm) und stehen bewusst außerhalb dieser Decal-Staffelung.

**Maßlinien** (`ALayrixDimensionActor`, gespawnt in `SpawnEnvironment`): Masslinie parallel
zur Wand (450 mm versetzt), Endstriche, Länge in mm als flacher `UTextRenderComponent`.
Gezeigt nur für AUSGEWÄHLTE Wände (gepflegt von `RefreshDimensionVisuals` aus
`RefreshSelectionVisuals` + `SyncFromCore`) und live beim Wandziehen/Messen
(`SetPreviewDimension` aus `UpdateToolPreview`; `HidePreview` räumt sie mit ab).
Textausrichtung wie auf Bauzeichnungen: lesbar von unten oder rechts, sonst 180° gedreht.

**Bodenmarkierungen brauchen Strichbreiten in echtem Maß, mindestens ~100 mm.** Der Drehring
war zuerst 40 mm breit und damit aus Kameradistanz schmaler als ein Pixel – laut Log »48
Segmente, sichtbar«, im Bild unsichtbar. Das kostete eine Debug-Runde.

**Das Raster ist in feste Ebenen gestaffelt** (Rasterabstand ×1/×10/×100/×1000, je eine
ISM-Komponente), alle EINMAL in `ALayrixGroundActor::Build` erzeugt. **Zur Laufzeit wird
NIE umgebaut** – der Tick blendet per `SetVisibility` nur ganze Ebenen ein/aus: sichtbar,
wenn der Ebenenabstand ~14–330 px auf dem Bildschirm misst (mit Hysterese). Strichbreite
= 2 % des Ebenenabstands → die nächstgröbere ist automatisch 10× breiter = Hauptlinie.
Zu feine Ebenen fürs Feld entfallen (Deckel 20k Instanzen). Warum so: alle Ansätze, die
beim Zoomen Geometrie umbauten (Breite anpassen, entprellt oder nicht), haben geflackert,
geruckelt oder das Raster beim Zoomen verschwinden lassen – Sichtbarkeit umschalten kann
das strukturell nicht.

**Der Drehring** hängt als Komponenten an `ALayrixObjectActor` und dreht sich mit; sichtbar
nur am führenden Objekt der Auswahl. Der Griff-Treffertest ist Geometrie, keine Kollision:
`ALayrixPlayerController::TryGrabRotationRing` prüft den Abstand des Mausstrahls zum
Objektmittelpunkt gegen `GetRingRadiusUU()` (Band ±~250 mm). Der Ring hat Vorrang vor der
Objektauswahl dahinter – wie bei Manipulatoren üblich. Winkel normalisiert `Project::RotateTo`
auf [0, 360).

`ULayrixProjectSubsystem::SpawnEnvironment` **übernimmt die Beleuchtung der geladenen Karte**
statt eigene Lichter danebenzustellen: Richtungslicht und Himmelslicht werden auf `Movable`
gesetzt und umkonfiguriert. Zwei Fallen dabei:

- Himmelslicht **nicht** abschalten. Ohne es gibt es kein Umgebungslicht, und jede vom
  Hauptlicht abgewandte Fläche fällt ins reine Schwarz.
- Lichter auf `Movable` setzen, sonst blendet die Engine `LIGHTING NEEDS TO BE REBUILT` ein.
- Vorhandenen Nebel umkonfigurieren, nicht einen zweiten spawnen – zwei Nebelkomponenten
  erzeugen eine Warnung im Bild.
- **Es gibt keinen Atmosphären-Himmel mehr**: vorhandene `SkyAtmosphere`-Komponenten
  werden ausgeblendet. Den Hintergrund trägt eine **einfarbige Himmelskuppel** im
  GroundActor (Kugel mit negativer X-Skalierung = nach innen gestülpt, emissiv) in
  EXAKT derselben Farbe wie Umgebungsboden und Nebel (`VoidColor` ≈ 0.050/0.055/0.068,
  in GroundActor UND SpawnEnvironment gepflegt!) – nur so gibt es keine Horizontlinie.
  Das Himmelslicht (Intensität 3.2) erfasst die Kuppel EINMALIG per `RecaptureSky()` am
  Ende von `SpawnEnvironment` – **kein RealTimeCapture**: das sähe nur IsSky-markierte
  Materialien, fände bei unserer gewöhnlichen emissiven Kuppel keinen Himmel und blendete
  die Warnung „material tagged as IsSky" ein.

Das **Bodenfeld** (Linienfeld-Halbseite, Vorgabe 60 m) stellt der Planer im
Einrasten-Panel unter „Anzeige" ein (`SetGroundExtentMm`, 10–1500 m, Sitzungseinstellung).
Nach JEDEM `GroundActor->Build` die Sichtbarkeit mit `SetLinesVisible(bGridVisible)`
nachziehen – der Neuaufbau stellte sonst ein ausgeblendetes Raster stumm wieder an.

**Der Boden ist zweiteilig**: die feste Arbeitsplatte (Linienfeld × 1.15, beleuchtet,
empfängt die Schatten) und darunter der **Umgebungsboden** – 20 km Halbseite, emissiv in
`VoidColor`, folgt wie die Kuppel im Tick der Kamera. Kante dadurch doppelt unerreichbar:
zu weit weg UND wandert mit. Bewusst opak-emissiv statt durchscheinend – bei Translucency
berechnet die Engine den Höhennebel nur an den Eckpunkten, bei einer Riesenfläche läge
damit falscher Nebel über der ganzen Mitte; und eine BELEUCHTETE Fläche hätte nie exakt
die Kuppelfarbe.

Objektfarben stehen **nur** in `LayrixTheme::KindColor`; die 3D-Körper und die Farbmarken in
Bibliothek und Projektbaum lesen dieselbe Tabelle.

**Der Werkzeug-Look hängt an vier Entscheidungen** (bewusst, nicht zufällig): Kantenlinien auf
den Körpern (`EdgeLines`-ISM am Actor, 35 mm, Farbe = Grundfarbe × 0.28 – der größte
Einzelbeitrag), Kamera-FOV 50° statt der 90°-Spielvorgabe, Wolken aus (Atmosphäre bleibt für
Verlaufshimmel und Umgebungslicht), Vignette 0. Auswahl hellt den Körper nur × 1.25 auf – die
Markierung trägt der blaue Bodenrahmen. Wer hier „mehr Effekt" hineindreht, macht aus dem
Werkzeug wieder ein Spiel.

## Level-Assets

Das Projekt bringt keine `.umap` mit (binär, gehört nicht ins Gerüst). Ein Level muss einmalig
im Editor angelegt werden – siehe README. `ULayrixProjectSubsystem::OnWorldBeginPlay` baut das
Demo-Layout auf, funktioniert also in jedem Level.
