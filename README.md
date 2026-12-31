# DiceLock

**R.I.P. 123456. A 100% offline, free & open-source 3D Diceware passphrase studio.**

Built in Godot 4.8 for Windows and Linux (`x86_64`).

> **Support Your Community:** DiceLock is 100% free and open source under **GPL-3.0**. If you use and enjoy this app, please consider making a small donation to your **local food bank**.

---

## Security & Privacy
- **100% Offline:** Zero network connections, zero analytics, zero telemetry, and file logging disabled.
- **OS CSPRNG:** Every dice roll, number group, random capitalization, random symbol, and Backup PIN is drawn from your OS's cryptographically secure random number generator via Godot's `Crypto.generate_random_bytes()` with unbiased rejection sampling (verified by a 60,000-roll chi-squared test on every build).
- **CSPRNG-First, 3D Visuals-Second:** Dice outcomes are chosen cryptographically *before* the throw; the 3D bounce/tumble animation lands smoothly on the exact CSPRNG faces.
- **Zero Secret Persistence:** Generated passphrases and PINs live strictly in memory and are cleared when closed or exited.
- **Safe Clipboard Auto-Clear:** Optional 15s / 30s / 60s clipboard timer that clears your clipboard *only* if it still holds the secret you copied.

## Features
- **Passphrase Mode:** Official EFF Large (7,776 words · 5 dice), EFF Short #1 (3–5 letter words), and EFF Short #2 (memorable · unique 3-letter prefix), plus live modifiers (`+ Numbers`, `+ Random Caps`, separators) and one-click Security Presets (*Master Vault*, *Strict Website*, *Short Wi-Fi*, *Backup PIN*).
- **Free Roll Mode:** Tactile 1–10 3D dice sandbox with live sum.
- **Batch & Paper Recovery Sheet (`B`):** Generate 3–12 passphrases at once and export a clean offline printable HTML recovery card.
- **Mini-Tray (`Mini`):** Compact Always-on-Top corner widget.
- **4 Dice Materials & 4 Tabletop Themes:** *Obsidian & Gold*, *Classic Ivory*, *Brushed Brass*, and *Crimson Enamel* dice on *Obsidian & Gold*, *Walnut & Felt*, *Midnight Slate*, and *Cozy Oak* trays.

## Running & Building From Source
- **Run in Godot 4.8:**
  ```bash
  godot --path .
  ```
- **Run all 5 automated headless test suites & build Windows + Linux releases:**
  ```bash
  ./scripts/build_release.sh 1.0.0
  ```

## License & Attribution
- **DiceLock** is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).
- The bundled EFF Diceware wordlists (`data/wordlists/eff_*.txt`) are created by the Electronic Frontier Foundation ([eff.org/dice](https://www.eff.org/dice)) and licensed under **Creative Commons Attribution 3.0 United States (CC BY 3.0 US)**, used unmodified.
- DiceLock is an independent project and is not affiliated with or endorsed by the EFF.
