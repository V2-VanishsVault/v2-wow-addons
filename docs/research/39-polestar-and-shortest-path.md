# Polestar and Shortest Path Forever together

Research note 39. Status: read on 2026-12-30 for the owner's question whether Shortest Path Forever and Polestar can work well together, and for two faults they saw in the game. Sources: the installed Polestar 0.5.1 and Shortest Path Forever 1.62.0, read only; nothing is copied. Our own adapter is `addons/GuideTandem/Guides/ShortestPath.lua`. No plugin named Daylight SPF is installed, so it was not read.

Limits: this is what the source says. Nothing was tried in the game.

## Why it feels clumsy

| What you see | Why | Where |
| --- | --- | --- |
| Polestar's arrow goes away by itself | Polestar steps aside while Shortest Path Forever runs a journey that is not Polestar's. It does not say so in its window | `Polestar/Nav/Handoff.lua`, `look()` and `Nav.HandedOff()` |
| Such journeys start without a click | Shortest Path Forever follows RestedXP, Guidelime, OpenXP, TomTom arrows and map pins from the start. The owner has RestedXP and Guidelime installed next to Polestar | `ShortestPathForever/Core/Core.lua`, lines 112 to 129 |
| Two arrows and two routes for a short time | Polestar never asks Shortest Path Forever in a fight. A journey that starts or ends then is noticed after it | `Handoff.lua`, `look()` |
| Steps come late | Shortest Path Forever refuses each new journey in a fight, so Polestar holds the step back until the fight ends | `ShortestPathForever/Core/API.lua`, lines 585, 603 and 608 |
| Two windows with a journey | Polestar lists the parts of a trip in its own panel, Shortest Path Forever in its column. Our switch "Stand beside the guide" puts the column next to the guide, where the two are easy to mix up | `Guides/ShortestPath.lua` |
| Nobody finds the cure | Polestar has one switch for all of this. It is off at the start and stands deep in its options, under Integrations | `Polestar_Options/Nav/Options.lua`, line 111 |

## What Polestar can do already

Its setting `nav.spfHandoff`, "Hand guiding to Shortest Path Forever":

- **On:** Polestar sends each step as one stop through the other's public API. Its own arrow, trail, route lines, trip steps, travel button, transport alerts and map clicks stop. The guide window and the map pins stay. If Shortest Path Forever refuses a stop or finds no way, Polestar guides to that one itself.
- **Off:** Polestar guides alone. It steps aside only for a journey that is not its own.

So one of them guides and the other is quiet. That is the clean arrangement we were asked to look for, and it is Polestar's own code, kept up by its author.

## What was weighed

| Way | For | Against |
| --- | --- | --- |
| Show Polestar's switch on our page | One row. No hook, no saved setting of ours, no second hand-off | It uses two names inside Polestar, so an update can take the row away |
| Send the steps ourselves | Would not need Polestar's switch | Does again what Polestar does, and both would send |
| Take our support out | Less code | The clumsy part is between those two AddOns and would stay. The journey's look and place serve the other guides too |

Decision: the first, in [ADR-0151](../decisions/ADR-0151-polestars-target-list-its-mark-and-who-shows-the-way.md).

## What we cannot mend

- A new step in a fight waits for its end while Shortest Path Forever guides. That is its rule. With Polestar as the guide it does not happen.
- A journey that Shortest Path Forever starts for another guide AddOn. We do not write its settings. Our page says what is going on and how to end it: `/path clear`, and its options for guides.

## The two faults

- **The rows under the guide window** are Polestar's own target list (`Polestar/QoL/Buttons.lua`): up to eight secure buttons, made when they are needed. Our skin's colors reached them, but not the light line, the control color and the dark rim that the buttons in the window have. Polestar's Skin API 2 hands each row to a skin (hook `actionButton`, kinds `targetRow` and `targetMark`) after it has painted it, in a fight too.
- **The mark of the current step** is a line 2 wide at the row's left edge, at 0 (`Polestar/UI/GuideFrame.lua`, lines 963 to 969). DaylightUI's border is drawn over the window's edge, so it covers most of the line. Polestar has settings for its width and color, but none for its place. Every mark goes through `GuideFrame.ShowMark`.
