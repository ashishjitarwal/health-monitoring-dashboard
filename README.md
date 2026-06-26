# 🫀 Human Health Monitoring System
### A clinical-grade biosignal analysis dashboard built entirely in MATLAB

![Status](https://img.shields.io/badge/Status-Complete-brightgreen?style=flat-square)
![Platform](https://img.shields.io/badge/Platform-MATLAB-orange?style=flat-square)
![Toolbox](https://img.shields.io/badge/Requires-Signal%20Processing%20Toolbox-blue?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-lightgrey?style=flat-square)

> A real-time patient monitoring system that acquires simulated physiological signals (ECG, PPG, temperature), processes them through a multi-stage DSP pipeline, extracts 15+ clinical biomarkers, and renders everything in a fully interactive 3-tab dashboard — all in native MATLAB.

---

## 📸 Dashboard Preview

| Main Dashboard | HRV Deep Dive | Report & Export |
|:---:|:---:|:---:|
| ![Main](screenshots/dashboard.png) | ![HRV](screenshots/hrv_deep_dive.png) | ![Report](screenshots/report.png) |
| ECG strip, vital cards, trend plots | Poincaré, HRV spectrum, tachogram | Score breakdown + clinical report |

---

## ✨ What This Does

This system simulates a realistic 2-minute patient recording and runs it through an end-to-end biomedical signal processing pipeline — the same stages used in real clinical monitors:

```
Raw Biosignals → Filtering → Feature Extraction → Clinical Scoring → Dashboard UI
```

Every metric shown is computed from scratch using signal processing principles, not lookup tables.

---

## 🏗️ System Architecture

```
health_monitor.m
│
├── get_parameters()          # Clinical thresholds & patient metadata
├── get_color_palette()       # UI theme (dark clinical aesthetic)
│
├── simulate_patient_data()   # ECG, PPG-IR, PPG-Red, Temperature
│   ├── Realistic ECG morphology (P, Q, R, S, T waves)
│   ├── HR drift + HRV noise injection
│   ├── Baseline wander, EMG, 50 Hz powerline artifacts
│   └── Ratio-of-ratios PPG model for SpO2
│
├── process_health_data()     # Full DSP pipeline
│   ├── ECG bandpass filter (0.5–40 Hz, Butterworth 4th order)
│   ├── Pan-Tompkins-inspired R-peak detection (MWI method)
│   ├── PVC/ectopic beat rejection
│   ├── Time-domain HRV (RMSSD, SDNN, pNN50, SD1, SD2, HTI)
│   ├── Frequency-domain HRV (LF/HF via Welch PSD)
│   ├── Nonlinear HRV (DFA α1 via detrended fluctuation analysis)
│   ├── SpO2 estimation (sliding-window R-ratio method)
│   ├── Respiratory rate (BW-filtered ECG, 0.15–0.40 Hz)
│   └── Signal Quality Index (ECG SNR + PPG amplitude variance)
│
├── evaluate_health_status()  # Weighted composite health score + alerts
│
└── create_dashboard()        # 3-tab interactive UI
    ├── build_tab1()          # Main Dashboard
    ├── build_tab2()          # HRV Deep Dive
    └── build_tab3()          # Report & Export
```

---

## 🔬 Signal Processing Pipeline — In Depth

### 1 · ECG Acquisition & Filtering

The ECG is synthesized with authentic cardiac morphology: six Gaussian kernels model the P, Q, R, S, T, and U waves with physiologically correct amplitudes and timing. On top of the clean signal, three noise sources are added to reflect real clinical conditions:

| Noise Type | Model | Frequency |
|---|---|---|
| Baseline wander | Sinusoidal drift | 0.15 Hz + 0.32 Hz |
| EMG artifact | Gaussian white noise | Broadband |
| Powerline interference | Pure sinusoid | 50 Hz |

A **4th-order zero-phase Butterworth bandpass filter** (0.5–40 Hz) is applied with `filtfilt` to eliminate both low-frequency drift and high-frequency EMG while preserving QRS morphology.

### 2 · R-Peak Detection

Inspired by the **Pan-Tompkins algorithm**, the detector uses a moving-window integration approach:

1. Differentiate the filtered ECG to emphasize slope
2. Square the derivative to amplify large excursions
3. Apply a 150 ms moving-window integrator
4. Run adaptive dual-threshold peak detection (`findpeaks`)
5. Refine each peak location to the true ECG maximum within a ±15 ms window

### 3 · Ectopic Beat Rejection

Premature ventricular contractions (PVCs) are flagged when an RR interval falls below **75% of the median RR** — the standard clinical criterion. Both the flagged beat and its successor are excluded from HRV analysis, preventing outlier contamination of downstream metrics.

### 4 · HRV Analysis

Heart Rate Variability is the gold-standard autonomic nervous system biomarker. The system computes metrics across three domains:

**Time Domain**
| Metric | Clinical Meaning | Normal Range |
|---|---|---|
| RMSSD | Short-term vagal tone | > 40 ms |
| SDNN | Overall HRV (sympatho-vagal balance) | > 50 ms |
| pNN50 | % beats differing > 50 ms | > 20% |
| SD1 / SD2 | Poincaré short/long-axis spread | — |
| HTI | Histogram triangular index | — |

**Frequency Domain** (via Hanning-windowed FFT on PCHIP-interpolated RR series at 4 Hz)
| Band | Range | Physiological Meaning |
|---|---|---|
| LF (Low Frequency) | 0.04–0.15 Hz | Sympathetic + parasympathetic activity |
| HF (High Frequency) | 0.15–0.40 Hz | Parasympathetic (vagal) activity |
| LF/HF Ratio | — | Sympatho-vagal balance index |

**Nonlinear Domain**
- **DFA α1** — Detrended Fluctuation Analysis scaling exponent over the 4–16 beat window. Values of 1.0–1.5 indicate healthy fractal correlation structure in RR intervals; values < 0.75 suggest cardiac dysfunction.

### 5 · SpO₂ Estimation

The pulse oximetry algorithm replicates the physical measurement principle used in clinical fingertip sensors:

```
R_ratio = (AC_red / DC_red) / (AC_ir / DC_ir)
SpO₂ = 110 - 25 × R_ratio
```

Computed in 5-second sliding windows using IR and Red PPG channels with a moving-mean smoother to replicate the averaging behavior of real oximeters. A **Signal Quality Index** is computed from peak amplitude variance to flag motion artifacts.

### 6 · Respiratory Rate

Extracted directly from the ECG using the **EDR (ECG-Derived Respiration)** technique: the ECG baseline wander at respiratory frequencies (0.15–0.40 Hz) is isolated with a 3rd-order zero-phase Butterworth bandpass filter, then peak detection gives the breath rate.

---

## 📊 Health Scoring Engine

A weighted composite score aggregates all six vital domains:

| Domain | Weight | Score Formula |
|---|---|---|
| Heart Rate | 22% | `100 - 2.5 × |HR - 72|` |
| HRV (RMSSD) | 22% | `min(100, RMSSD × 1.5)` |
| SpO₂ | 22% | `(SpO₂ - 85) × 10` |
| Temperature | 14% | `100 - 30 × |Temp - 36.8|` |
| Respiratory Rate | 10% | `100 - 5 × |RR - 16|` |
| Signal Quality | 10% | `mean(ECG_SQI, PPG_SQI)` |

**Hard overrides:** SpO₂ < 95% caps the score at 85; SpO₂ < 92% caps at 70 — reflecting clinical priority escalation rules.

The final status maps to one of three states: **HEALTHY** (≥ 80), **WARNING** (55–79), or **CRITICAL** (< 55 or SpO₂ < 92%).

---

## 🖥️ Dashboard — Tab by Tab

### Tab 1 — Main Dashboard
- **7 vital cards** — HR, SpO₂, Temperature, Resp Rate, RMSSD, ECG SQI, Health Score — each with color-coded status borders and trend arrows (↑ ↓ →)
- **Interactive ECG strip** — 10-second scrollable window over a red-grid background (clinical ECG paper aesthetic), R-peaks marked in red
- **3 trend plots** — HR over time with normal range bands, SpO₂ with 95% CI shading, Temperature with fever/hypothermia zones
- **Clinical alerts panel** — real-time flags with severity icons (⛔ CRITICAL / ⚠ WARNING / ✓ OK / ℹ INFO)

### Tab 2 — HRV Deep Dive
- **Poincaré scatter plot** — RRₙ vs RRₙ₊₁ with fitted SD1/SD2 ellipse; reveals short vs long-term HRV structure
- **HRV Power Spectrum** — LF and HF bands colour-filled on a Welch PSD; LF/HF ratio in title
- **RR Tachogram** — beat-to-beat interval timeline with ectopics removed and mean line overlay
- **PPG Waveform** — IR and Red channels side-by-side showing pulse morphology
- **Heart Rate Gauge** — semicircular speedometer with blue/green/red zones
- **HRV Metrics Table** — 13 metrics with colour-coded health status per value

### Tab 3 — Report & Export
- **Health Score Bar Chart** — per-domain breakdown with threshold lines at 80 and 55
- **Arc Gauge** — composite health score rendered as a circular progress indicator
- **Clinical Report** — auto-generated monospaced report covering patient info, vitals, HRV time/frequency domain, signal quality, alerts, and ANS interpretation; ready to copy or screenshot

---

## 🧠 Autonomic Nervous System Interpretation

The system classifies ANS status from the combination of RMSSD and LF/HF ratio:

| RMSSD | LF/HF | Classification |
|---|---|---|
| > 50 ms | 0.5 – 2.5 | Balanced ANS (Healthy) |
| > 30 ms | Any | Moderate Activity / Mild Stress |
| ≤ 30 ms | Any | Reduced HRV — High Stress or Fatigue |

---

## 🚀 Getting Started

**Requirements**
- MATLAB R2021a or later
- Signal Processing Toolbox

```bash
# Clone the repository
git clone https://github.com/YOUR_USERNAME/health-monitoring-dashboard.git
cd health-monitoring-dashboard
```

Open `health_monitor.m` in MATLAB and press **Run**. The full pipeline executes in ~3–5 seconds and the dashboard opens automatically.

No external data files required — the simulation is self-contained and seeded (`rng(42)`) for reproducibility.

---

## 📁 Project Structure

```
health-monitoring-dashboard/
│
├── health_monitor.m          # Entire system — single self-contained file
├── README.md
└── screenshots/
    ├── dashboard.png         # Tab 1 — Main Dashboard
    ├── hrv_deep_dive.png     # Tab 2 — HRV Deep Dive
    └── report.png            # Tab 3 — Report & Export
```

---

## 🔧 Configuration

All clinical thresholds and patient parameters live in `get_parameters()` and are easy to modify:

```matlab
P.HR_LOW    = 60;    % Bradycardia threshold (BPM)
P.HR_HIGH   = 100;   % Tachycardia threshold (BPM)
P.SPO2_LOW  = 95;    % Hypoxemia threshold (%)
P.FEVER     = 37.5;  % Fever threshold (°C)
P.HYPO_TEMP = 36.0;  % Hypothermia threshold (°C)
P.HRV_LOW   = 20;    % Low HRV warning (ms RMSSD)
P.base_bpm  = 72;    % Simulated baseline heart rate
P.dur       = 120;   % Recording duration (seconds)
```

---

## 📚 Technical References

The algorithms implemented here are based on established clinical and academic methods:

- **Pan-Tompkins (1985)** — Real-time QRS detection algorithm
- **Task Force ESC/NASPE (1996)** — HRV standards of measurement and clinical use
- **Peng et al. (1995)** — Detrended Fluctuation Analysis of long-range correlations
- **Webster (2009)** — Medical Instrumentation: Application and Design
- **Clifford et al. (2006)** — Advanced Methods and Tools for ECG Data Analysis

---

## 🗺️ Potential Extensions

- [ ] Live serial port input from real biosensor hardware (Arduino / ADS1292)
- [ ] Atrial fibrillation detection from RR irregularity features
- [ ] Kalman-filter-based SpO₂ estimation
- [ ] MATLAB App Designer migration for packaged executable
- [ ] PDF export of the clinical report
- [ ] Multi-patient session logging to `.mat` or `.csv`

---

## 👤 Author

Built as a personal project exploring the intersection of DSP, biomedical engineering, and clinical UI design.

Feel free to open an issue, fork, or reach out — always happy to talk signal processing.

---

*Built with MATLAB · Signal Processing Toolbox · No external dependencies*
