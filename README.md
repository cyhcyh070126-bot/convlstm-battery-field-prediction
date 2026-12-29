<a id="convlstm-prediction-of-battery-material-fields"></a>

<h1 align="center">ConvLSTM Modeling of Chemo-Mechanical Fields in Battery Materials</h1>

<div align="center">

[![Project Page](https://img.shields.io/badge/Project-Page-9cf.svg)](https://cyhcyh070126-bot.github.io/cv/#convlstm-battery)
[![Python 3.12](https://img.shields.io/badge/Python-3.12-3776AB.svg?logo=python&logoColor=white)](#quick-start)
[![PyTorch 2.10.0](https://img.shields.io/badge/PyTorch-2.10.0-EE4C2C.svg?logo=pytorch&logoColor=white)](#quick-start)
[![MATLAB Simulation](https://img.shields.io/badge/MATLAB-Simulation-E16737.svg)](#generate-new-matlabcomsol-cases)
[![COMSOL Multiphysics](https://img.shields.io/badge/COMSOL-Multiphysics-005F9E.svg)](docs/matlab-workflow.md)
[![Results: 5C Rollout](https://img.shields.io/badge/Results-5C_Rollout-2E8B57.svg)](#5c-prediction-results)

**Yanghao Chen · Tongji University**

[Question](#research-question) · [5C results](#5c-prediction-results) · [Workflows](#prediction-workflows) · [Model](#model-architecture) · [Simulation](#dataset-and-simulation-workflow) · [Run it](#quick-start) · [Guides](#documentation)

</div>

## Research question

**How accurately can we forecast lithium concentration and von Mises stress inside a polycrystalline battery particle from five frames of each field?**

As lithium leaves an NMC particle, crystal orientation affects both lithium transport and the deformation of each grain. Neighboring grains constrain one another, creating local stress concentrations. We use MATLAB and COMSOL to simulate this process and export 25 images per field at 100 s intervals.

We train two conditional ConvLSTMs, one per field. Each predicts the next RGB image from five consecutive images of its own field, a grain-orientation map $G$ and a C-rate map $R$.

```math
\begin{aligned}
\widehat C_{k+1} &= F_{\theta_c}(C_{k-4},\ldots,C_k,G,R),\\
\widehat S_{k+1} &= F_{\theta_s}(S_{k-4},\ldots,S_k,G,R).
\end{aligned}
```

Here $C_k$ and $S_k$ are images of lithium concentration and von Mises stress, respectively. We feed each prediction back into the five-frame window and compare successive predictions with COMSOL to measure how errors accumulate.

<a id="5-pretrained-weights-and-5c-prediction-results"></a>

## 5C prediction results

For the 5C **concentration** example, the model predicts the next 1,000 s in ten steps with a mean RGB SSIM of **0.9685**.

![5C concentration: simulation reference and autoregressive prediction](assets/results/5c/rollout.gif)

**Left** · COMSOL reference &ensp; **Right** · ConvLSTM prediction for [case 93203](docs/simulation-sample.md). The first window spans 0–400 s. Each prediction enters the next window.

| Prediction time | RGB MSE | RGB SSIM |
| :--- | ---: | ---: |
| 500 s | 0.00002890 | 0.999105 |
| 800 s | 0.00067054 | 0.986567 |
| 1,100 s | 0.00338283 | 0.956497 |
| 1,400 s | 0.00807636 | 0.925763 |
| **10-frame mean** | **0.00271848** | **0.968459** |

SSIM fell at every step. The scores measure normalized **RGB images**, including the background. The [pretrained model](checkpoints/mse-ssim-pretrained.pth) covers concentration only. Its [training split](docs/checkpoint-provenance.json) is unknown, so this example cannot establish accuracy on unseen particles.

[Run a CPU preview](#run-a-cpu-preview) · [Full evaluation](#reproduce-the-5c-evaluation) · [Per-frame CSV](assets/results/5c/metrics.csv) · [Settings](assets/results/5c/evaluation.json)

<details>
<summary><strong>Compare the reference, prediction and error at four times</strong></summary>

[![5C concentration prediction and absolute RGB error](assets/results/5c/comparison.png)](assets/results/5c/comparison.pdf)

[Open PDF](assets/results/5c/comparison.pdf) · Columns follow the times in the table. The bottom row averages the absolute error over the three color channels at each pixel.

```math
e_k(x,y)=\frac{1}{3}\sum_{c=1}^3
\left|\widehat I_k(x,y,c)-I_k(x,y,c)\right|.
```

The table reports mean squared error over the whole image. The map shows where the absolute differences occur.

</details>

## Prediction workflows

<a id="lithium-concentration"></a>
<a id="von-mises-stress"></a>

| Concentration field workflow | Stress field workflow |
| :---: | :---: |
| [![Five concentration frames with grain orientation and C-rate maps passing through the ConvLSTM network](assets/gifs/convlstm-concentration-workflow.avif)][concentration-player] | [![Stress prediction with scheduled sampling during training and a sliding window during autoregressive inference](assets/gifs/convlstm-stress-workflow.avif)][stress-player] |
| [Play][concentration-player] · [GIF · 1440 × 810 · 72 MB](https://cyhcyh070126-bot.github.io/images/research/convlstm_concentration_comsol_workflow.gif) | [Play][stress-player] · [GIF · 1440 × 810 · 92 MB](https://cyhcyh070126-bot.github.io/images/research/convlstm_stress_workflow_web.gif) |

Select either animation to pause or change speed. These examples illustrate the two workflows with 5C simulations. The [rollout above](#5c-prediction-results) uses the released checkpoint.

### Static conditioning and evolving fields

| Concentration evolution | Von Mises stress evolution |
| :---: | :---: |
| [![Simulated lithium concentration over time](assets/gifs/dataset-concentration.gif)][field-player] | [![Simulated von Mises stress over time](assets/gifs/dataset-stress.gif)][stress-field-player] |

[Concentration][field-player] and [stress][stress-field-player] use different color scales. See the [time-stamped 5C frames](docs/simulation-sample.md#3-field-sequences) for a synchronized comparison.

| Grain-orientation input | C-rate input: 5C |
| :---: | :---: |
| ![5C case grain orientation](assets/figures/orientation-input.png) | ![5C conditioning image](assets/figures/c-rate-5c.png) |
| Each polygon has a fixed orientation color. | The uniform 5C map has RGB values `(153, 0, 0)`. |

<details>
<summary><strong>Compare the same particle at 0, 1,000 and 2,400 seconds</strong></summary>

| Case 93203 | 0 s | 1,000 s | 2,400 s |
| :--- | :---: | :---: | :---: |
| Concentration | ![Concentration at 0 s](examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203/1_Concentration/concentration_t00000.png) | ![Concentration at 1000 s](examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203/1_Concentration/concentration_t01000.png) | ![Concentration at 2400 s](examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203/1_Concentration/concentration_t02400.png) |
| von Mises stress | ![von Mises stress at 0 s](examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203/2_Stress/stress_mises_t00000.png) | ![von Mises stress at 1000 s](examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203/2_Stress/stress_mises_t01000.png) | ![von Mises stress at 2400 s](examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203/2_Stress/stress_mises_t02400.png) |

These six [simulation frames](examples/data/) show how each field evolves. The two static maps supply six additional channels. The [bundled images](docs/data-format.md#image-representation) retain different outer margins for the orientation and field plots.

[Another orientation example](docs/simulation-sample.md#additional-orientation-map-example) · [Image inventory](docs/dataset-inventory.json)

</details>

<a id="2-model-and-convlstm-cell"></a>

## Model architecture

![ConvLSTM architecture illustration used on the research homepage](assets/figures/battery_convlstm_pipeline.png)

The [encoder](python/models/predictor.py) stacks a field image $I_k$, an orientation map $G$ and a rate map $R$ along the channel axis. The window advances by 100 s after each prediction.

```math
Z_k=[I_k,G,R],\qquad
\widehat I_{k+1}=F_\theta(Z_{k-4},\ldots,Z_k).
```

| Component | Implemented configuration |
| --- | --- |
| Input | `(batch, 5, 9, height, width)` |
| Conv3d | 9 → 32 channels, kernel `(3, 5, 5)`, padding `(1, 2, 2)` |
| ConvLSTM | Three layers, 32 hidden channels each, 5 × 5 recurrent kernels |
| Output projection | 1 × 1 Conv2d, 32 → 3 channels |
| Output activation | Sigmoid |
| Trainable parameters | 636,515 |

| Memory within a five-frame window | Feedback between windows |
| :---: | :---: |
| ![ConvLSTM cell structure used on the research homepage](assets/figures/battery_convlstm_cell_clean.png) | ![Scheduled sampling illustration used on the research homepage](assets/figures/battery_scheduled_sampling.png) |

### Gates, memory and RGB decoding

At time $t$, the [cell](python/models/convlstm.py) combines input features $X_t$ and hidden state $H_{t-1}$ in one convolution. Each of the four blocks contains 32 channels.

```math
(A_i,A_f,A_o,A_g)=\mathrm{Conv}_{5\times5}([X_t,H_{t-1}]).
```

The forget gate retains memory, the input gate writes new content and the output gate controls the hidden state. The symbol $\odot$ denotes elementwise multiplication.

```math
\begin{aligned}
C_t&=\mathrm{sigmoid}(A_f)\odot C_{t-1}
+\mathrm{sigmoid}(A_i)\odot\tanh(A_g),\\
H_t&=\mathrm{sigmoid}(A_o)\odot\tanh(C_t).
\end{aligned}
```

The decoder reads the fifth hidden state from the third layer. Each new window starts with zero recurrent states.

```math
\widehat I_{k+1}=\mathrm{sigmoid}\left(
\mathrm{Conv}_{1\times1}\left(H_5^{(3)}\right)\right).
```

<a id="3-training-strategy"></a>

## Training strategy

The first stage predicts one frame. The second trains on ten consecutive predictions. During fine-tuning, scheduled sampling gradually replaces reference images with model predictions.

| Setting | Initial training | Sequence fine-tuning |
| :--- | :---: | :---: |
| History → target frames | 5 → 1 | 5 → 10 |
| Training patch | 128 × 128 | 128 × 128 |
| Validation region | 128 × 128 patches | 512 × 512 images |
| Batch size | 64 | 16 |
| Epochs | 100 | 50 |
| Adam learning rate | `1e-3` | `1e-5` |

<a id="4-mse--ssim-objective"></a>

### MSE + SSIM objective

The [frame loss](python/train/losses.py) uses $P=3BHW$ normalized RGB values per batch and an SSIM data range of 1.

```math
\ell_k=\frac{1}{P}\sum_{p=1}^{P}
\left(\widehat I_{k,p}-I_{k,p}\right)^2
+0.05\left[1-\mathrm{SSIM}(\widehat I_k,I_k)\right].
```

The [training loop](python/train/engine.py) averages $K$ frame losses. At update $s$, the probability of feeding back a reference frame is $\epsilon_s$ during sequence training.

```math
\mathcal L=\frac{1}{K}\sum_{k=1}^{K}\ell_k,
\qquad \epsilon_s=\max(0,1-10^{-5}s).
```

<details>
<summary><strong>Scheduled sampling and a worked five-frame window</strong></summary>

The illustration shows the feedback decision. This image model feeds back either a reference RGB frame or its prediction. Gradients pass through predicted feedback. Validation always uses predictions.

| Window | Inputs | Next target |
| :--- | :--- | ---: |
| First | 0, 100, 200, 300, 400 s | 500 s |
| Second | 100, 200, 300, 400 s + 500 s feedback | 600 s |
| Tenth | 900, 1,000, 1,100, 1,200, 1,300 s feedback | 1,400 s |

<a id="from-simulated-cases-to-network-samples"></a>

| Training stage | History → target frames | Windows per 25-frame case | Training patches per case |
| :--- | :---: | ---: | ---: |
| Initial next-frame training | 5 → 1 | 20 | 320 |
| Sequence fine-tuning | 5 → 10 | 11 | 176 |

A 512 × 512 image gives sixteen 128 × 128 patches. The code [splits whole cases](python/train/engine.py) before forming [overlapping windows](docs/simulation-sample.md#4-from-one-case-to-training-examples). Both stages transform the field and static maps together and clip the gradient norm at 5.

These are the current training defaults. The released checkpoint stores weights only, so its epoch and fine-tuning history are unknown.

</details>

<a id="1-dataset-and-the-5c-example"></a>

## Dataset and simulation workflow

MATLAB packs seed particles into a disk and constructs their Voronoi cells. COMSOL solves for transport and stress in the resulting grains. The archive contains **261 cases**. The [two bundled cases](examples/data/) cover 1C and 5C.

| C-rate | 0.5C | 1C | 2C | 3C | 4C | 5C |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| Archived cases | 40 | 43 | 43 | 43 | 43 | 49 |

<a id="what-one-simulation-case-contains"></a>

<details>
<summary><strong>Case 93203 · 56 images, geometry and files</strong></summary>

The [5C sample](docs/simulation-sample.md) uses 60 seeds and a lognormal radius distribution. Each field has 25 frames at 100 s intervals.

| Image group | PNGs per case | Role |
| :--- | ---: | :--- |
| Concentration | 25 | Field sequence at 0, 100, …, 2400 s |
| Von Mises stress | 25 | Mechanical response at the same times |
| Grain orientation | 1 | Static microstructure input |
| C-rate | 1 | Static loading-condition input |
| Geometry construction | 4 | Radius distribution, initial/final packing, and Voronoi grains |
| **Total** | **56** | **52 learning images + 4 construction plots** |

The [52 learning images](examples/data/) are 512 × 512 RGB. The [four construction plots](assets/sample-5c/) are 2,027 × 1,221. New runs also save the geometry, metadata and solved model.

| Stage | Files and use |
| :--- | :--- |
| Geometry | `geometry_for_comsol.mat` supplies grain shapes and orientations to COMSOL. |
| Solve | The solved `.mph` model supplies both field histories. |
| Fields | `1_Concentration/` and `2_Stress/` hold separate time sequences. |
| Conditioning | `3_Voronoi_Geometry/05_*.png` and `C-rate/*.png` supply six static channels. |
| Simulation | `run_metadata.mat` records the seed, geometry, loading and packing diagnostics. |
| Training | `split.json` records case partitions. The checkpoint carries weights and the split into fine-tuning. |

</details>

### From particles to grains

| Sampled radii, case 93203 | Initial placement |
| :---: | :---: |
| [![Sampled radii against the lognormal density](assets/sample-5c/01_Radius_Distribution.png)](assets/sample-5c/01_Radius_Distribution.png) | [![Seed discs before relaxation in the circular packing region](assets/sample-5c/02_Initial_Placement.png)](assets/sample-5c/02_Initial_Placement.png) |

| Final particle packing, case 93203 | Voronoi grains colored by seed-particle radius |
| :---: | :---: |
| ![Final particle packing for the 5C example](assets/sample-5c/03_Final_Placement.png) | ![Voronoi microstructure colored by seed-particle radius for the 5C example](assets/sample-5c/04_Voronoi_Uncolored.png) |

The [packing algorithm](matlab/geometry/main_D21origin.m) relaxes overlapping particles. Their centers seed the [Voronoi cells](docs/simulation-sample.md#1-microstructure-construction). The lower-right panel encodes **seed radius** in µm. The [orientation input](#static-conditioning-and-evolving-fields) encodes the crystal angle.

### Lithium transport in each grain

The principal diffusivities differ by a factor of ten. The rotation $Q_g$ maps the material axes of grain $g$ into the image plane.

```math
\frac{\partial c}{\partial t}+\nabla\cdot\mathbf N=0,
\qquad
\mathbf N=-\mathbf D_g\nabla c,
\qquad
\mathbf D_g=Q_g
\begin{pmatrix}D_{11}&0\\0&D_{33}\end{pmatrix}
Q_g^{\mathsf T}.
```

#### Boundary flux at 5C

The [transport model](matlab/simulation/build_full_comsol_model.m) starts at uniform concentration. With outward normal $\mathbf n$, the [COMSOL inward flux](https://doc.comsol.com/6.3/doc/com.comsol.help.comsol/comsol_ref_chemicalspeciestransport.28.34.html) is `-J`, so lithium leaves the particle.

```math
c(\mathbf x,0)=0.9c_{\max},\qquad
-\mathbf n\cdot\mathbf N=-J,\qquad
J=\frac{V}{S}\frac{0.6c_{\max}C_{\mathrm{rate}}}{3600\mathop{}\mathrm{s}}.
```

The [loading rule](matlab/simulation/build_full_comsol_model.m#L73-L76) uses a sphere's volume-to-area ratio for the 2D section. For case 93203, $r_p=17.288$ µm and $C_{\mathrm{rate}}=5$.

```math
\frac{V}{S}=\frac{4\pi r_p^3/3}{4\pi r_p^2}=\frac{r_p}{3},
\qquad J\approx 2.404\times10^{-4}\mathop{}\mathrm{mol}\mathop{}\mathrm{m}^{-2}\mathop{}\mathrm{s}^{-1}.
```

For new high-rate runs, inspect the minimum concentration stored by the [simulation driver](matlab/simulation/run_single_simulation.m) before interpreting late frames.

### How concentration changes generate stress

As lithium leaves, a grain tends to contract along one axis and expand along the other. Adjacent grains share displacements at their boundaries. Their different preferred strains produce stress.

```math
\boldsymbol\varepsilon=\frac{\nabla\mathbf u+(\nabla\mathbf u)^{\mathsf T}}{2},
\qquad
\boldsymbol\sigma=\mathbb C_g:
\left(\boldsymbol\varepsilon-\boldsymbol\varepsilon_g^{\mathrm{sw}}\right).
```

#### Swelling and von Mises stress

For grain angle $\beta_g$, take $a=\cos\beta_g$ and $b=\sin\beta_g$. The [material model](matlab/simulation/build_full_comsol_model.m) uses the following in-plane coefficients.

```math
\boldsymbol\Omega_g=
\begin{pmatrix}
\Omega_{11}a^2+\Omega_{33}b^2 & (\Omega_{33}-\Omega_{11})ab\\
(\Omega_{33}-\Omega_{11})ab & \Omega_{11}b^2+\Omega_{33}a^2
\end{pmatrix},
\qquad
\boldsymbol\beta_{h,g}=\frac{\boldsymbol\Omega_g}{M_m}.
```

The [swelling coupling](https://doc.comsol.com/5.3a/doc/com.comsol.help.sme/StructuralMechanicsModuleUsersGuide.pdf#page=905) uses COMSOL's default strain-free reference $c_{\mathrm{ref}}$, specified separately from the initial concentration.

```math
\boldsymbol\varepsilon_g^{\mathrm{sw}}
=M_m\boldsymbol\beta_{h,g}(c-c_{\mathrm{ref}})
=\boldsymbol\Omega_g(c-c_{\mathrm{ref}}).
```

| Material input | Value |
| :--- | ---: |
| Concentration limit *c*<sub>max</sub> | 50,060 mol/m³ |
| Diffusivity *D*<sub>11</sub> | 7 × 10<sup>−15</sup> m²/s |
| Diffusivity *D*<sub>33</sub> | 7 × 10<sup>−16</sup> m²/s |
| Swelling *Ω*<sub>11</sub> | 7.3098 × 10<sup>−7</sup> m³/mol |
| Swelling *Ω*<sub>33</sub> | −1.1049 × 10<sup>−6</sup> m³/mol |
| Molar mass *M*<sub>m</sub> | 0.09728 kg/mol |
| Stiffness *C*<sub>11</sub>, *C*<sub>22</sub> | 259, 194 GPa |
| Coupling *C*<sub>12</sub> = *C*<sub>21</sub> | 75 GPa |
| Shear input `C44` | 76 GPa |
| Density *ρ* | 4.87 g/cm³ |

<a id="from-physical-fields-to-rgb-frames"></a>

The deviatoric stress $\mathbf s$ determines the von Mises stress. The [exporter](matlab/export/export_simulation_images.m) renders each field with its own color scale.

```math
\mathbf s=\boldsymbol\sigma-\frac{\mathrm{tr}(\boldsymbol\sigma)}{3}\mathbf I,
\qquad
\sigma_{\mathrm{vM}}=\sqrt{\frac32\mathbf s:\mathbf s}.
```

| [Target image](matlab/export/export_simulation_images.m) | Field | Scale maximum |
| :--- | :--- | ---: |
| Concentration | `c` | 45,000 mol/m³ |
| von Mises stress | `solid.mises` | 500 MPa |

<a id="6-run-the-example"></a>

## Quick start

Use **Python 3.12**. Both the sample data and the concentration weights are included. The preview runs on a CPU without MATLAB or COMSOL.

```bash
git clone https://github.com/cyhcyh070126-bot/convlstm-battery-field-prediction.git
cd convlstm-battery-field-prediction
python -m venv .venv
```

Activate the environment with `.\.venv\Scripts\Activate.ps1` in PowerShell or `source .venv/bin/activate` on Linux/macOS. On Windows, you can also replace `python` with `.\.venv\Scripts\python.exe`.

<details>
<summary><strong>Install PyTorch 2.10.0 and dependencies</strong></summary>

For Windows or Linux on CPU, run the following commands. For CUDA or macOS, use the [PyTorch selector](https://pytorch.org/get-started/locally/) for the first command.

```bash
python -m pip install torch==2.10.0 --index-url https://download.pytorch.org/whl/cpu
python -m pip install -r requirements.txt
python -m pip check
```

</details>

### Run a CPU preview

Predict three 64 × 64 concentration frames from the bundled 5C case.

```bash
python -m python.evaluation.predict --case-dir "examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203" --checkpoint checkpoints/mse-ssim-pretrained.pth --output-dir outputs/5c-preview --field concentration --image-size 64 --predict-length 3 --device cpu
```

Open `outputs/5c-preview/rollout.gif`. Each run requires a new or empty output directory.

<a id="reproduce-the-5c-evaluation"></a>

<details>
<summary><strong>Reproduce the 512 × 512 evaluation · ten predictions</strong></summary>

```bash
python -m python.evaluation.predict --case-dir "examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203" --checkpoint checkpoints/mse-ssim-pretrained.pth --output-dir outputs/5c-prediction --field concentration --predict-length 10
```

The evaluator selects CUDA when available and CPU otherwise. It writes individual predictions, a PNG and PDF comparison, a GIF, `metrics.csv` and `evaluation.json`. The [full-resolution results](#5c-prediction-results) were computed on a GPU. See [setup and troubleshooting](docs/getting-started.md).

</details>

<details>
<summary><strong>Python example · read the first and last scores</strong></summary>

After either run, point `path` at the corresponding CSV file.

```python
import csv
from pathlib import Path

path = Path("outputs/5c-preview/metrics.csv")
with path.open(newline="") as f:
    rows = list(csv.DictReader(f))
for row in (rows[0], rows[-1]):
    print(row["prediction_step"], row["mse_rgb"], row["ssim_rgb"])
```

The preview uses a smaller grid and a shorter horizon. Only the full evaluation uses the settings in the results table.

</details>

<a id="7-train-or-generate-new-data"></a>

<a id="train-and-generate-data"></a>

## Train on the dataset

<a id="check-the-training-pipeline"></a>

<details>
<summary><strong>Check one training and validation batch on CPU</strong></summary>

```bash
python -m python.train.single_frame --data-dir examples/data --output-dir outputs/smoke --field concentration --epochs 1 --batch-size 1 --val-batch-size 1 --image-size 32 --patch-size 32 --max-batches 1 --device cpu
```

This writes `best_model.pt`, `config.json`, `split.json` and `history.csv`. The [two-stage walkthrough](docs/getting-started.md#check-both-training-stages) also reloads the checkpoint.

</details>

<a id="train-on-a-case-collection"></a>

<details>
<summary><strong>Train a concentration or stress model on a case collection</strong></summary>

Follow the [data layout](docs/data-format.md) and run both stages in order.

```bash
python -m python.train.single_frame --data-dir data/export_images --output-dir outputs/concentration-initial --field concentration
python -m python.train.sequence --data-dir data/export_images --checkpoint outputs/concentration-initial/best_model.pt --output-dir outputs/concentration-sequence --field concentration
```

For stress, replace `--field concentration` with `--field stress` in both commands and use matching, separate checkpoint and output paths. Fine-tuning inherits the case split and starts a fresh optimizer and sampling schedule.

For limited memory, start with `--batch-size 1 --val-batch-size 1 --num-workers 0`.

</details>

### Generate new MATLAB–COMSOL cases

With an active [LiveLink for MATLAB session](docs/matlab-workflow.md), run a 5C case with seed 42.

```matlab
addpath('matlab');
run_dir = run_workflow(fullfile(pwd, 'outputs', 'matlab'), '', 5, 42);
```

<a id="choose-particle-count-and-radius-distribution"></a>

<details>
<summary><strong>MATLAB example · change to 80 seeds with lognormal radii</strong></summary>

| Input | Default | Case 93203 |
| :--- | ---: | ---: |
| Seeds `N` | 60 | 60 |
| Distribution `command` | 3 (Normal) | 2 (Lognormal) |
| Mean `mu` (µm) | 2.00 | 2.00 |
| SD `sigma` (µm) | 0.35 | 0.10 |

Choose an integer `N` ≥ 3 and positive `mu` and `sigma`. Use `command = 1` for Weibull radii.

```matlab
addpath('matlab');
geometry_options = struct();
geometry_options.N = 80;        % Change to 40, 60, 80, ...
geometry_options.command = 2;   % 1: Weibull; 2: Lognormal; 3: Normal
geometry_options.mu = 2.00;     % Radius mean parameter, micrometres
geometry_options.sigma = 0.15;  % Radius standard deviation, micrometres

c_rate = 5;                     % Loading condition: 5C
random_seed = 42;               % Use [] for randomly seeded geometry
run_dir = run_workflow(fullfile(pwd, 'outputs', 'matlab'), ...
    '', c_rate, random_seed, geometry_options);
```

The lognormal branch converts the radius moments into log-space parameters. The Weibull branch fits shape and scale. The [geometry routine](matlab/geometry/main_D21origin.m) computes the initial radius from the seed radii and packing fraction, then expands it as needed.

This creates a new realization. The seed for case 93203 is unavailable. See [original settings](docs/matlab-workflow.md#original-settings).

</details>

## Documentation

| Guide | What it covers |
| :--- | :--- |
| [Getting started](docs/getting-started.md) | Installation, expected outputs, and troubleshooting |
| [A complete simulation sample](docs/simulation-sample.md) | Microstructure, field images, conditioning maps, and training windows |
| [MATLAB workflow](docs/matlab-workflow.md) | Geometry generation, COMSOL setup, and image export |
| [Data format](docs/data-format.md) | Folder layout and image conventions |
| [Reproducibility](docs/reproducibility.md) | Verified environments, execution records, and checks |
| [Source audit](docs/source-audit.md) | Source versions and checksums |
| [Research homepage](https://cyhcyh070126-bot.github.io/) | Project context and related work |

<a id="repository-layout-and-checks"></a>

<details>
<summary><strong>Repository layout and tests</strong></summary>

```text
matlab/        Geometry, COMSOL model construction, and image export
python/        Models, image loading, training, and evaluation
source_archive/ Exact original source snapshots, for provenance
research_scripts/ Reviewed original versions, with explicit patch records
checkpoints/   Included MSE + SSIM pretrained weights
examples/      Two complete sample cases and source hashes
assets/        Workflow animations, architecture diagrams, 5C inputs, and prediction results
docs/          Data format, simulation setup, source provenance, and reproducibility
tests/         Functional model/data/checkpoint checks
```

```bash
python -m unittest discover -s tests -v
```

[Execution records](docs/reproducibility.md) · [Troubleshooting](docs/getting-started.md#troubleshooting)

</details>

<a id="references-and-attribution"></a>

[ConvLSTM implementation](https://github.com/ndrplz/ConvLSTM_pytorch) · [MIT notice](third_party/ConvLSTM_pytorch-LICENSE) · [SSIM implementation](https://github.com/VainF/pytorch-msssim) · [Third-party notices](THIRD_PARTY_NOTICES.md)

[concentration-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fconvlstm_concentration_comsol_workflow.gif&from=cv
[stress-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fconvlstm_stress_workflow_web.gif&from=cv
[field-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fbattery_concentration.gif&from=cv
[stress-field-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fbattery_von_mises.gif&from=cv
