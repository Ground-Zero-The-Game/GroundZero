# Brain foundation: the survival needs (Justin, Dec 18)

Kept simple on purpose. We update this list as we go.

| Need | How it works now (`brain/`) |
|---|---|
| **Thirst** | Rises over time. Drink from a bottle or a well. 0 = fine, 1 = dying. No water quality yet. |
| **Food** | Rises over time. Eat apples or rations. No nutrition, vitamins or calories. |
| **Temperature** | One body value: 0 freezing, 0.5 comfy, 1 overheating. Set by weather and day/night, clothing layers, rain wetness, fire and shelter. Cold: put on a jacket or coat, light a fire (needs wood), walk to a lit fire, go indoors. Hot: take layers off, go to shade or indoors. |
| **Sleep** | Rises over time. Rest at a bed. |
| **Health** | Falls from fighting, starving, thirst, freezing or overheating; regrows slowly when fed and comfy. Bandages heal. |

Later (not built): heater (power or fuel), wet clothes drying faster by a fire, sickness, air/smoke, more clothing slots, water quality, nutrition (deliberately not now).
Everything is numbers in `brain/data.js`; run `node brain/lab.js --seeds 1..6 --days 3` to see deaths by cause.
