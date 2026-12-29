# pitch7_arc (branch hc-hudarc: pitch mock-ups only, not game code, never merge)

Owner's words 88: small round attack buttons in a curve, even smaller than in his photo, and a clear screen.
`DESIGN.md` is the design; section 8 has the measured numbers of the pictures.

- `built/`: the side by side sheets the owner sees (JPG copies). `cards.json`: the page's data.
- The full set (single pictures, dumps, backdrops, run logs) is in the main checkout: `.superpowers/held-calls/pitch7_arc/`.
  The scripts expect to sit there, beside `pitch6_hudslim/` and `evidence/`.
- The switch: `src/client/Controllers/HudArcMock.lua` (`workspace.HudArc`; without the attribute it does nothing).
  Also changed for the pictures: `HudSlimMock.lua`, `Main.client.lua`, `tools/dump_gui.lua`, `tools/render_gui.py`.
