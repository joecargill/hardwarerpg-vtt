# Hardware RPG Ruleset Reference for Agents

This guide captures ruleset mechanics from `../hardwarerpg` that are essential for working on **Hardware RPG VTT** and are not obvious from the Rails codebase alone.

---

## 1. Attributes & Stamina

- **Three Attributes:**
  - **BOD** (*Body*, DB column `body`): Physical power, lifting, breaking, resisting toxins/Critical Damage.
  - **AGL** (*Agility*, DB column `agility`): Poise, speed, reflexes, sneaking, dodging, acting first in combat.
  - **CTL** (*Control*, DB column `control`): Persuasion, composure, technology/cyberware interface, hacking saves. *(Note: the ruleset markdown abbreviates Control as `CTR`, while the VTT UI uses `CTL`.)*
- **Base / Max / Current Values:**
  - **Base** (`*_base`): Natural baseline determined at character creation by rolling `3d6`.
  - **Max** (`*_max` + dynamic modifiers): Operational ceiling. Initially equals Base, but can be modified by installed `advanced` cyberware (e.g., **Full Body Conversion** sets Max BOD to `19` and costs `5 Max CTL Cost`; **Chrome Compressor** has `-3 Max CTL Cost` to offset itself and up to 3 other installed cyberware without raising Max CTL above its pre-cyberware ceiling).
  - **Current** (`body`, `agility`, `control`): Effectiveness in the moment, capped at Max (`effective_stat` clamps `body`, `agility`, and `control` to `max_stat`). Reduced by attribute damage.
- **Stamina** (DB columns `stamina`, `stamina_max`; formerly HP):
  - Rolled as `1d6` at character creation.
  - Has **Current and Max only** (no `Base`).
  - Represents ability to avoid damage and endure stress, not physical health.
  - While the character is **Deprived** (see §5), Stamina cannot be increased (via resting, manual steppers, or raising Max Stamina).
  - When all 10 Pack slots are occupied (`inventory_full?`), `effective_stamina` drops to `0` until a slot is freed.
- **Status Alerts (Priority Order):**
  - Character and Party headers display the highest-priority active status alert:
    1. **Dead** (`Current BOD = 0`, highest priority)
    2. **Cyberpsychosis** (`Current CTL = 0`)
    3. **Paralyzed** (`Current AGL = 0`)
    4. **Encumbered** (10/10 Pack slots occupied)
    5. **Exposed** (`Current Stamina = 0` without a full Pack)
- **Character Background, Traits, Age & Bond:**
  - At character creation, players choose or roll a predefined **Background** (`Corpo`, `Street Kid`, or `Nomad`), and can enter or roll **Age** (`2d20+10`), **Creds** (`3d6 × 20`), **Bond**, and eight `d10` **Character Traits** (`Physique`, `Skin`, `Hair`, `Face`, `Speech`, `Clothing`, `Virtue`, `Vice`). Starting items per background are planned for a later phase.

---

## 2. Defenses: Armor & Buffer

- **Armor** (physical damage reduction) and **Buffer** (stress reduction) are **independent resources**, each capped at **3** (`Character::Stats::MAX_ARMOR = 3`, `Character::Stats::MAX_BUFFER = 3`).
- Both use the same stacking rule:
  - **Base** values (`1`–`3`, e.g. Combat Jacket `1`, Assault Suit `2`) do **not** stack; the highest base value wins.
  - **Bonus** values (`+1`–`+3`, e.g. Helmet `+1`, Riot Shield `+1`, Cyberdeck `+1`) stack additively on top of base protection, up to the cap of `3`.
- **Where protection comes from:**
  - Protection items (and `protection` Cyberware) can grant **Armor**, **Buffer**, or **both** simultaneously (e.g., `Onizuka Deepdive Netsuit` grants `1 Armor` and `1 Buffer`).
  - Non-cyberware Protection items in the character's **Pack** contribute to Armor/Buffer only when explicitly **Equipped** (`equipped: true`).
  - **Cyberware** items only contribute to Armor/Buffer when placed in the character's **Installed Cyberware** container (where they are always equipped; cyberware sitting in the Pack is carried, not installed).
  - Trashed items and items in party containers do not contribute.

---

## 3. Cyberware & Installed Cyberware

- **Cyberware** items can combine zero or more optional subtypes simultaneously:
  - **Weapon** (`die_sides`): Associated attack die (`d4`–`d12`, optional `dual_wield`).
  - **Protection** (`armor_kind` + `armor_value`, `buffer_kind` + `buffer_value`): Grants Armor, Buffer, or both when installed.
  - **Trigger** (`trigger_die_sides` + `trigger_effect`): Active trigger die (`d4`–`d12`) and stress-activated effect text.
  - **Advanced** (`cyberware_ctl_cost` + `BOD`/`AGL`/`CTL` modifiers): Custom Max CTL cost (default `1` when `Advanced` is not chosen) and attribute modifiers (only supported on Cyberware).
  - **Cosmetic** (`cyberware_cosmetic: true`): Cosmetic implant (`cybernetic-limb`, `synthetic-skin`, `glamour-hair`, or custom) defaulting to `0 CTL Cost`.
