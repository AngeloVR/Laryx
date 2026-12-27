# Layrix

Schnelle Planung, Visualisierung und Präsentation von Fabriklayouts und Industrieanlagen.
Kein CAD-Ersatz: CAD bleibt das Werkzeug für Konstruktion und Fertigung, Layrix übernimmt
Planung, Varianten, Materialfluss und Präsentation.

**Stand: v0.1 – Gerüst.** Kernmodell, Regelprüfung, Kamera und Darstellung stehen. Objektbibliothek,
Hallen-Editor, Fördertechnik-Generator, CAD-Import und Werkzeug-UI sind noch nicht gebaut.

## Voraussetzungen

| | |
|---|---|
| Unreal Engine | 5.8 |
| Visual Studio | 2022 mit Workload „Spieleentwicklung mit C++" |
| Windows SDK | 10.0.22621 oder neuer |
| GPU | DX12 mit Shader Model 6 (Nanite und Lumen setzen das voraus) |

## Bauen

```bash
"D:\Epic Games\UE_5.8\Engine\Build\BatchFiles\Build.bat" LayrixEditor Win64 Development -Project="C:\Users\Angelo\Desktop\Laryx\Layrix.uproject" -WaitMutex
```

Ein laufender Editor blockiert den Build mit `Unable to build while Live Coding is active` –
Editor und `LiveCodingConsole` vorher beenden.

Nach jeder Änderung an der Domänenschicht:

```bash
powershell -ExecutionPolicy Bypass -File Tools\Check-CorePurity.ps1
```

Visual-Studio-Projektdateien erzeugen:

```bash
"D:\Epic Games\UE_5.8\Engine\Build\BatchFiles\GenerateProjectFiles.bat" -Project="C:\Users\Angelo\Desktop\Laryx\Layrix.uproject" -Game -Engine
```

## Erster Start

Das Projekt bringt bewusst keine Level-Assets mit – `.umap`-Dateien sind binär und gehören
nicht in ein Gerüst. Einmalig im Editor:

1. `Layrix.uproject` öffnen.
2. **File → New Level → Basic** (bringt Boden, Licht und Himmel mit).
3. Speichern unter `Content/Maps/L_Layrix`.
4. **Edit → Project Settings → Maps & Modes**: Editor- und Game-Startkarte auf `L_Layrix` setzen.
5. **Play**.

Beim Start baut `ULayrixProjectSubsystem` ein Demo-Layout auf – eine Linie vom Wareneingang
über Presse, Roboterzelle, CNC und Montage bis zum Versand. Die Regelprüfung läuft direkt mit
und meldet im Log unter `LogLayrix`:

```
LogLayrix: Demo-Layout 'Demo-Fabrik' aufgebaut: 12 Objekte.
LogLayrix: Error: [Freiflaeche verletzt] Palettierer steht 1800 mm in der Freiflaeche von CNC-Bearbeitung.
LogLayrix: Regelpruefung abgeschlossen: 1 Befund(e) bei 12 Objekten.
```

Der „Palettierer" steht absichtlich in der Bedienfläche der CNC-Bearbeitung – geometrisch
kollidiert nichts, trotzdem käme der Bediener nicht mehr an die Maschine. Genau der Fall, den
Layrix sichtbar machen soll.

Die übrigen Objekte sind so gesetzt, dass die Förderstrecken mit rund 100 mm Luft zwischen die
Freiflächen passen. Wer dort eine Maschine verschiebt oder eine Freifläche vergrößert, bekommt
sofort weitere Befunde – Maßtabelle im Kommentar über `BuildDemoLayout`.

### Steuerung

