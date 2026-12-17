#!/bin/bash
# Ground Zero: install Microsoft TRELLIS (MIT licence) on a RunPod pod and start its web app on port 7860.
# Untested from Claude's side. TRELLIS has more fiddly parts than Hunyuan3D; try Hunyuan first.
set -e
cd /workspace
[ -d TRELLIS ] || git clone --recurse-submodules https://github.com/microsoft/TRELLIS.git
cd TRELLIS
. ./setup.sh --basic --xformers --flash-attn --diffoctreerast --spconv --mipgaussian --kaolin --nvdiffrast
GRADIO_SERVER_NAME=0.0.0.0 GRADIO_SERVER_PORT=7860 python app.py
