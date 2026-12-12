# Deník formy v hodinkách

Aplikace pro Garmin Epix Pro, která ukazuje plán z Deníku formy na dnešek a další tři dny: běh, posilovnu s cviky, Bonnie a poznámky včetně kroků pro hodinky. Jen ke čtení.

## Jak to funguje

1. Plánovaná úloha v Claude dvakrát denně přečte plán a posilovnu z Deníku formy a uloží je jako malý textový soubor `watch/plan.txt` do tohoto soukromého repozitáře.
2. Aplikace v hodinkách si soubor při otevření stáhne přes telefon (GitHub API s tokenem jen pro čtení) a uloží si ho, takže funguje i bez telefonu.
3. V přehledu widgetů (glance) je vidět jeden řádek s dnešními tréninky.

## Ovládání

- Nahoru a dolů, nebo táhnutí prstem: posun v textu dne
- Start/Stop nebo klepnutí: další den
- Zpět: zavřít

## Instalace

### 1. Token pro hodinky

GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token.

- Repository access: Only select repositories → tento repozitář
- Permissions → Repository → Contents: **Read-only**
- Expiration: 1 rok (pak vytvořit nový a aplikaci znovu sestavit)

### 2. Nástroje na Macu

1. Nainstalovat Visual Studio Code a v něm rozšíření **Monkey C** (od Garminu).
2. Stáhnout **Connect IQ SDK Manager** z developer.garmin.com/connect-iq/sdk, přihlásit se účtem Garmin, stáhnout aktuální SDK a v záložce Devices zařízení Epix Pro.
3. Ve VS Code: Cmd+Shift+P → `Monkey C: Verify Installation`, pak `Monkey C: Generate a Developer Key`.

### 3. Nastavení a sestavení

1. Zkopírovat `garmin/source/Config.mc.example` na `garmin/source/Config.mc` a doplnit repozitář a token. Soubor se do GitHubu neposílá.
2. Otevřít složku `garmin` ve VS Code, Cmd+Shift+P → `Monkey C: Build for Device` → vybrat velikost svých hodinek (epix2pro42mm, 47mm nebo 51mm).
3. Vznikne soubor `.prg` ve složce `bin`.

Před nahráním do hodinek jde aplikaci vyzkoušet v simulátoru: `Monkey C: Run` (simulátor stahuje data přes internet počítače).

### 4. Nahrání do hodinek

1. Připojit hodinky kabelem. Na Macu je potřeba aplikace pro přenos souborů z hodinek, například OpenMTP (zdarma).
2. Zkopírovat `.prg` do složky `GARMIN/APPS` v hodinkách.
3. Odpojit hodinky. Widget Deník formy přidat do přehledu widgetů: v hodinkách upravit seznam přehledů a přidat ho.

## Soubory

- `garmin/` aplikace pro hodinky (Monkey C)
- `sync/build_watch.py` převod plánu z Deníku na `watch/plan.txt`
- `watch/plan.txt` data pro hodinky, přepisuje je plánovaná úloha