| Eingabe | Wirkung |
|---|---|
| **Linke Maustaste** | Auswählen; gedrückt halten und ziehen verschiebt die ganze Auswahl |
| **Am Drehring ziehen** | Auswahl frei drehen, 5°-Raster; `Shift` dabei = 45°-Schritte |
| **Strg + Klick** | Zur Auswahl hinzufügen oder daraus entfernen |
| **`Strg`+`A`** | Alles auswählen |
| **`R`** | Auswahl um 90° drehen |
| **`Strg`+`D`** | Auswahl duplizieren |
| **`Entf`** | Auswahl löschen |
| **`Esc`** | Auswahl aufheben |
| **`F`** | Kamera auf die Auswahl setzen |
| **`Strg`+`Z`** / **`Strg`+`Y`** | Rückgängig / Wiederholen |
| **`Strg`+`S`** | Speichern (beim ersten Mal öffnet sich der Windows-Dialog) |
| **`Strg`+`Umschalt`+`S`** | Speichern unter… |
| **`Strg`+`O`** | Öffnen… |
| **`Strg`+`N`** | Neues Projekt |
| **Doppelklick in der Bibliothek** | Objekt an der Kameraposition platzieren (einfacher Klick markiert nur) |
| **Doppelklick im Projektbaum** | Kamera auf das Objekt zentrieren |
| **`1` / `2` / `3`** | Werkzeug wählen: Auswählen / Wand / Messen (`B` = Wand) |

Links in der Werkzeugleiste sitzt die **Werkzeug-Palette**: Auswählen, Wand, Messen. Genau
eines ist aktiv (blau) und bestimmt, was Klicks in der Szene tun; `Esc` führt stufenweise
zurück zum Auswählen. Die Knöpfe dahinter sind Aktionen auf die Auswahl.

**Messen** (`3`): Klick setzt den Startpunkt, das Maßband folgt dem Zeiger mit
Rastereinrastung (`Umschalt` = frei), der zweite Klick friert die Messung ein – sie bleibt
samt Länge in der Statusleiste stehen, bis neu gemessen wird.

**Wände zeichnen** funktioniert wie im Hausbau: Wandmodus einschalten, Klick setzt den
Startpunkt, die blaue Vorschau folgt der Maus, jeder weitere Klick setzt ein Segment und die
Kette läuft dort weiter. Die Richtung rastet auf **waagerecht, senkrecht und 45°**, die Länge
in Rasterschritten – `Umschalt` löst die Winkelrastung. `Esc` beendet erst die Kette, dann
den Modus. Die Statusleiste zeigt die Länge live in Millimetern.

Ein Wandzug ist danach **ein Objekt**: ein Klick wählt die ganze Kette, sie verschiebt, dreht
(um das angeklickte Segment), färbt und löscht sich am Stück, und das Zeichnen der ganzen
Kette ist ein einziger Rückgängig-Schritt. Maschinen, die eine Wand oder deren Bedienfläche
treffen, meldet die Regelprüfung; Wände untereinander dürfen sich berühren.

**Farben**: Im Eigenschaften-Panel gibt es eine Reihe kuratierter Farbfelder (Weiß bis
Anthrazit, Blau, Grün, Gelb, Rot) – ein Klick färbt die ganze Auswahl, „Auto" kehrt zur
Standardfarbe der Objektart zurück. Die Farbe wird gespeichert.
| `W` `A` `S` `D` / Pfeiltasten | Kamera über die Hallenebene fahren |
| Mausrad | Zoomen (multiplikativ, Pan-Tempo skaliert mit) |
| Rechte Maustaste ziehen | Um den Fokuspunkt drehen |
| Mittlere Maustaste ziehen | Ansicht mitziehen |
| `Q` / `E` | Um den Fokuspunkt drehen, ohne Maus |

Das führende Objekt der Auswahl trägt einen gestrichelten **Drehring** mit hellem Griff an
seiner Vorderseite — Ziehen am Ring dreht die ganze Auswahl, jedes Objekt um die eigene
Achse. Der Ring hat Vorrang vor dem, was hinter ihm liegt, wie bei den Manipulatoren
anderer Werkzeuge. Winkel sind immer auf 0–360° normalisiert.

