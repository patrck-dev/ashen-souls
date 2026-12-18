# Heroes — approved visual redesign

Status: visual direction approved; implementation and asset production pending. Reference: developer-approved screenshot supplied in ChatGPT, 1221×670. Obtain the reference PNG from the developer before implementation.

## Layout
At 1920×1080 use proportional reference coordinates: header 0–11% height; roster x 1–33%, y 17–95%; portrait x 33–62%; details x 63–98%, y 15–97%. Preserve background and official sprites. At 1280×720 keep all right-panel sections visible without scrolling. Use containers and minimum sizes, not a flattened screenshot.

## Shared header
Official logo left, centered serif navigation, Ashes and Hero Souls icons with small labels above large values, settings right. Dark charcoal background, thin bronze bottom rule, amber selected tab. Shared component; preserve navigation and localization.

## Roster
Four columns, continuous tier order, subtle gray/blue/lilac backgrounds, thin tier-tinted borders, golden selected outline, upper-left awakening emblem. Keep silhouettes and keyboard sequential navigation; no OS focus rectangle on roster. Maintain scrollbar clearance if required.

## Details
Three stacked framed sections: ATTRIBUTES, ABILITIES, MASTERY. Use compact stat rows with icon, label, effective value and optional gold bar. Bars must use documented fixed comparison ranges, not arbitrary values; omit if no meaningful scale exists. Base and effective values accessible in tooltip. Preserve all actual stats, including attack interval and projectile speed where applicable. Two ability cards only: basic and special; tooltip and click reveal localized actual descriptions, cooldown, damage and other parameters. No scroll in main details panel.

Mastery: exactly five diamond nodes connected I → II → III → IV → V, no branches. Icons represent actual effects. Distinguish purchased, available, locked and selected. Compact selected upgrade title, effect, Hero Souls cost and BUY UPGRADE button. Preserve purchase logic, prerequisites and awakening restrictions. No new stats or mechanics.

## Reusable materials
Create under assets/runtime/ui/heroes_redesign/ only missing assets after inventory of existing official assets. Use transparent PNG or scalable SVG for ornaments, icons and frames; no baked text. Use StyleBoxTexture with nine-slice margins or StyleBoxFlat where sufficient. Needed: panel frame, tier tile borders, gold selection border, ability frame, diamond node frame, connector, bronze button, header tab, divider, stat bar track/fill, stat icons. Reuse official logo, resource icons, class portraits and awakening emblems. Suggested palette charcoal #111114, bronze #755538, gold #E5B66A, ivory #E8DDC5, muted blue #52769D, lilac #88659D. Values are starting points; compare against reference.

## Implementation
Inspect scripts/ui/metaprogression_view.gd and existing shared header/theme. Preserve smooth text rendering and nearest central sprite. Use native controls, reusable theme resources and data-driven binding. Localize EN/PT-BR. No save migrations or gameplay changes.

## Acceptance
Compare F5 screenshots at 1280×720 and 1920×1080 against approved reference. No clipped text or right-panel scrollbar. Verify mouse and arrow navigation, tooltips, both ability cards, five mastery states and purchase using isolated test profile. Check shared header on other lobby screens. Report changed files, screenshots, tests and remaining visual differences; stop for approval.
