# Glossary: web terms to Lua and WoW terms

The owner comes from JavaScript, HTML and CSS. This table maps the words used in the brief to the proper Lua and WoW terms, so docs, code, commits and ADRs use the same words. Agents: when the owner uses a term from the left column, name the proper term once and explain why.

## Lua

| Web / brief term | Proper term | Why it matters |
| --- | --- | --- |
| props | **options table** (one table argument to a constructor); "props" is a web word | Lua has no JSX. Never call them "attributes": in WoW that means secure-frame `SetAttribute`, which has combat rules |
| action (a function) | **callback** (a function value, a closure) | Functions are first-class, as in JavaScript: passing one is like `addEventListener(fn)` |
| raw Lua (in a prop) | **a code string compiled with `loadstring`** | That is Lua's `eval()`: full rights, late errors, no tooling. Rejected in ADR-0008 |
| wrapping `window.onerror` (keeping the old one and calling it) | a **chained error handler** (a wrapper): read `geterrorhandler()`, then `seterrorhandler` with a function that calls the old one | The slot holds one function. A later AddOn's wrapper sits in front of Lightning Bug and still passes errors on; Lightning Bug calls this mode `chained` (ADR-0038) |
| throw / catch | **raise** with `error()`; **protected call** with `pcall` / `xpcall` | `pcall(f, ...)` is the `try` around one call; `seterrorhandler` is the one global fallback, like `window.onerror` with a single slot |
| private API | **not exported**: `local` variables, upvalues, the AddOn's private namespace (`local addonName, ns = ...`) | Lua has no access modifiers; private is hygiene, not security |
| type definitions (`.d.ts`) | **LuaLS definition file** (`---@meta`) | Types live in comments the language server checks and the game ignores |
| build (an AddOn) | **package** | Lua is not compiled; the game loads the source files the `.toc` lists |
| package.json | the **`.toc` file** | Name, version, dependencies, saved variables and the file load order |
| semver, API version | a **contract version**, not the LibStub minor | LibStub's minor only decides which loaded copy of a library wins. What another AddOn may rely on has a version of its own, as DaylightUI's plugin API does |

## WoW UI