Beim Ziehen rastet das Objekt auf das Projektraster ein (Vorgabe 100 mm) und die Regelprüfung
läuft in jedem Frame mit: Freiflächen werden rot, sobald etwas hineinragt. Die aktuelle Auswahl
steht mit Abmessungen und Bedienseite im Log unter `LogLayrix` – bis es eine Eigenschaftsleiste
gibt, ist das die einzige Rückmeldung dazu.

## Architektur

Ein Unreal-Modul, zwei streng getrennte Schichten:

```
Layrix.uproject
│
├── Source/Layrix/Public/Layrix/Core/   Domänenschicht – reines C++, KEIN Unreal
│   ├── Api.h              Sichtbarkeitsmakro LAYRIX_CORE_API (derzeit leer)
│   ├── Math.h             Vec2/Vec3/Aabb, Millimeter als Einheit
│   ├── LayoutObject.h     Platziertes Objekt: Kontur, Freiflächen, Bedienseite, Metadaten
│   ├── Project.h          Objektverwaltung, Raster, Revisionszähler
│   ├── Catalog.h          Objektbibliothek: Vorlagen, aus denen Objekte entstehen
│   ├── RuleCheck.h        Kollisionen, Wartungs- und Sicherheitsflächen
│   ├── History.h          Undo/Redo über Schnappschüsse
│   └── Serialization.h    Textformat, zeilenbasiert und diff-tauglich
│                          (Implementierung in Source/Layrix/Private/Core/)
│
├── Source/Layrix/         Unreal-Schicht – Darstellung und Interaktion
│   ├── LayrixUnits.h      Die einzige Stelle mit Millimeter↔Zentimeter-Umrechnung
│   ├── LayrixProjectSubsystem  Brücke Kernmodell ↔ Welt, Abgleich über Revisionszähler
│   ├── LayrixObjectActor       Sichtbare Projektion eines Kernobjekts
│   ├── LayrixCameraPawn        Kamera im Stil eines Aufbauspiels
│   └── LayrixGameMode / LayrixPlayerController
│
├── Source/Layrix/         (Darstellung der Szene)
│   ├── LayrixGroundActor       Hallenboden mit Maßraster
│   └── LayrixObjectActor       Körper + Bodenmarkierungen für Freifläche und Auswahl
│
├── Source/Layrix/…/UI/    Werkzeugoberfläche in Slate
│   ├── LayrixTheme        Farben, Pinsel, Schriften, Widget-Stile – ohne ein einziges Asset
│   ├── SLayrixMainPanel   Menüleiste, Werkzeugleiste, Layout, Statusleiste
│   ├── SLayrixPanel       Panel-Hülle; schluckt Mausereignisse
│   ├── SLayrixLibraryPanel     Objektbibliothek mit Suche und Kategorien
│   ├── SLayrixPropertiesPanel  Eigenschaften des ausgewählten Objekts, in mm
│   ├── SLayrixOutlinerPanel    Projektbaum, Auswahl in beide Richtungen
│   └── SLayrixIssuesPanel      Regelbefunde, live beim Ziehen
│
└── Tools/Check-CorePurity.ps1   Erzwingt die Trennung
```

### Oberfläche

Slate trägt die gesamte Werkzeug-UI – dasselbe Framework, auf dem der Unreal-Editor selbst
läuft. Die Kernteile davon sind Laufzeitmodule und damit auch in einer ausgelieferten
Anwendung verfügbar; `PropertyEditor` und die Editor-Stile sind es nicht, deshalb bringt
`LayrixTheme` Farben, Pinsel und Widget-Stile selbst mit. Kein einziges `.uasset` ist dafür
nötig: einfarbige Pinsel und die Engine-Schrift reichen.

