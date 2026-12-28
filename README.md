# Tool-updater

Werkt met één klik al je tools bij die als git-map op je Windows-computer staan. Eigen wijzigingen blijven altijd staan.

*English: updates every git folder on your Windows computer in one click and never touches your own changes. The window has an English button.*

![Het venster na een ronde: overgeslagen mappen met de reden, bijgewerkte mappen met wat er nieuw is, en de rest](docs/window-nl.png)

## Beginnen

Je hebt Windows 10 of 11 en [Git](https://git-scm.com/downloads/win) nodig.

1. Open de map waar je tools in staan en voer daar uit: `git clone https://github.com/svgbml/tool-updater`
2. Dubbelklik in de nieuwe map op `Update-tools.cmd`. Het bijwerken begint meteen.
3. Klik op *Snelkoppeling op bureaublad* om hem voortaan vanaf je bureaublad te starten.

Liever zonder opdracht? Pak [Tool-Updater.zip](https://github.com/svgbml/tool-updater/releases/latest/download/Tool-Updater.zip) uit in de map met je tools. Windows kan bij een gedownload bestand eerst om bevestiging vragen.

De updater kijkt in de map waar hij zelf in staat, en één niveau dieper als een map zelf geen git-map is. Met *Andere map* kies je een andere plek.

## Wat hij wel en niet doet

Hij haalt van elke map de huidige branch op en schuift die alleen vooruit naar de versie op GitHub ([`git merge --ff-only`](https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---ff-only)). Hij stuurt niets naar GitHub, wisselt niet van branch en verwijdert geen commits.

Een map wordt overgeslagen, met de reden erbij, als:

| Situatie | Waarom |
| --- | --- |
| Er zijn gewijzigde bestanden zonder commit | Oud en nieuw zouden door elkaar lopen |
| Er zijn eigen commits en ook nieuwe op GitHub | Samenvoegen is jouw keuze |
| Een nieuw bestand heet hetzelfde als een eigen bestand | Ook als git dat bestand negeert, want standaard [overschrijft git genegeerde bestanden](https://git-scm.com/docs/git-merge#Documentation/git-merge.txt---no-overwrite-ignore) |
| Een bestand is open in een ander programma | Git zou halverwege stoppen |
| Een merge of rebase is niet afgemaakt | Die moet eerst klaar |
| De branch staat niet (meer) op GitHub | Er is niets om op te halen |
| GitHub is niet bereikbaar of vraagt om aanmelden | Er komt geen inlogvenster per map |

Eigen losse bestanden die git nog niet kent, houden het bijwerken niet tegen en blijven staan.

## Goed om te weten

- Hij werkt de code bij. Apps die je apart hebt geïnstalleerd, zoals een Android-app, werken zichzelf bij.
- Submodules en Git LFS zijn niet getest.
- De updater staat zelf ook in een git-map en werkt zichzelf dus mee bij. Dat geldt niet voor *Download ZIP* op GitHub.
- Hij gebruikt de aanmelding die Git al bewaart. De gekozen map en taal staan in `%LOCALAPPDATA%\Tool-updater`.

## Voor ontwikkelaars

Geschreven in PowerShell met een WPF-venster: beide zitten in Windows, dus er is niets te installeren of te bouwen. `engine.ps1` zoekt en werkt bij, `app.ps1` is het venster en `text.ps1` bevat de teksten.

```
powershell -ExecutionPolicy Bypass -File test.ps1    # tests met verzonnen repositories
powershell -ExecutionPolicy Bypass -File demo.ps1    # maakt de plaatjes in docs/ met het echte venster
```

Nieuwe versie: een push naar `main` is genoeg voor wie de updater al heeft. Voor een release verhoog je `version.txt`, pas je `notes.md` aan en start je bij *Actions* de workflow *Release*.