| Web / brief term | Proper term | Why it matters |
| --- | --- | --- |
| dropdown, `<select>` | a **dropdown menu**. Blizzard's own is the Menu system (`DropdownButton`, `MenuUtil`); DaylightUI draws its own on its options pages | "Menu" in Blizzard's code means that whole system, including right-click context menus, such as the one on Lightning Bug's button (ADR-0097) |
| color picker, swatches (`<input type="color">`) | Blizzard's **`ColorPickerFrame`**, and Lustre's **swatch panel** beside it: a grid of our own buttons, one per V2 color or gradient | The picker is Blizzard's frame and picks any RGB color. The panel must be its child, because the picker cancels on a click outside itself (ADR-0104) |
| window | **frame**; Blizzard's large windows are **UI panels**; HUD pieces are **Edit Mode systems** | Each kind is positioned by a different mechanism |
| component | **widget** built from **widget types** (Frame, Button, EditBox, StatusBar) and **regions** (Texture, FontString, MaskTexture), often from a **template** plus a **mixin** | Blizzard's "UI widgets" (Blizzard_UIWidgets) are a separate, server-driven system |
| trigger (a click) | **script handler** (`OnClick`, `OnEnter`), set with `SetScript` or `HookScript` | In WoW an **event** is a game event (`RegisterEvent("PLAYER_LOGIN")`): the reverse of DOM vocabulary |
| styles / CSS | **imperative widget calls** (`SetColorTexture`, `SetGradient`, `SetVertexColor`, nine-slice, `AnimationGroup`), often driven by **tables** of looks | No cascade: code applies every style |
| set styles on Blizzard windows | **skinning** (restyle in place) versus **replacing** (park Blizzard's frame, show our own) | Different risks: replaced windows were DaylightUI's main source of bugs ([research 03](research/03-daylightui-study.md)) |
| animations | **AnimationGroup** and **Animation** objects | Close to CSS keyframes, but width, height and anchors cannot be animated |
| Tailwind "action system" | **state variants** (`hover:`, `data-[state=open]:`) | Tailwind has no action system. In Lua a script handler sets the look of each state |
| color tree | a **color family** (V2's word; designers also say **ramp**): one hue's 19 steps, `azure-05` (darkest) to `azure-95` (lightest) | The order is the reverse of Tailwind's, where `50` is the lightest (ADR-0023) |
| `rem`, `px` (sizes) | **UI units**: WoW's own size unit, scaled by the UI scale | WoW has no rem, root font size or viewport, so sizes are written in UI units |
| design tokens (StyleX `defineVars`, Tailwind theme) | plain **Lua tables** of colors and sizes, read when a frame is painted | No build step or CSS variables. DaylightUI's accent and theme colors come from its own API |
| `:hover { background: … }` | a **state fill**: a second color or texture that shows while the mouse is over a frame (`OnEnter`, `OnLeave`) | Opaque on purpose: a see-through fill blends with the game world behind it and can make text unreadable |
| readable text color | **contrast ratio** (WCAG 2): 4.5:1 for text, 3:1 for focus rings | Check a new color against the surface it sits on |
| theme, accent | DaylightUI's **theme** (its surfaces) and **accent** (its highlight color, or a gradient) | Players pick both in DaylightUI. Lustre can put a V2 gradient on the accent from its Color page (ADR-0106) |
| gradient preset, gradient library (the V2 packs) | a **gradient pack**: one of the owner's six V2 gradient products, each a set of named CSS gradients. An id is `"<pack>/<name>"` (`"synthwave/black-hole"`). Lustre ships a sampler (ADR-0033) | The packs keep their own commercial license, not the repository's. WoW has no gradient shader, so Lustre uses two colors per texture, or draws a whole gradient into a generated image |
| `mask-image`, `clip-path` | a **mask texture** (`MaskTexture`, `CreateMaskTexture`, `AddMaskTexture`): a texture whose alpha clips other textures of the same frame | It clips by alpha, like `mask-image`; there is no vector `clip-path`. Lustre's portrait looks use them |
| gradient text (`background-clip: text` over a `linear-gradient`) | **per-character color escapes**: each letter wrapped in its own `\|cffrrggbb ... \|r` code in the font string's text | A font string has one color, and a texture cannot be masked by text, so a gradient can only step from letter to letter. The escapes are part of the text: keep the plain words beside it for anything that reads or measures them, and never build them from a secret value |
| `mix-blend-mode` | a texture's **blend mode** (`SetBlendMode`): `BLEND`, `ADD`, `MOD`, `ALPHAKEY`, `DISABLE` | Only these five: `ADD` only lightens and `MOD` only darkens; there is no `overlay`, `screen` or `multiply` with alpha. A 3D look is a highlight texture plus a shade texture |
| tint, `filter`, colorize an image | **vertex color** (`SetVertexColor`): a color multiplied into a texture's pixels; `SetGradient` sets a different one at each edge | Multiply only: a white texture becomes any color, a colored one can only get darker. That is why our textures are white with their strength in alpha |
| `box-shadow` | a **drop shadow** built from eight pieces of the soft-shadow texture (four corners, four edges) | No blur at run time: the softness is baked into the texture, so only the offset, size and color vary |
| `box-shadow: inset` (a recessed well) | a **shade texture** inside the part: a white shape whose alpha is the inner shadow, drawn tinted black with `BLEND` | No run-time blur, so an inset shadow is baked into a texture's alpha once (`scripts/textures.ts`) and only its tint and size vary |
| `color-mix(in oklch, A p%, B)`, `color-mix(..., transparent)` | an **opaque color**, mixed once in code or at build time (`scripts/color.ts`) | WoW blends a see-through fill with whatever is behind it, the game world included, so a solid color is safer |
| `filter: brightness(0.9)` | a **vertex color** of 0.9 on each channel | It can only darken, and it is instant |
| `border` with `border-radius` | a **nine-slice texture** (`SetTextureSliceMargins`), or two masked fills, one inside the other | WoW's masks clip fills, not edge textures. Lustre's borders are generated textures (ADR-0107) |
| 3D, bevel, gloss (baked into art) | **shading layers**: a white fill tinted by vertex color, plus a highlight texture (`ADD`) and a shade texture (`BLEND` tinted black, or `MOD`) | Shading kept out of the color art means one texture set works in every color (Lustre's 3D looks, ADR-0116) |
| `line-height`, `letter-spacing` | `FontString:SetSpacing` (extra UI units between lines); letter spacing has **no equivalent** | A line height becomes extra spacing between lines; letter spacing is left out |
| `prefers-reduced-motion` | a **switch of our own**: Lustre's animations and Lightning Bug's glow can be turned off | WoW passes no system preference to AddOns. The nearest is the game's Accessibility "Motion Sickness" checkbox (CameraKeepCharacterCentered off and CameraReduceUnexpectedMovement on) |
| asset registry, shared fonts and textures | **LibSharedMedia-3.0** (LSM) | Other AddOns' texture and font pickers read it; DaylightUI ships it, and Lustre registers its bar textures there |
| plugin registry, data feed, launcher | a **LibDataBroker (LDB) data object**, shown by **broker display** AddOns | Not a plugin system: LDB only lists launchers and data texts. Lightning Bug publishes one (ADR-0100) |
| minimap button | a **minimap button** drawn by the embedded **LibDBIcon-1.0** library, plus an entry in Blizzard's **AddOn compartment** (the minimap's AddOns menu) | LibDBIcon is the shared library most AddOns use, so button collector AddOns find Lightning Bug's `LibDBIcon10_Lightning Bug` frame (ADR-0091, ADR-0102) |
| class colors | the client's class colors: `C_ClassColor.GetClassColor`, `RAID_CLASS_COLORS`, and the community table `CUSTOM_CLASS_COLORS` | Read at run time, never hard-coded |
| `paint()` a Blizzard element | color its **Texture** or **FontString** after Blizzard's own code did, from a post-hook | State is kept in our own weak table, never on Blizzard's region, to avoid taint (ADR-0016) |
| black box (combat data) | **secret values** | Displayable, not readable; comparing or doing arithmetic raises an error (ADR-0016) |
| repositioning allowed | allowed by policy, but **combat lockdown** still forbids moving **protected frames** in combat | Taint is a separate, older system |
| copy to clipboard | **highlighted EditBox** plus "press Ctrl+C" | `CopyToClipboard` is restricted to secure code: our AddOns never call it (ADR-0096, [research 27](research/27-copying-to-the-clipboard-from-addon-code.md)) |
| close on Escape | **keyboard propagation**: the frame takes keyboard input (`EnableKeyboard`) and lets keys go on to the game's bindings (`SetPropagateKeyboardInput(true)`); for Escape it turns propagation off for that one press and closes | The usual way, `UISpecialFrames`, writes into Blizzard's table and taints. The client ignores `SetPropagateKeyboardInput` in combat and during AddOn restrictions, so Lightning Bug's window leaves Escape to the game then (ADR-0096) |
| `z-index` | **frame strata** (`SetFrameStrata`: `BACKGROUND` to `TOOLTIP`) and, within a stratum, the **frame level** (`SetFrameLevel`); regions inside a frame use **draw layers** and sublevels | Strata are coarse bands; a child frame sits above its parent by level. `SetToplevel` makes a click raise a window above others in its stratum |
| scroll container (`overflow: auto`) | a **`ScrollFrame`** with one **scroll child** (`SetScrollChild`) | The scroll child is a frame of its own whose height you set; `UpdateScrollChildRect` recomputes the range. There is no automatic content height |
| controlled input (React `value` plus `onChange`) | a widget **owns its value**: a player action changes it, then its script handler runs (`OnValueChanged`, `OnTextChanged`) | Not React-style controlled props: nothing re-renders from state. To refuse a change, set the old value back in the handler |
| SVG icon | **line regions** (`Frame:CreateLine`, `SetStartPoint`, `SetEndPoint`, `SetThickness`) drawn between two points, one per stroke | No texture file, so a new icon shows after `/reload` and costs nothing from the texture budget |
| web font, `@font-face` | a **font file an AddOn ships** (`.ttf` or `.otf` in its folder), registered by path with LibSharedMedia | Nothing is downloaded at run time: the game reads only files that were on disk when it started, so a new font needs a restart. An AddOn cannot list, pick or copy files, so a player's own font comes through an AddOn that registers it. Lustre ships 20 families (ADR-0135) |
| CSS animation, `@keyframes` | an **AnimationGroup** holding **Animation** objects (Alpha, Scale, Translation, Rotation, TextureCoordTranslation, FlipBook) | The engine plays them without Lua each frame, so they cost little. They cannot animate width, height or anchors, and an Alpha animation and a curve-set alpha must not share a region |
| `requestAnimationFrame` | the **`OnUpdate`** script handler, which runs Lua on every frame | We avoid it: one per widget costs frame time and cannot react to secret values anyway. Effects are AnimationGroups, anchors and the game's curves instead |

## Project

| Web / brief term | Proper term | Why it matters |
| --- | --- | --- |
| plugin | a **separate AddOn** with `## Dependencies: DaylightUI`, as Lustre and Guide Tandem are; a part of DaylightUI is a **module** | The game has no other plugin mechanism |
| hooks (for plugin authors) | **hook points**: the calls, callbacks and claims DaylightUI's plugin API offers | In WoW "hook" means `hooksecurefunc` / `HookScript` (post-hooking Blizzard code) |
| inject code | **register a callback at a hook point** | No AddOn can put code into another's scope |
| optional dependency | `## OptionalDeps:` (load order only) vs `## Dependencies:` (required) vs an **embedded library** (a LibStub copy) | Three different mechanisms |
| Divide and Conquer | **AddOn bisect** (as in `git bisect`); delta debugging for two-AddOn conflicts | Each step changes enabled AddOns and needs a UI reload |
| deploy | **release** (GitHub) and **publish** (CurseForge, Wago, WoWInterface) | There is no server; players' AddOn managers download zips |
| hooks (tooling) | say which: **Git hooks** (husky), **Claude Code hooks** (`.claude/settings.json`), or **WoW hooks** | Three unrelated systems share the word in this project |
| workflows | **GitHub Actions workflows** (CI) | Not Claude Code workflows |
| slash commands (agent) | **skills** (`.claude/skills/<name>/SKILL.md`) | Every user-invocable skill is also `/name` |
| slot | a **child container** of a frame | In WoW "slot" usually means an equipment, bag or action slot |