Die Statusleiste zeigt links Objektzahl, das **anklickbare Rastermaß** (50–1000 mm) und die
Befundzahl. Die Bodenlinien folgen dem Rastermaß: Nebenlinie beim Zehnfachen, kräftige Linie
beim Hundertfachen – ein Kästchen sind also immer zehn Rasterschritte. Mittig steht die
Kurzhilfe zu den Gesten, rechts die **Zeigerposition auf der Hallenebene in Millimetern**
und die Kurzfassung der Auswahl. Die Panelköpfe tragen Zähler:
Bibliothek, Projektbaum und Befunde auf einen Blick, ohne zu scrollen.

Die Panels liegen als Overlay **innerhalb** des Viewports. Nicht behandelte Mausereignisse
steigen daher bis zum Viewport auf und erreichen die 3D-Auswahl – genau darauf beruht, dass
Klicks in der freien Mitte wirken, während `SLayrixPanel` seine eigene Fläche abschirmt.

Die 3D-Ansicht füllt weiterhin das ganze Fenster und liegt teilweise hinter den Panels. Ein
echtes CAD-Layout würde die Szene in ein Render-Target in der Mitte zeichnen; das kostet
Leistung und einen Umweg über SceneCapture, und der Gewinn wäre nur, dass die verdeckten
Randbereiche nicht mehr gerendert werden.

### Die eine Regel

**Die Domänenschicht enthält keine einzige Unreal-Abhängigkeit.** Kein `#include` aus der
Engine, kein `FString`, kein `UObject`, kein `UPROPERTY`.

Der Grund ist nicht Dogma: die Fachlogik bleibt headless testbar, unabhängig vom Renderer
versionierbar, und lässt sich unter eine andere UI-Schicht hängen, ohne sie neu zu schreiben.
Unreal ist Darstellungs- und Interaktionsschicht – nicht Datenmodell.

Durchgesetzt wird das durch ein Prüfskript, nach jeder Änderung am Kern auszuführen:

```bash
powershell -ExecutionPolicy Bypass -File Tools\Check-CorePurity.ps1
```

### Warum kein eigenes Modul für den Kern

Der naheliegende Weg – ein Modul `LayrixCore` mit leeren Abhängigkeitslisten, sodass der
Compiler die Regel erzwingt – funktioniert nicht und wurde nach einem reproduzierbaren
Absturz zurückgebaut.

UBT baut jedes Modul im Editor-Build als eigene DLL. Ein Modul ohne Unreal-Abhängigkeit hat
nicht UEs globales `operator new`/`delete` – das kommt über `PerModuleInline` und zeigt auf
`GMalloc` – und allokiert stattdessen über das CRT. Ein `std::vector`, der im Kern entsteht
und dessen Destruktor im Aufrufer instanziiert wird, wird mit dem einen Allokator angelegt
und mit dem anderen freigegeben:

```
EXCEPTION_ACCESS_VIOLATION
  UnrealEditor_Layrix!operator delete()  [HAL\PerModuleInline.inl:9]
  UnrealEditor_Layrix!ULayrixProjectSubsystem::RunRuleCheck()
```

Das trifft jeden `std::vector` und `std::string` über die Grenze. Reparierbar wäre es nur,
indem der Kern `GMalloc` benutzt – dann braucht er Engine-Header – oder indem kein
besitzender STL-Typ die Grenze überquert. Beides zerstört den Entwurf. Deshalb: ein Binary,
ein Heap, Trennung auf Verzeichnisebene.

### Konventionen

**Einheiten.** Der Kern rechnet in **Millimetern** – die Konvention aus CAD und
Maschinendatenblättern. Unreal rechnet in Zentimetern. Die Umrechnung passiert ausschließlich
in `LayrixUnits.h`. Taucht irgendwo sonst ein Faktor `0.1` oder `10.0` für Einheiten auf, ist
das ein Fehler.

**Koordinatensystem** eines Objekts, identisch zur Unreal-Konvention:

- `+X` = vorne (Richtung der Bedienseite)
- `+Y` = rechts
- `+Z` = oben

