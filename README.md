# ConvLSTM Prediction of Battery Material Fields

[![Project Page](https://img.shields.io/badge/Project-Page-9cf.svg)](https://cyhcyh070126-bot.github.io/cv/#convlstm-battery)
[![Python 3.12](https://img.shields.io/badge/Python-3.12-3776AB.svg?logo=python&logoColor=white)](#quick-start)
[![PyTorch 2.10.0](https://img.shields.io/badge/PyTorch-2.10.0-EE4C2C.svg?logo=pytorch&logoColor=white)](#quick-start)
[![MATLAB Simulation](https://img.shields.io/badge/MATLAB-Simulation-E16737.svg)](#generate-new-matlabcomsol-cases)
[![COMSOL Multiphysics](https://img.shields.io/badge/COMSOL-Multiphysics-005F9E.svg)](docs/matlab-workflow.md)
[![Results: 5C Rollout](https://img.shields.io/badge/Results-5C_Rollout-2E8B57.svg)](#5c-prediction-results)

**Yanghao Chen · Tongji University**

**Given five snapshots of a polycrystalline battery particle, what will its
internal fields look like 100 seconds later?** We use MATLAB and COMSOL
Multiphysics to simulate the particle, then train separate conditional ConvLSTM
models in PyTorch to predict lithium concentration and von Mises stress.
Each model combines its own field history with grain orientation and C-rate.

In the [5C concentration example](#5c-prediction-results), the model starts
with five frames from **0–400 s** and predicts **500–1400 s** one frame at a
time. Mean RGB SSIM across the ten predictions is **0.9685** for this case.
The [frame-by-frame results](assets/results/5c/metrics.csv) show how accuracy
changes as predictions replace simulation inputs.

[Workflows](#prediction-workflows) · [Sample](#what-one-simulation-case-contains) · [Dataset generation](#dataset-and-simulation-workflow) · [Governing equations](#lithium-transport-in-each-grain) · [Model](#model-architecture) · [Training](#training-strategy) · [5C results](#5c-prediction-results) · [Run the workflow](#quick-start) · [Documentation](#documentation) · [Research homepage](https://cyhcyh070126-bot.github.io/)

The release includes two simulation cases and a pretrained concentration model.
You can [run a CPU preview](#run-a-cpu-preview) with the included data and
weights. Generating new cases requires COMSOL Multiphysics with LiveLink for MATLAB.

## Prediction workflows

Select either animation to pause, change speed, or drag the timeline.
Both use 5C COMSOL snapshots to illustrate the prediction loop. For actual
outputs from the released checkpoint, see the [5C concentration rollout](#5c-prediction-results).

### Lithium concentration

Each time step combines three RGB images into **nine input channels**.
The concentration field evolves while the grain orientation and C-rate maps
stay fixed. Follow the five-frame window through the 3D convolution and
three ConvLSTM layers to the next concentration image.

[![Five concentration frames with grain orientation and C-rate maps passing through the ConvLSTM network](assets/gifs/convlstm-concentration-workflow.avif)][concentration-player]

[Interactive player][concentration-player] · [Original GIF · 1440 × 810 · 72 MB](https://cyhcyh070126-bot.github.io/images/research/convlstm_concentration_comsol_workflow.gif)

### von Mises stress

The stress model takes five stress images with the same two conditioning
maps. During training, scheduled sampling selects either a reference frame or
a prediction for the next window. During inference, each prediction replaces
the oldest frame. The release includes [stress training code](#train-on-the-dataset)
and example images. Pretrained weights are available for concentration only.

[![Stress prediction with scheduled sampling during training and a sliding window during autoregressive inference](assets/gifs/convlstm-stress-workflow.avif)][stress-player]

[Interactive player][stress-player] · [Original GIF · 1440 × 810 · 92 MB](https://cyhcyh070126-bot.github.io/images/research/convlstm_stress_workflow_web.gif)

[concentration-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fconvlstm_concentration_comsol_workflow.gif&from=cv
[stress-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fconvlstm_stress_workflow_web.gif&from=cv

## What one simulation case contains

The example is **5C, case 93203**:
`N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203`.
It was generated from 60 initial packing particles and contains 512 × 512 RGB
field exports at 100-second intervals from 0 to 2400 seconds. See the [dataset inventory](docs/dataset-inventory.json)
and [image-format documentation](docs/data-format.md).

A case comprises one microstructure, its loading condition, and the resulting
field histories. The default export produces the following images:

| Image group | PNGs per case | Role |
| :--- | ---: | :--- |
| Concentration | 25 | Field sequence at 0, 100, …, 2400 s |
| Von Mises stress | 25 | Mechanical response at the same times |
| Grain orientation | 1 | Static microstructure input |
| C-rate | 1 | Static loading-condition input |
| Geometry construction | 4 | Radius distribution, initial/final packing, and Voronoi grains |
| **Total** | **56** | **52 learning images + 4 construction plots** |

The learning images are organized in `1_Concentration/`, `2_Stress/`,
`3_Voronoi_Geometry/05_*.png`, and `C-rate/5C.png` for this case.

The 52 learning images are 512 × 512 RGB. The four original construction plots
retain their 2027 × 1221 resolution. For case 93203, all 56 images are available:
the learning images are in [`examples/data/`](examples/data/), and the construction
plots are in [`assets/sample-5c/`](assets/sample-5c/).
New MATLAB–COMSOL runs also save geometry and run metadata (`.mat`) together
with the solved COMSOL model (`.mph`). The
[illustrated sample guide](docs/simulation-sample.md) explains each file and how
one case becomes many training windows.

### Static conditioning and evolving fields

| Grain-orientation input | C-rate input: 5C |
| :---: | :---: |
| ![5C case grain orientation](assets/figures/orientation-input.png) | ![5C conditioning image](assets/figures/c-rate-5c.png) |
| Each polygon is one grain, colored by its folded crystal orientation. This is the structural input for case 93203. | The uniform dark-red image encodes 5C as RGB `(153, 0, 0)`. It is a loading-condition input, not a concentration or stress field. |

The two static maps supply six conditioning channels at every time step.

The [conditioning guide](docs/simulation-sample.md#additional-orientation-map-example)
also includes the additional grain-orientation image shown on the research homepage.

| Concentration evolution | Von Mises stress evolution |
| :---: | :---: |
| [![Simulated lithium concentration over time](assets/gifs/dataset-concentration.gif)][field-player] | [![Simulated von Mises stress over time](assets/gifs/dataset-stress.gif)][stress-field-player] |
| Simulation-reference concentration images evolving over physical time. The colors represent the exported concentration field. | Simulation-reference von Mises stress images evolving over physical time. Stress uses a different color encoding from concentration. |

[field-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fbattery_concentration.gif&from=cv
[stress-field-player]: https://cyhcyh070126-bot.github.io/research-viewer/?project=convlstm-battery&file=%2Fimages%2Fresearch%2Fbattery_von_mises.gif&from=cv

Open [concentration][field-player] or [stress][stress-field-player] to
scrub through the simulation. The source GIFs omit case IDs and
physical-time labels. For case 93203, compare the [time-stamped simulation
frames](docs/simulation-sample.md#3-field-sequences) with the
[concentration predictions](#5c-prediction-results).

<a id="1-dataset-and-the-5c-example"></a>

## Dataset and simulation workflow

MATLAB and COMSOL generate each case together through LiveLink for MATLAB:

1. **Construct the microstructure.** MATLAB samples particle radii, relaxes the
   particle positions, constructs Voronoi grains, and assigns crystal orientations.
2. **Solve the physical fields.** MATLAB creates and configures the COMSOL model;
   COMSOL solves anisotropic transport and solid mechanics with concentration-driven swelling.
3. **Export the learning data.** MATLAB controls the time-dependent solve and
   image export, pairing concentration and von Mises stress sequences with static
   orientation and C-rate maps. Python then forms prediction windows from these images.

The local simulation archive contains **261 complete cases** across six C-rates.
The public repository includes two of these cases, with both field sequences
and their conditioning maps. The full archive is not bundled. Its case counts are:

| C-rate | 0.5C | 1C | 2C | 3C | 4C | 5C |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| Archived cases | 40 | 43 | 43 | 43 | 43 | 49 |

### From particles to grains

The 5C example starts with 60 seed particles. MATLAB samples their radii
and places the discs in a circle. After relaxation, the particle centers
define the Voronoi cells used to build the two-dimensional geometry.

| Sampled radii, case 93203 | Initial placement |
| :---: | :---: |
| [![Sampled radii against the lognormal density](assets/sample-5c/01_Radius_Distribution.png)](assets/sample-5c/01_Radius_Distribution.png) | [![Seed discs before relaxation in the circular packing region](assets/sample-5c/02_Initial_Placement.png)](assets/sample-5c/02_Initial_Placement.png) |

| Final particle packing, case 93203 | Voronoi grains colored by seed-particle radius |
| :---: | :---: |
| ![Final particle packing for the 5C example](assets/sample-5c/03_Final_Placement.png) | ![Voronoi microstructure colored by seed-particle radius for the 5C example](assets/sample-5c/04_Voronoi_Uncolored.png) |
| Relaxed seed-particle discs inside the circular packing boundary. Disc colors distinguish particles; they do not encode crystal orientation. | Voronoi grain outlines colored by their generating particle's radius. The colorbar spans 1.2–2.6 µm; this is a radius map, not the orientation input above. |

The [construction gallery](docs/simulation-sample.md#1-microstructure-construction)
follows this case through image export. Each grain also receives an orientation
angle. Two adjacent grains can therefore transport lithium at different rates
along the same direction in the image.

### Lithium transport in each grain

The [COMSOL model](matlab/simulation/build_full_comsol_model.m#L150-L169)
assigns each grain $g$ its own material axes. Let $Q_g$ map these axes to the
image plane. The lithium concentration $c$ and molar flux $\mathbf N$ satisfy

```math
\frac{\partial c}{\partial t}+\nabla\cdot\mathbf N=0,
\qquad
\mathbf N=-\mathbf D_g\nabla c,
\qquad
\mathbf D_g=Q_g
\begin{pmatrix}D_{11}&0\\0&D_{33}\end{pmatrix}
Q_g^{\mathsf T}.
```

The diffusivity along the first material axis is ten times that along the
second. Initially the particle has a uniform concentration. On the flux
boundary, $\mathbf n$ points out of the particle. COMSOL uses an
[inward flux](https://doc.comsol.com/6.3/doc/com.comsol.help.comsol/comsol_ref_chemicalspeciestransport.28.34.html),
so the [entry `J0 = -J`](matlab/simulation/build_full_comsol_model.m#L221-L225)
prescribes lithium leaving the particle.

```math
c(\mathbf x,0)=0.9c_{\max},\qquad
-\mathbf n\cdot\mathbf N=-J,\qquad
J=\frac{V}{S}\frac{0.6c_{\max}C_{\mathrm{rate}}}{3600\mathop{}\mathrm{s}}.
```

**The 5C case.** The [loading rule](matlab/simulation/build_full_comsol_model.m#L73-L76)
uses a sphere's volume-to-area ratio even though the simulated section is 2D.
With the rounded radius $r_p=17.288$ µm from case 93203 and $C_{\mathrm{rate}}=5$,

```math
\frac{V}{S}=\frac{4\pi r_p^3/3}{4\pi r_p^2}=\frac{r_p}{3},
\qquad J\approx 2.404\times10^{-4}\mathop{}\mathrm{mol}\mathop{}\mathrm{m}^{-2}\mathop{}\mathrm{s}^{-1}.
```

### How concentration changes generate stress

The two material directions have swelling coefficients of opposite sign.
As lithium leaves, a grain tends to contract along one axis and expand along
the other. Neighboring grains share displacements along their common edges,
so their different preferred strains generate stress.

The [swelling calculation](matlab/simulation/build_full_comsol_model.m#L192-L209)
uses $a=\cos\beta_g$ and $b=\sin\beta_g$ for grain angle $\beta_g$.
The in-plane entries passed to the coupling are

```math
\boldsymbol\Omega_g=
\begin{pmatrix}
\Omega_{11}a^2+\Omega_{33}b^2 & (\Omega_{33}-\Omega_{11})ab\\
(\Omega_{33}-\Omega_{11})ab & \Omega_{11}b^2+\Omega_{33}a^2
\end{pmatrix},
\qquad
\boldsymbol\beta_{h,g}=\frac{\boldsymbol\Omega_g}{M_m}.
```

COMSOL's [swelling coupling](https://doc.comsol.com/5.3a/doc/com.comsol.help.sme/StructuralMechanicsModuleUsersGuide.pdf#page=905)
converts concentration into a strain. The strain-free reference $c_{\mathrm{ref}}$
is a separate model setting. The script specifies the initial concentration
and leaves that reference at the COMSOL default.

```math
\boldsymbol\varepsilon_g^{\mathrm{sw}}
=M_m\boldsymbol\beta_{h,g}(c-c_{\mathrm{ref}})
=\boldsymbol\Omega_g(c-c_{\mathrm{ref}}).
```

For displacement $\mathbf u$, the [anisotropic elastic law](matlab/simulation/build_full_comsol_model.m#L172-L190)
acts on the strain remaining after swelling. The model uses rigid motion
suppression to remove free translation and rotation.

```math
\boldsymbol\varepsilon=\frac{\nabla\mathbf u+(\nabla\mathbf u)^{\mathsf T}}{2},
\qquad
\boldsymbol\sigma=\mathbb C_g:
\left(\boldsymbol\varepsilon-\boldsymbol\varepsilon_g^{\mathrm{sw}}\right).
```

| Quantity | Model value | Role |
| :--- | :--- | :--- |
| $c_{\max}$ | 50,060 mol/m³ | Sets the initial concentration and applied flux |
| $D_{11},D_{33}$ | $7\times10^{-15}$, $7\times10^{-16}$ m²/s | Principal diffusivities |
| $\Omega_{11},\Omega_{33}$ | $7.3098\times10^{-7}$, $-1.1049\times10^{-6}$ m³/mol | Directional swelling per concentration change |
| $M_m$ | 0.09728 kg/mol | Converts the swelling input to the mass convention |
| $C_{11},C_{22},C_{12}=C_{21},C_{44}$ | 259, 194, 75, 76 GPa | Nonzero entries of the supplied `DVo` array |
| $\rho$ | 4.87 g/cm³ | Material density |

### From physical fields to RGB frames

The [time-dependent study](matlab/simulation/run_single_simulation.m#L37-L45)
sets the rate for each case and requests 25 output times from 0 to 2,400 s
at 100 s intervals. The stress image shows the von Mises equivalent stress,
computed from the deviatoric part $\mathbf s$ of the stress tensor.

```math
\mathbf s=\boldsymbol\sigma-\frac{\operatorname{tr}(\boldsymbol\sigma)}{3}\mathbf I,
\qquad
\sigma_{\mathrm{vM}}=\sqrt{\frac32\mathbf s:\mathbf s}.
```

| [Exported field](matlab/export/export_simulation_images.m#L143-L167) | COMSOL expression | Upper color limit | Prediction target |
| :--- | :--- | ---: | :--- |
| Lithium concentration | `c` | 45,000 mol/m³ | Next concentration image |
| von Mises stress | `solid.mises` | 500 MPa | Next equivalent stress image |

Each network sees the rendered colors of one field. This distinction matters
when reading the [5C results](#5c-prediction-results). A pixel error measures
a difference in RGB values and has no units of concentration or stress.

### Generate new MATLAB–COMSOL cases

Use a MATLAB session connected to COMSOL LiveLink:

```matlab
addpath('matlab');
run_dir = run_workflow(fullfile(pwd, 'outputs', 'matlab'), '', 5, 42);
```

The final arguments select 5C and random seed 42. The [MATLAB guide](docs/matlab-workflow.md)
details dependencies and outputs. MATLAB is not needed to use the bundled images.

### Choose particle count and radius distribution

Set the geometry options before calling `run_workflow`; these select the
existing branches in [`main_D21origin.m`](matlab/geometry/main_D21origin.m).

| Parameter | What to change | Saved-source default | Worked 5C case 93203 |
| :--- | :--- | :--- | :--- |
| `N` | Number of initial packing particles / Voronoi seeds; an integer ≥ 3 | `60` | `60` |
| `command` | Radius distribution: `1` = Weibull, `2` = Lognormal, `3` = Normal | `3` (Normal) | `2` (Lognormal) |
| `mu` | Radius mean parameter in µm; positive | `2` | `2` |
| `sigma` | Radius standard-deviation parameter in µm; positive | `0.35` | `0.10` |

For example, generate a new **80-particle Lognormal** case:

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

For Lognormal radii, `mu` and `sigma` are the radius-space mean and standard
deviation, converted internally to log-space parameters. For Weibull radii,
the code fits shape and scale from these two moments. All three distributions
use the original binning and sample-count adjustment, so the finite sample's
statistics need not equal the prescribed moments exactly.

`N` counts the initial seeds, so the final number of polygons after boundary
clipping can differ. The initial `R0` is calculated from the sampled radii and
the original packing fraction, and the packing loop can expand it to reduce
overlap; it is not an independent `geometry_options` field. Change
`c_rate` for another loading condition and `random_seed` for another random
realization. These settings generate a new case; they do not recreate archived
case 93203, whose original seed is not supplied.

Omitted geometry fields retain their saved-source defaults. The
[MATLAB guide](docs/matlab-workflow.md#original-settings) describes the full
setup and output files.

### From simulated cases to network samples

Training examples are overlapping history/target windows within each case.
Each history frame is paired with the same spatially aligned orientation and
C-rate maps.

| Training stage | History → target frames | Windows per 25-frame case | Training patches per case |
| :--- | :---: | ---: | ---: |
| Initial next-frame training | 5 → 1 | 20 | 320 |
| Sequence fine-tuning | 5 → 10 | 11 | 176 |

A 512 × 512 image supplies sixteen non-overlapping 128 × 128 patches.
Sequence validation uses the 11 full-image windows. See
[window construction](docs/simulation-sample.md#4-from-one-case-to-training-examples)
for the tensor shapes.

Case splitting occurs before temporal windows are formed. Checkpoints saved by
the training commands retain their case split, and fine-tuning inherits it
across the two stages. This keeps overlapping windows from the same simulation
out of different training and validation partitions.

Files passed between stages:

| File or folder | Produced by | Used next for |
| :--- | :--- | :--- |
| `geometry_for_comsol.mat` | Particle packing and Voronoi construction | COMSOL geometry and crystal-orientation assignment |
| Solved `.mph` model | Coupled transient COMSOL solve | Concentration and stress image export |
| `1_Concentration/`, `2_Stress/` | Time-aligned field export | Separate concentration or stress prediction windows |
| `3_Voronoi_Geometry/05_*.png`, `C-rate/*.png` | Static conditioning export | Six conditioning channels alongside each RGB field frame |
| `run_metadata.mat` | MATLAB workflow | Geometry options, seed, loading and packing diagnostics |
| `split.json`, saved checkpoint | Python training | Case partitions, model weights and subsequent fine-tuning/evaluation |

<a id="2-model-and-convlstm-cell"></a>

## Model architecture

![ConvLSTM architecture illustration used on the research homepage](assets/figures/battery_convlstm_pipeline.png)

The schematic shows field and conditioning inputs, recurrent processing, and
RGB decoding.

Each training example takes a **five-frame history**, with nine channels per frame:
three field channels, three grain-orientation channels, and three C-rate
channels. Pixel values are normalized to `[0, 1]`.

For example, the first concentration window uses **0, 100, 200, 300, and 400 s**.
The initial training stage targets **500 s**; sequence fine-tuning targets
**500–1400 s**. The two static maps accompany every history frame, and the
target contains only the three RGB channels of the selected field.

| Component | Implemented configuration |
| --- | --- |
| Input | `(batch, 5, 9, height, width)` |
| Conv3d | 9 → 32 channels; kernel `(3, 5, 5)`; padding `(1, 2, 2)` |
| ConvLSTM | Three layers; 32 hidden channels each; 5 × 5 recurrent kernels |
| Output projection | 1 × 1 Conv2d, 32 → 3 channels |
| Output activation | Sigmoid |
| Trainable parameters | 636,515 |

Conv3d extracts local temporal and spatial features before recurrent processing.
The hidden state at the final input time is decoded into the next RGB field. During a rollout,
that prediction is appended to the five-frame window with the same static
conditioning maps. Each model call initializes its recurrent states as in the
selected source implementation.

![ConvLSTM cell structure used on the research homepage](assets/figures/battery_convlstm_cell_clean.png)

Within each ConvLSTM cell, convolutional gates update the hidden state $H_t$
and cell state $C_t$ from the input features $X_t$. The diagram depicts one
cell; the model stacks three layers.

The [cell implementation](python/models/convlstm.py#L21-L32) concatenates the
current features and previous hidden state along the channel axis. One
$5\times5$ convolution produces four blocks of 32 channels in this order.

```math
(A_i,A_f,A_o,A_g)=\operatorname{Conv}_{5\times5}([X_t,H_{t-1}]).
```

The input gate writes the candidate, the forget gate retains part of the
previous cell state, and the output gate controls what the next layer sees.
Here $\odot$ denotes elementwise multiplication.

```math
\begin{aligned}
C_t&=\operatorname{sigmoid}(A_f)\odot C_{t-1}
+\operatorname{sigmoid}(A_i)\odot\tanh(A_g),\\
H_t&=\operatorname{sigmoid}(A_o)\odot\tanh(C_t).
\end{aligned}
```

After the fifth input frame, the [decoder](python/models/predictor.py#L25-L30)
reads the last hidden state of layer three. For a window ending at frame $k$,

```math
\widehat I_{k+1}=\operatorname{sigmoid}\left(
\operatorname{Conv}_{1\times1}\left(H_5^{(3)}\right)\right).
```

<a id="3-training-strategy"></a>

## Training strategy

The code provides initial next-frame training and subsequent multi-step
fine-tuning. The first stage learns local prediction from five previous frames.
The sequence stage unrolls ten future steps and gradually replaces ground-truth
feedback with the model's own predictions through scheduled sampling.

![Scheduled sampling illustration used on the research homepage](assets/figures/battery_scheduled_sampling.png)

Scheduled sampling feeds back the simulation reference with probability
$\epsilon$ and the prediction with probability $1-\epsilon$.

| Setting | Initial training | Sequence fine-tuning |
| :--- | :---: | :---: |
| History → target frames | 5 → 1 | 5 → 10 |
| Training patch | 128 × 128 | 128 × 128 |
| Validation region | 128 × 128 patches | 512 × 512 images |
| Batch size | 64 | 16 |
| Epochs | 100 | 50 |
| Adam learning rate | `1e-3` | `1e-5` |

Both stages use 512 × 512 source images, joint spatial augmentation of field
and static channels, and gradient-norm clipping at 5. The sequence-stage
teacher-forcing probability is `max(0, 1 - step * 1e-5)`, where `step` counts
optimizer updates. Use `--field stress` to train the separate stress model.

These settings describe the training code. The supplied legacy checkpoint
contains weights only, so its training epoch, case split, and use of sequence
fine-tuning cannot be recovered from the file.

<a id="4-mse--ssim-objective"></a>

### MSE + SSIM objective

For one predicted time, flatten the batch of RGB frames into $P=3BHW$
values. The [frame loss](python/train/losses.py) averages squared differences
over those values and compares image structure on the original image grid.

```math
\ell_k=\frac{1}{P}\sum_{p=1}^{P}
\left(\widehat I_{k,p}-I_{k,p}\right)^2
+0.05\left[1-\operatorname{SSIM}(\widehat I_k,I_k)\right].
```

SSIM uses a data range of 1 for the normalized images. The
[training loop](python/train/engine.py#L87-L100) averages the frame losses
over $K=1$ step during initial training and $K=10$ during fine-tuning.
At optimizer update $s$, the default fine-tuning schedule selects the
simulation frame for feedback with probability $\epsilon_s$.

```math
\mathcal L=\frac{1}{K}\sum_{k=1}^{K}\ell_k,
\qquad \epsilon_s=\max(0,1-10^{-5}s).
```

When the prediction enters the next window, gradients can pass through
it to earlier steps. During validation the model feeds back its own
predictions at every step.

<a id="5-pretrained-weights-and-5c-prediction-results"></a>

## 5C prediction results

The 5C example uses five reference frames from **0–400 s** to predict ten
future frames at **500–1400 s**, at 512 × 512 resolution. Each predicted frame
is fed back into the input window; future reference frames are used for evaluation.

[Pretrained checkpoint](checkpoints/mse-ssim-pretrained.pth) · [Checkpoint provenance](docs/checkpoint-provenance.json)

![5C concentration: simulation reference and autoregressive prediction](assets/results/5c/rollout.gif)

**Concentration rollout, case 93203.** Left: COMSOL reference. Right: prediction
from the fixed pretrained model. The ten frames span 500–1400 s in 100 s steps;
`concentration_t01000` denotes 1000 s.

![5C concentration prediction and absolute RGB error](assets/results/5c/comparison.png)

**Selected rollout frames at 500, 800, 1100, and 1400 s.** Rows show the COMSOL
reference, prediction, and mean absolute error over the three normalized RGB
channels. The colorbar reports image-space error, not concentration units.

[Open the comparison PDF](assets/results/5c/comparison.pdf) ·
[Per-frame metrics CSV](assets/results/5c/metrics.csv) ·
[Evaluation settings and summary](assets/results/5c/evaluation.json)

| Metric | Mean over 10 frames |
| :--- | ---: |
| RGB MSE | 0.00271848 |
| RGB SSIM | 0.968459 |

Over the rollout, RGB MSE increases from `2.89e-5` at 500 s to `8.08e-3`
at 1400 s, while SSIM decreases from `0.9991` to `0.9258`. The per-frame
record therefore shows the accumulated prediction error that the mean values summarize.

Metrics include background pixels. The historical training split is unavailable,
so the held-out status of this case is unknown; this is a reproducible case
evaluation, not a generalization benchmark. Checkpoint identity, missing metadata,
and evaluation settings are recorded in
[checkpoint provenance](docs/checkpoint-provenance.json).

<a id="6-run-the-example"></a>

## Quick start

Use **Python 3.12** for the tested installation below. No GPU is needed for the
quick preview. Run all commands from the repository root.

```bash
git clone https://github.com/cyhcyh070126-bot/convlstm-battery-field-prediction.git
cd convlstm-battery-field-prediction
python -m venv .venv
```

Activate with `.venv\Scripts\Activate.ps1` on Windows PowerShell, or
`source .venv/bin/activate` on Linux/macOS. If PowerShell blocks activation,
replace `python` in the remaining commands with `.venv\Scripts\python.exe`;
no system policy change is needed. For the tested Windows CPU installation
(the CPU index also provides Linux wheels):

```bash
python -m pip install torch==2.10.0 --index-url https://download.pytorch.org/whl/cpu
python -m pip install -r requirements.txt
python -m pip check
```

For CUDA or macOS, choose the matching build using the
[PyTorch installation selector](https://pytorch.org/get-started/locally/)
before installing `requirements.txt`. The CPU build above cannot use CUDA.

### Run a CPU preview

This uses the supplied MSE + SSIM weights,
resizes the images to 64 × 64, and predicts three steps:

```bash
python -m python.evaluation.predict --case-dir "examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203" --checkpoint checkpoints/mse-ssim-pretrained.pth --output-dir outputs/5c-preview --field concentration --image-size 64 --predict-length 3 --device cpu
```

Open `outputs/5c-preview/rollout.gif` or `comparison.png`. Expect three predicted
PNG frames, a comparison PNG/PDF, a GIF, `metrics.csv`, and `evaluation.json`.
The preview uses a smaller spatial grid and shorter rollout. To reproduce the
configuration of the [displayed results](#5c-prediction-results), use the next command.

### Reproduce the 5C evaluation

Use the full 512 × 512 images and predict ten steps:

```bash
python -m python.evaluation.predict --case-dir "examples/data/N=60_Lognormal_mu=2.00_sigma=0.10_R0=17.288_C=5_ID=93203" --checkpoint checkpoints/mse-ssim-pretrained.pth --output-dir outputs/5c-prediction --field concentration --predict-length 10
```

Use a new or empty output directory. The evaluator writes a comparison PNG/PDF,
GIF, predicted PNG frames, per-frame CSV metrics, and a JSON report. The default
device is CUDA when available, otherwise CPU. Full-resolution execution is much
heavier than the preview; published figures were evaluated on a GPU.
See [setup, expected files, and common errors](docs/getting-started.md).

<a id="7-train-or-generate-new-data"></a>

<a id="train-and-generate-data"></a>

## Train on the dataset

### Check the training pipeline

For a short CPU execution check with the bundled cases:

```bash
python -m python.train.single_frame --data-dir examples/data --output-dir outputs/smoke --field concentration --epochs 1 --batch-size 1 --val-batch-size 1 --image-size 32 --patch-size 32 --max-batches 1 --device cpu
```

Success produces `best_model.pt`, `config.json`, `split.json`, and `history.csv`.
This command processes one training batch and one validation batch to check
installation and checkpoint saving. The
[complete CPU walkthrough](docs/getting-started.md#check-both-training-stages)
also tests sequence fine-tuning and reloading its saved weights.

### Train on a case collection

Arrange your cases as in the [data-format guide](docs/data-format.md), then run the two stages in order:

```bash
python -m python.train.single_frame --data-dir data/export_images --output-dir outputs/concentration-initial --field concentration
python -m python.train.sequence --data-dir data/export_images --checkpoint outputs/concentration-initial/best_model.pt --output-dir outputs/concentration-sequence --field concentration
```

Use `--field stress` with separate output directories to train a stress model.
The bundled cases support the execution walkthrough. For a research experiment,
point `--data-dir` to your case collection and retain the case-level split.
Run `--help` for configurable batch sizes, device, learning rate, and rollout length.

Default batch sizes are 64 for initial training and 16 for sequence training.
For a memory-efficient starting configuration, use `--batch-size 1 --val-batch-size 1`,
especially for ten-step training. Static-image caching is bounded to eight cases
per dataset instance per worker; `--num-workers 0` is the simplest starting point.
`--checkpoint` initializes weights for a new fine-tuning run with a fresh
optimizer and sampling schedule. Use a new or empty output directory for each run.

## Documentation

The [source audit](docs/source-audit.md) records the supplied MATLAB/Python
files, their roles, and changes made for execution. `source_archive/` preserves
the originals; `research_scripts/` contains the reviewed historical versions.
The commands above use the packaged implementation in `matlab/` and `python/`.

| Guide | What it covers |
| :--- | :--- |
| [Getting started](docs/getting-started.md) | Installation, expected outputs, and troubleshooting |
| [A complete simulation sample](docs/simulation-sample.md) | Microstructure, field images, conditioning maps, and training windows |
| [MATLAB workflow](docs/matlab-workflow.md) | Geometry generation, COMSOL setup, and image export |
| [Data format](docs/data-format.md) | Folder layout and image conventions |
| [Reproducibility](docs/reproducibility.md) | Verified environments, execution records, and checks |

For common setup problems, see [troubleshooting](docs/getting-started.md#troubleshooting).

## Repository layout and checks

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

Run `python -m unittest discover -s tests -v`. The 15 Python tests cover
model execution, data loading, checkpoints, output protection and original-source
numerical parity. Additional
checks cover the two-stage training walkthrough, 5C prediction, MATLAB syntax,
and six image-export tests. See [reproducibility notes](docs/reproducibility.md)
for environments and execution records.

## References and attribution

- The recurrent implementation follows [ndrplz/ConvLSTM_pytorch](https://github.com/ndrplz/ConvLSTM_pytorch); its [MIT notice](third_party/ConvLSTM_pytorch-LICENSE) is retained.
- SSIM uses [pytorch-msssim](https://github.com/VainF/pytorch-msssim).

See [third-party notices](THIRD_PARTY_NOTICES.md) for attribution and licensing scope.
