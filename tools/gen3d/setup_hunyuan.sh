#!/bin/bash
# Ground Zero: install Tencent Hunyuan3D-2 on a RunPod pod and start its web app on port 7860.
# Untested from Claude's side (no GPU here). If a step fails, send Claude a screenshot of the last lines.
set -e
cd /workspace
[ -d Hunyuan3D-2 ] || git clone https://github.com/Tencent/Hunyuan3D-2.git
cd Hunyuan3D-2
pip install -r requirements.txt
pip install -e .
# Texture painting needs two small compiled parts:
(cd hy3dgen/texgen/custom_rasterizer && pip install --no-build-isolation .)
(cd hy3dgen/texgen/differentiable_renderer && pip install --no-build-isolation .)
# Models download on first run (about 10-20 GB). Then the app opens on port 7860.
python gradio_app.py --host 0.0.0.0 --port 7860