Der Ursprung liegt im **Mittelpunkt der Standfläche**, nicht im Volumenmittelpunkt – Maschinen
stehen auf dem Boden, und Stockwerks-Offsets werden damit zur reinen Addition auf `Position.Z`.

**Wahrheit.** `Layrix::Project` ist die einzige Quelle. Actors sind Projektionen und besitzen
keinen eigenen Zustand außer ihrer Id. Wer einen Actor verschiebt, schreibt in den Kern zurück
und lässt sich von dort neu setzen.

## Bekannte Grenzen dieses Standes

- **Kollisionsprüfung ist Broad-Phase.** Achsparallele Hüllen; bei gedrehten Objekten
  konservativ, schlägt also eher zu früh an. Die exakte OBB-Prüfung als Narrow-Phase fehlt.
- **Regelprüfung ist O(n²).** Bei einigen hundert Objekten unkritisch. Ab Tausenden braucht es
  ein Gitter oder BVH davor; die Signatur von `CheckProject` bleibt dabei gleich.
- **Maschinen sind Platzhalter-Quader.** Erst der CAD-Import bringt echte Außenkonturen; bis
  dahin tragen Kantenlinien wie in einer technischen Zeichnung, Farbe nach Objektart und
  Bodenmarkierungen die Darstellung.
- **Die Einfärbung nutzt `/Engine/BasicShapes/BasicShapeMaterial`.** Das trägt einen
  Vektorparameter `Color` und reicht fürs Gerüst, ist aber ein Engine-Asset – ein eigenes
  Material gehört auf die Liste, sobald das Projekt eigene Assets bekommt.
- **Kein Rahmen-Ziehen** zur Auswahl mehrerer Objekte – nur Strg-Klick und Strg+A.
- **Ungespeicherte Änderungen** fängt nur das Menü ab; das Fenster-X wird nicht abgefangen.
- **Ungespeicherte Änderungen**: Neues Projekt, Öffnen und Beenden über das Menü fragen nach
  (Speichern / Nicht speichern / Abbrechen). Das Schließen über das Fenster-X umgeht die
  Nachfrage – es wird nicht abgefangen.
- **Fördertechnik sind Platzhalter-Quader**, nicht aus Linien erzeugt.
- **Keine dockbaren Panels.** Das Layout steht fest, nur die rechte Trennlinie ist verschiebbar.
  `FTabManager` und `SDockTab` liegen in der Laufzeit-Slate und wären der nächste Schritt.
- **Keine Symbole in der Werkzeugleiste**, nur Text – Symbole wären das erste Asset.
- **Nanite und Lumen sind konfiguriert, aber ungenutzt.** Die Platzhalter-Würfel profitieren
  nicht davon. Der erste Start nach der SM6-Umstellung kompiliert die Shader neu – auf vier
  Kernen dauert das spürbar, danach liegt es im Cache.

## Speichern und Öffnen

Layrix benutzt die **Datei-Dialoge von Windows** – mit freier Ordnerwahl, Überschreiben-
Nachfrage und den gewohnten Tastenwegen. `Strg`+`S` speichert still an denselben Ort, solange
das Layout schon einen hat, sonst öffnet sich der Dialog. `Strg`+`Umschalt`+`S` ist „Speichern
unter…", `Strg`+`O` öffnet.

Aufgerufen wird der Dialog direkt über COM (`IFileDialog`) in
[LayrixFileDialog.cpp](Source/Layrix/Private/LayrixFileDialog.cpp), **nicht** über Unreals
Modul `DesktopPlatform`: das liegt unter `Source/Developer` und fällt im Shipping-Build weg.
Eine ausgelieferte Anwendung könnte dann nicht mehr speichern.

`Saved/Layouts` ist nur der vorgeschlagene Startordner, kein Zwang – ein Layout kann neben den
Projektunterlagen des Kunden liegen.

## Speicherformat

Layouts liegen als Text mit der Endung `.layrix`:

```
layrix 1
project Demo-Fabrik
grid 100
---
name Presse P-400
kind machine
pos -10000 0 0
rot 0
size 3000 2600 3400
clear 1500 800 600 600
operator front
mass 12500
```

Ein Schlüssel je Zeile, Wert ist der Rest der Zeile – Namen brauchen deshalb keine
Anführungszeichen. Kein JSON und nichts Binäres, und das ist der Punkt: das Konzept sieht
später Versionierung und Freigabeprozesse vor. Ein Format, dessen Unterschiede in einem
gewöhnlichen Diff lesbar sind, beantwortet „was hat sich seit der letzten Freigabe geändert"
mit jedem vorhandenen Werkzeug. Bei einer Binärdatei bräuchte es dafür erst ein eigenes.

Unbekannte Schlüssel werden überlesen: eine ältere Fassung kann eine neuere Datei öffnen,
ohne daran zu scheitern – sie verliert nur, was sie nicht kennt.

## Undo

`Layrix::History` legt vollständige Kopien des Projekts ab statt einzelner
Rückgängig-Verfahren je Operation. Das ist möglich, weil `Project` flach und kopierbar ist:
ein Objekt sind rund 200 Byte, ein Layout mit tausend Maschinen also etwa 200 kB je Schritt.

Zusammengehörige Änderungen klammert `BeginEdit` / `EndEdit` zu **einem** Schritt. Ein
Ziehvorgang über hundert Frames wird so zu einem einzigen Rückgängig, ebenso das Drehen
einer Auswahl von zwölf Objekten. Verschachtelte Klammern werden zusammengefasst; ändert
sich zwischen Anfang und Ende nichts, entsteht kein Eintrag.

## Weitergeben als Programm

```bash
"D:\Epic Games\UE_5.8\Engine\Build\BatchFiles\RunUAT.bat" BuildCookRun -project="C:\Users\Angelo\Desktop\Laryx\Layrix.uproject" -noP4 -utf8output -platform=Win64 -clientconfig=Development -cook -build -stage -pak -archive -archivedirectory="C:\Users\Angelo\Desktop\Layrix-Programm" -nocompileeditor -unattended
```

Ergebnis: ein Ordner `Windows` (~1 GB), darin `Layrix.exe`. Den **ganzen Ordner** zippen und
weitergeben – die Engine steckt mit drin, der Empfänger braucht kein Unreal, nur Windows
64-Bit mit DirectX 11/12. Läuft etwas schief, liegt das Protokoll beim Empfänger unter
`Windows\Layrix\Saved\Logs\Layrix.log`.

Bewusst **Development statt Shipping**: Shipping schreibt kein Log, und
`bUseLoggingInShipping` verlangt eine eigene Build-Umgebung, die eine installierte Engine
nicht hergibt. Für Weitergaben im Team ist das Log wichtiger als die letzten Prozent Tempo.

Da das Programm nicht signiert ist, warnt Windows SmartScreen beim ersten Start
(„Unbekannter Herausgeber") – „Weitere Informationen → Trotzdem ausführen" startet es.

1. **CAD-Import.** Der geschäftskritische Teil. Datasmith deckt STEP, Parasolid, SolidWorks,
   Inventor und Creo ab, aber der CAD-Import ist editor-seitig. Import zur Laufzeit in einer
   ausgelieferten Anwendung braucht einen anderen Weg und hängt an CAD-Interop-Lizenzen von
   Drittanbietern. Muss früh geklärt werden – es entscheidet über die Produktarchitektur.
2. **Unreal-Lizenz.** Epic hat für Nicht-Spiel-Anwendungen ein Seat-basiertes Modell. Relevant
   für das Abo-Geschäftsmodell, direkt bei Epic zu verifizieren.
3. **Serialisierungsformat.** Muss versionierbar und diff-fähig sein, wenn später
   Versionierung und Freigabeprozesse dazukommen.
