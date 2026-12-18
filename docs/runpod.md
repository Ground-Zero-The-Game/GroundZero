# Making models with a rented graphics card (RunPod)

Goal of the first test: 10 models for about $5–10, to judge quality before committing. Models made this way are ours (we use our own reference images, never another studio's art).

## Step 0: try it free first (no account, 5 minutes)

Both tools have free web demos (they queue and limit you per day, but cost nothing):
- Hunyuan3D-2: https://huggingface.co/spaces/tencent/Hunyuan3D-2
- TRELLIS: https://huggingface.co/spaces/JeffreyXiang/TRELLIS

Upload one clear picture of one object on a plain background (a pickup truck, a backpack, a barricade), generate, download the `.glb`, and send it to Claude. If the result is decent, RunPod is the same thing without the queue.

## Step 1: account and money

1. Sign up at https://www.runpod.io and add **$10** of credit (Billing). Don't turn on auto-reload.

## Step 2: start a pod

1. **Pods → Deploy**. Pick **Community Cloud**, GPU **RTX 4090** (24 GB). An RTX 3090 or A5000 also works and is cheaper.
2. Template: **RunPod PyTorch** (the newest 2.x).
3. **Edit template**: Container disk **60 GB**; **Expose HTTP ports: `7860,8888`**.
4. Deploy. Wait until it's running.

## Step 3: install and run

1. **Connect → Jupyter Lab (port 8888) → Terminal.**
2. The repo is private, so copy the script by hand: open `tools/gen3d/setup_hunyuan.sh` on GitHub and copy all of it. In the terminal type `nano setup.sh`, paste, press Ctrl+O, Enter, Ctrl+X. Then run:
   ```
   bash setup.sh
   ```
3. The first run installs and downloads the models (15–30 minutes). When it says it's running on port 7860, go back to RunPod: **Connect → HTTP Service [Port 7860]**. That's the app.

## Step 4: make models

- Upload a reference image, generate, download the `.glb`. About 1–2 minutes per model.
- Put them in a folder and send them to Claude (or upload to the repo under `assets/gen/raw/`). Claude's cleanup step makes them match the game: fewer triangles, flat shading, our palette, real scale.

## Step 5: STOP paying

- When you're done, **Stop** the pod, then **Terminate** it. A stopped pod still charges a little for its disk; terminated costs nothing.
- Next time, repeat from Step 2 (the setup runs again; about 15–30 minutes).

## First 10 models to test

Pickup "technical" with a mounted gun, military Humvee, sandbag wall, concrete road barrier, wooden barricade, plate-carrier vest, tactical backpack, hunting rifle, police car (wrecked), radio.

Make the reference images ourselves (Figma AI, or any image tool) in one fixed style: low-poly, flat-shaded, muted colours, plain grey background, three-quarter view. Same wording every time, so everything matches.