- **Installed Cyberware Container:**
  - Every character has a dedicated `Installed Cyberware` container (`kind: "cyberware"`), shown **only on the PC sheet** (`/characters/:id`), not on the Party view.
  - Installed cyberware does **not** occupy Pack inventory slots.
  - Only `cyberware` items can be placed in `Installed Cyberware` (enforced on create, move, swap, and trash restore).
  - **By default, each active item in `Installed Cyberware` costs `1` Max CTL** (`cyberware_ctl_cost: 1`), while specialized implants can specify custom costs (e.g., `0` for Cosmetic, `5` for Full Body Conversion, `-3` offset for Chrome Compressor), with net cost clamped at `>= 0` and Max CTL clamped at `>= 0`.
  - Positive-cost cyberware cannot be installed if it would push Max CTL below `0`; `0`-cost cosmetic cyberware and offsetting (negative-cost) cyberware can be installed even at Max CTL `0` (and cosmetic cyberware does not consume Chrome Compressor's offset).

---

## 4. Hacks

- **Hacks** (`item_category: "hack"`) occupy 1 Pack inventory slot and behave like Weapons in the item form (selecting a stress die `d4`–`d12` and optional tags).
- In the ruleset, deploying a Hack requires holding a Cyberdeck and rolls the Hack's stress die.

---

## 5. Wounds, Strain & Fatigue

- **Wounds**, **Strain**, and **Fatigue** occupy 1 Pack slot each and fill in normal top-down order (`first_available_slot`, slot 1 onward).
- **Pack-Scoped Movement:** Wounds, Strain, and Fatigue are unmovable pack-bound entries: they cannot be manually moved or swapped within the Pack or moved into Petty or other containers, though they shift automatically when adding or toggling a **bulky** (2-slot) item requires contiguous space.
- **Deprived:** A character lacking a crucial need (food, rest, air) is Deprived. In Terminal it is a manual character status (`characters.deprived`, toggled on the character sheet via `Characters::DeprivationsController`), not a Pack item and not part of `Item::Conditionable`. While Deprived, **Rest**, **Sleep**, and **Healing** restore no Stamina, **Sleep**/**Healing** clear no Fatigue, and **Healing** restores no Attributes; manual Stamina increases (`+` stepper / `adjust_stat!("stamina", +n)`) and implicit Stamina increases from raising `stamina_max` (via Recovery improvement or Character Edit) are also blocked (decreasing Stamina and adjusting Attributes remain allowed); Wounds and Strain still advance and Healing creds are still charged. Nothing sets or clears Deprived automatically, and the "one Fatigue per day Deprived" rule is not automated.
- **Fatigue & Recovery:** Fatigue has no severity, source, or effect text; multiple Fatigue entries can accumulate in a Pack and count toward the 10-slot limit (`Encumbered` / `effective_stamina = 0` at 10/10). The **Recovery** menu on the character sheet supports **Rest** (restores underlying Stamina even while Encumbered), **Sleep** (clears all Fatigue and restores Stamina), and **Healing** (advances Wounds/Strain, clears Fatigue, automatically restores lost Attributes at 1+ week / `7+` days, and automatically deducts Hospital/Rehab creds).
- **Wound & Strain Recovery:** Each condition requires `severity × 7` recovery points (`1 pt/day` at **Home** = `severity` weeks; `7 pts/day` in **Hospital** at `200 cr/day` for Wounds or **Rehab** at `100 cr/day` for Strain = `severity` days). Settings can be mixed across rest sessions, and conditions are automatically removed from the Pack once fully recovered.
- **Post-Recovery Stat Improvement Rolls:** When a character finishes recovering and reaches `0` Wounds (or `0` Strains) via Recovery, Terminal automatically rolls and applies a stat improvement (`Character::RecoveryImprovement`) using the highest severity recovered in that cycle (`Superficial (1)` has no effect; manual deletions bypass improvement rolls) and reports the applicable condition, rolls made, and result in the modal:
  - **Minor (`2–3`):** Roll `1d6`; if higher than Max Stamina, take the new result.
  - **Serious (`4–5`):** Wound rolls `1d6` (`1–3` BOD, `4–6` AGL) then `3d6` vs Base (`+1`, max `18`). Strain rolls `3d6` vs Base CTL (`+1`, max `18`).
  - **Major (`6–7`):** Roll `2d6`; if higher than Max Stamina, take the new result.
  - **Critical (`8–9`):** Wound rolls `1d6` (`1–3` BOD, `4–6` AGL) then `3d6` vs Base (`+1d6`, max `18`). Strain rolls `3d6` vs Base CTL (`+1d6`, max `18`).
  - **Lethal (`10+`):** Roll `3d6`; if higher than Max Stamina, take the new result.
- **Scars Log:** Recovering from any Wound or Strain above `Superficial` (`2+`) records a permanent **Scar** on the character sheet as a numbered list in the order received, using its descriptive name (e.g., `01. Gunshot: Clean through`, `02. Cutting: Severed muscle (+2 BOD)`, `03. Stress: Burnout`) and noting any stat improvement delta gained inline.
- **Severity, Source, and Effects:**
  - **Wound (`Wound (X)`):** Severity `1..12`, Source is `Gunshot`, `Cutting`, or `Crushing`.
  - **Strain (`Strain (X)`):** Severity `1..12`, Source is always `Stress`.
  - Severity + Source map to the `../hardwarerpg/playtest/wounds-and-strain.md` Severity/Effect table (`Superficial` 1, `Minor` 2–3, `Serious` 4–5, `Major` 6–7, `Critical` 8–9, `Lethal` 10+).
  - **VTT Scope:** Effects are displayed as reference text only (not mechanically applied by the app). 1d8 wound locations are omitted.

---

## 6. Party Containers & Currency

- Default party container presets are **Motorcycle** (2 slots), **Car** (6 slots), **Van** (10 slots), and **Vault** (30 slots), plus custom containers (`1..100` slots).
- The ruleset currency is **Creds** (stored in the `gold` column on `parties` and `characters`, displayed as `Creds` in the UI).
