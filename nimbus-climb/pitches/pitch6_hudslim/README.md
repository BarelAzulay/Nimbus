# pitch6_hudslim (branch hc-hudslim: pitch mock-ups only, not game code)

Owner's words 84: too many bars, too big, phone first, raid first. `DESIGN.md` is the design with the numbers.

- `now/`: today's screens, drawn from the real client code by `tools/render_gui.py` (640x360 and 844x390 here).
- `mock/`: option sketches = today's dump with parts moved and cut by `build_mock.py`, drawn by the same tool.
- `sheets/`: today beside the options, one picture per topic.
- `logs/cover_*.md`: every measured table (`measure_cover.py`).

The full set (all six sizes, the dumps, the run logs) is in the main checkout:
`.superpowers/held-calls/pitch6_hudslim/`. The scripts expect to sit there (they read `now/`, `now_extra/`).
The only change outside this folder: the lane name `hc-hudslim` in `tools/hc_run.py`.
