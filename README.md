# 🫀 Human Health Monitoring System

> **A MATLAB-based biomedical signal processing dashboard that simulates patient vital signs, extracts clinically relevant biomarkers, and visualizes the results through an interactive hospital-inspired monitoring interface.**

<p align="center">
<img src="screenshots/dashboard.png" width="95%">
</p>

---

## Overview

This project demonstrates an end-to-end health monitoring pipeline entirely in MATLAB. Starting from simulated physiological signals, the application performs signal conditioning, feature extraction, heart rate variability analysis, pulse oximetry estimation, respiratory analysis, signal quality assessment, health scoring, and report generation.

Rather than displaying pre-computed values, every metric shown on the dashboard is calculated using digital signal processing techniques commonly used in biomedical engineering.

---

# ✨ Highlights

- 🫀 Realistic ECG, PPG and temperature simulation
- 📈 Interactive three-tab monitoring dashboard
- 🔬 Complete ECG processing pipeline
- ❤️ Time, frequency and nonlinear HRV analysis
- 🩸 SpO₂ estimation using dual-channel PPG
- 🌬 ECG-derived respiration estimation
- 📊 Signal Quality Index (SQI)
- 🚨 Automatic clinical alerts
- 🧠 Composite health scoring engine
- 📄 Auto-generated patient report
- 📦 Single self-contained MATLAB project

---

# 📷 Dashboard Walkthrough

## Main Dashboard

![Main Dashboard](screenshots/dashboard.png)

The main dashboard provides a real-time overview of the patient's condition.

### Includes

- Vital sign summary cards
- Scrollable ECG viewer
- Heart rate trend
- SpO₂ trend
- Temperature trend
- Clinical alerts
- Composite health score

---

## HRV Deep Dive

![HRV Dashboard](screenshots/hrv_deep_dive.png)

A dedicated workspace for heart rate variability and waveform analysis.

### Includes

- Poincaré plot
- HRV power spectrum
- RR tachogram
- PPG waveform visualization
- Heart rate gauge
- HRV metrics table

---

## Report & Export

![Report Dashboard](screenshots/report.png)

Summarizes the complete patient assessment in an easy-to-read report.

### Includes

- Health score breakdown
- Composite score gauge
- Patient summary
- Clinical interpretation
- Signal quality assessment
- Vital statistics

---

# ⚙ Processing Pipeline

```text
           Simulated Patient Data
                    │
      ECG • PPG • Temperature
                    │
                    ▼
          Signal Conditioning
    Butterworth Filtering • Denoising
                    │
                    ▼
         Feature Extraction
 HR • HRV • SpO₂ • Respiration • SQI
                    │
                    ▼
      Clinical Interpretation
 Alerts • Health Score • Status
                    │
                    ▼
      Interactive MATLAB Dashboard
```

---

# 🧠 Algorithms

## ECG Processing

- 4th-order Butterworth Band-pass Filter
- Adaptive R-Peak Detection
- Moving Window Integration
- PVC Detection and Rejection

## HRV Analysis

### Time Domain

- RMSSD
- SDNN
- pNN50
- SD1
- SD2
- HTI

### Frequency Domain

- LF Power
- HF Power
- LF/HF Ratio

### Nonlinear Analysis

- DFA α1
- Poincaré Plot Analysis

## Pulse Oximetry

- Dual-channel PPG simulation
- Ratio-of-ratios SpO₂ estimation
- Sliding-window averaging
- Signal Quality Index

## Respiratory Analysis

- ECG-derived respiration
- Respiratory rate estimation

---

# 📁 Project Structure

```text
health-monitoring-system/
│
├── health_monitor.m
├── README.md
└── screenshots/
    ├── dashboard.png
    ├── hrv_deep_dive.png
    └── report.png
```

---

# 🚀 Getting Started

## Requirements

- MATLAB R2021a or newer
- Signal Processing Toolbox

## Clone

```bash
git clone https://github.com/ashishjitarwal/health-monitoring-system.git
cd health-monitoring-system
```

## Run

```matlab
health_monitor
```

The dashboard launches automatically after processing the simulated patient recording.

---

# 💡 Technical Notes

The project implements the complete workflow inside a single MATLAB file while maintaining a modular architecture through local helper functions. The dashboard uses MATLAB UI components and custom plotting routines to provide a modern clinical interface without requiring external datasets or dependencies.

---

# 🔮 Future Improvements

- Live ECG acquisition
- Arduino / ESP32 integration
- PDF report export
- Arrhythmia detection
- Multi-patient monitoring
- Cloud logging
- MATLAB App Designer version

---

# 📚 References

- Pan & Tompkins, 1985 — Real-Time QRS Detection
- Task Force ESC/NASPE, 1996 — Heart Rate Variability Standards
- Peng et al., 1995 — Detrended Fluctuation Analysis
- Webster — Medical Instrumentation

---

# 📄 License

This project is released under the MIT License.

---

<p align="center">

**Built with MATLAB • Digital Signal Processing • Biomedical Signal Analysis**

</p>
