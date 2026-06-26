% health_monitor.m
% =========================================================
%  HUMAN HEALTH MONITORING SYSTEM
%  Refactored into a clean, modular structure.
% =========================================================

clc; clear; close all;

%% ══════════════════════════════════════════════════════════
%  § 1  MAIN PIPELINE
%% ══════════════════════════════════════════════════════════

fprintf('╔══════════════════════════════════════╗\n');
fprintf('║  Health Monitoring System            ║\n');
fprintf('╚══════════════════════════════════════╝\n');

% 1. Initialization & Parameters
fprintf('[1/5] Loading parameters...\n');
P = get_parameters();
C = get_color_palette();

% 2. Generate Simulated Data
fprintf('[2/5] Simulating patient data...\n');
[ecg_raw, ppg_ir, ppg_red, temp_raw, t] = simulate_patient_data(P);

% 3. Process Signals
fprintf('[3/5] Processing vital signs...\n');
results = process_health_data(ecg_raw, ppg_ir, ppg_red, temp_raw, t, P);

% 4. Evaluate Health Status
fprintf('[4/5] Evaluating health status & alerts...\n');
[health_score, status_str, status_rgb, alerts, alert_sev] = ...
    evaluate_health_status(results, P, C);

% 5. Build UI Dashboard
fprintf('[5/5] Rendering dashboard UI...\n');
fig = create_dashboard(t, ecg_raw, results, P, C, health_score, ...
    status_str, status_rgb, alerts, alert_sev);

fprintf('Dashboard complete.\n');


%% ══════════════════════════════════════════════════════════
%  LOCAL FUNCTIONS
%% ══════════════════════════════════════════════════════════

% -----------------------------------------------------------
%  Parameters & Styling
% -----------------------------------------------------------
function P = get_parameters()
    P.Fs           = 500;
    P.dur          = 120;
    P.HR_LOW       = 60;
    P.HR_HIGH      = 100;
    P.SPO2_LOW     = 95;
    P.FEVER        = 37.5;
    P.HYPO_TEMP    = 36.0;
    P.HRV_LOW      = 20;
    P.PVC_THRESH   = 0.75;
    P.base_bpm     = 72;
    P.pat.id       = 'P-2025-001';
    P.pat.name     = 'Demo Patient';
    P.pat.age      = 22;
    P.pat.sex      = 'Male';
end

function C = get_color_palette()
    C.bg      = [0.055 0.058 0.095];
    C.panel   = [0.10  0.10  0.16 ];
    C.card    = [0.13  0.13  0.20 ];
    C.border  = [0.22  0.22  0.30 ];
    C.ecg     = [0.12  0.92  0.45 ];
    C.hr      = [1.00  0.58  0.10 ];
    C.spo2    = [0.25  0.68  1.00 ];
    C.temp    = [1.00  0.32  0.32 ];
    C.resp    = [0.85  0.55  1.00 ];
    C.hrv     = [0.65  0.40  1.00 ];
    C.ppg_ir  = [1.00  0.38  0.38 ];
    C.ppg_red = [0.30  0.72  1.00 ];
    C.ok      = [0.22  0.88  0.32 ];
    C.warn    = [1.00  0.72  0.08 ];
    C.crit    = [1.00  0.22  0.22 ];
    C.info    = [0.45  0.78  1.00 ];
    C.txt     = [0.88  0.88  0.92 ];
    C.sub     = [0.52  0.52  0.60 ];
end

% -----------------------------------------------------------
%  Data Simulation
% -----------------------------------------------------------
function [ecg_noisy, ppg_ir, ppg_red, temp_sm, t] = simulate_patient_data(P)
    rng(42); % For reproducibility
    Fs  = P.Fs;  
    dur = P.dur;
    t   = (0 : 1/Fs : dur-1/Fs);
    N   = length(t);

    % 1. ECG
    hr_drift  = 5 * sin(2 * pi * 0.008 * t);
    hrv_noise = 2.0 * randn(1, N);
    inst_hr   = max(45, min(160, P.base_bpm + hr_drift + hrv_noise));
    
    ecg_clean = zeros(1, N); 
    current_t = 0; 
    idx = 0;
    
    while current_t < t(end) - 0.6
        idx = idx + 1;
        hr_now = inst_hr(min(round(current_t * Fs) + 1, N));
        rr = 60 / hr_now;
        
        waves = [
            0.040, -0.10, 0.025; 
            0.090, -0.05, 0.010; 
            0.120,  1.20, 0.015;
            0.170, -0.20, 0.010; 
            0.290,  0.25, 0.040; 
            0.460,  0.04, 0.020
        ];
        
        for w = 1:6
            dt = t - (current_t + waves(w, 1));
            ecg_clean = ecg_clean + waves(w, 2) * exp(-dt.^2 / (2 * waves(w, 3)^2));
        end
        
        current_t = current_t + rr;
        if idx > 5000
            break; 
        end
    end
    
    bw        = 0.06 * sin(2 * pi * 0.15 * t) + 0.03 * sin(2 * pi * 0.32 * t);
    emg       = 0.035 * randn(1, N);
    pl        = 0.015 * sin(2 * pi * 50 * t);
    ecg_noisy = ecg_clean + bw + emg + pl;

    % 2. PPG
    ppg_f   = P.base_bpm / 60;
    ppg_ir  = 1.0 + 0.15 * sin(2 * pi * ppg_f * t) + 0.018 * randn(1, N);
    ppg_red = 1.0 + 0.10 * sin(2 * pi * ppg_f * t + 0.12) + 0.018 * randn(1, N);

    % 3. Temperature
    n_temp  = 120;
    temp_rw = 36.8 + cumsum([0, 0.025 * randn(1, n_temp - 1)]);
    temp_sm = max(35.5, min(39.0, movmean(temp_rw, 7)));
end

% -----------------------------------------------------------
%  Signal Processing Pipeline
% -----------------------------------------------------------
function R = process_health_data(ecg_noisy, ppg_ir, ppg_red, temp_sm, t, P)
    Fs = P.Fs;
    N  = length(t);
    R  = struct();
    
    % --- ECG FILTERING ---
    [b, a]       = butter(4, [0.5 40] / (Fs / 2), 'bandpass');
    R.ecg_filt   = filtfilt(b, a, ecg_noisy);

    % --- R-PEAK DETECTION ---
    ecg_d        = diff(R.ecg_filt); 
    ecg_d(end+1) = ecg_d(end);
    ecg_sq       = ecg_d.^2;
    ecg_mwi      = movmean(ecg_sq, round(0.15 * Fs));
    min_dist     = round(0.25 * Fs);
    thr1         = 0.35 * max(ecg_mwi);
    
    [~, rl] = findpeaks(ecg_mwi, 'MinPeakHeight', thr1, ...
        'MinPeakDistance', min_dist);
        
    if isempty(rl)
        thr2 = thr1; 
    else
        thr2 = 0.5 * median(ecg_mwi(rl)); 
    end
    
    [~, rl] = findpeaks(ecg_mwi, 'MinPeakHeight', thr2, ...
        'MinPeakDistance', min_dist);
        
    ref = round(0.015 * Fs);
    for k = 1:length(rl)
        lo = max(1, rl(k) - ref); 
        hi = min(N, rl(k) + ref);
        [~, rel] = max(R.ecg_filt(lo:hi));
        rl(k) = lo + rel - 1;
    end
    R.rl = unique(rl);

    % --- PVC REJECTION ---
    RR_raw   = diff(R.rl) / Fs * 1000; % ms
    med_rr   = median(RR_raw);
    pvc_mask = RR_raw < P.PVC_THRESH * med_rr;
    R.n_pvc  = sum(pvc_mask);
    
    bad_beats = unique([find(pvc_mask), find(pvc_mask) + 1]);
    bad_beats(bad_beats > length(RR_raw)) = [];
    
    R.RR_clean = RR_raw; 
    R.RR_clean(bad_beats) = [];

    % --- TIME DOMAIN HRV ---
    if numel(R.RR_clean) < 3
        R.RR_clean = [800 810 790]; 
    end
    
    RR_s      = R.RR_clean / 1000;
    HR_beat   = 60 ./ RR_s;
    R.HR_mean = mean(HR_beat);
    R.HR_std  = std(HR_beat);
    R.RMSSD   = sqrt(mean(diff(R.RR_clean).^2));
    R.SDNN    = std(R.RR_clean);
    R.pNN50   = 100 * sum(abs(diff(R.RR_clean)) > 50) / length(R.RR_clean);
    
    R.RR_n    = R.RR_clean(1:end-1);
    R.RR_n1   = R.RR_clean(2:end);
    R.SD1     = std(R.RR_n1 - R.RR_n) / sqrt(2);
    R.SD2     = std(R.RR_n1 + R.RR_n) / sqrt(2);
    
    hti_bin   = 1/128 * 1000;
    edges     = (floor(min(R.RR_clean)/hti_bin)*hti_bin) : hti_bin : ...
                (ceil(max(R.RR_clean)/hti_bin)*hti_bin);
    hcounts   = histcounts(R.RR_clean, edges);
    
    R.HTI     = length(R.RR_clean) / max(hcounts);
    R.alpha1  = compute_dfa(R.RR_clean, 4, 16);

    win_sp   = 5 * Fs;  
    n_wins   = floor(N / win_sp);
    R.HR_sl  = NaN(1, n_wins);  
    R.t_sl   = zeros(1, n_wins);
    
    for w = 1:n_wins
        ws  = (w - 1) * win_sp + 1; 
        we  = w * win_sp;
        idx = R.rl(R.rl >= ws & R.rl <= we);
        
        if numel(idx) >= 2
            R.HR_sl(w) = mean(60 ./ (diff(idx) / Fs)); 
        end
        R.t_sl(w) = (ws + we) / 2 / Fs;
    end
    
    valid_hr = R.HR_sl(~isnan(R.HR_sl));
    trend_hr = 0; 
    
    if length(valid_hr) >= 6
        trend_hr = mean(valid_hr(end-2:end)) - mean(valid_hr(1:3)); 
    end
    R.hr_arrow = arrow_str(trend_hr, 2);

    % --- FREQ DOMAIN HRV ---
    rr_times = [0, cumsum(RR_s)];
    rr_ut    = rr_times(1) : 0.25 : rr_times(end);
    rr_u     = interp1(rr_times, [RR_s(1), RR_s], rr_ut, 'pchip');
    rr_u     = detrend(rr_u);
    
    Nhrv     = length(rr_u);
    w_h      = hann(Nhrv)';
    PSD_hrv  = abs(fft(rr_u .* w_h)).^2 / Nhrv;
    R.f_hrv  = (0 : Nhrv-1) * 4 / Nhrv;
    
    half     = 1:floor(Nhrv / 2);
    R.PSD_hrv= PSD_hrv(half); 
    R.f_hrv  = R.f_hrv(half);
    
    R.LF_b   = R.f_hrv >= 0.04 & R.f_hrv <= 0.15;
    R.HF_b   = R.f_hrv >= 0.15 & R.f_hrv <= 0.40;
    
    R.LF_p   = trapz(R.f_hrv(R.LF_b), R.PSD_hrv(R.LF_b));
    R.HF_p   = trapz(R.f_hrv(R.HF_b), R.PSD_hrv(R.HF_b));
    R.LF_HF  = NaN; 
    
    if R.HF_p >= eps
        R.LF_HF = R.LF_p / R.HF_p; 
    end

    % --- SpO2 ---
    SpO2_sl = zeros(1, n_wins);
    for w = 1:n_wins
        ws   = (w - 1) * win_sp + 1; 
        we   = w * win_sp;
        ac_r = std(ppg_red(ws:we)); 
        dc_r = mean(ppg_red(ws:we));
        ac_i = std(ppg_ir(ws:we));  
        dc_i = mean(ppg_ir(ws:we));
        R_w  = (ac_r / dc_r) / (ac_i / dc_i);
        SpO2_sl(w) = 110 - 25 * R_w;
    end
    
    R.SpO2_sl  = max(85, min(100, movmean(SpO2_sl + 0.4 * randn(1, n_wins), 3)));
    R.SpO2_gl  = mean(R.SpO2_sl);
    R.SpO2_std = std(R.SpO2_sl);
    R.SpO2_hi  = min(100, R.SpO2_sl + 1.96 * R.SpO2_std);
    R.SpO2_lo  = max(85,  R.SpO2_sl - 1.96 * R.SpO2_std);
    R.spo2_arrow = arrow_str(R.SpO2_sl(end) - R.SpO2_sl(1), 0.5);

    [~, ppg_pk] = findpeaks(ppg_ir, 'MinPeakDistance', round(0.5 * Fs));
    R.SQI_ppg = 75;
    if numel(ppg_pk) >= 4
        pv = ppg_ir(ppg_pk); 
        R.SQI_ppg = max(0, 100 - 200 * std(pv) / mean(pv));
    end

    % --- TEMP & RESP ---
    R.temp_sm = temp_sm;
    n_temp    = 120;
    R.t_temp  = linspace(0, P.dur, n_temp);
    R.temp_arrow = arrow_str(temp_sm(end) - temp_sm(1), 0.1);

    [z_bw, p_bw, k_bw] = butter(3, [0.15 0.40] / (Fs / 2), 'bandpass'); 
    [sos_bw, g_bw]     = zp2sos(z_bw, p_bw, k_bw);
    bw_sig             = filtfilt(sos_bw, g_bw, ecg_noisy);
    
    [~, resp_pk] = findpeaks(bw_sig, 'MinPeakDistance', round(0.8 * Fs));
    R.RespRate = 16;
    if numel(resp_pk) >= 2
        R.RespRate = max(8, min(40, 60 / mean(diff(resp_pk) / Fs)));
    end

    % --- ECG SQI ---
    [b_hf, a_hf] = butter(4, 80 / (Fs / 2), 'high');
    noise_ecg    = filtfilt(b_hf, a_hf, ecg_noisy);
    SNR_ecg      = 10 * log10(var(R.ecg_filt) / max(var(noise_ecg), 1e-12));
    R.SQI_ecg    = min(100, max(0, 50 + 2.5 * SNR_ecg));

    R.ppg_ir  = ppg_ir;
    R.ppg_red = ppg_red;
end

% -----------------------------------------------------------
%  Evaluation & Alerting
% -----------------------------------------------------------
function [health_score, status_str, status_rgb, alerts, alert_sev] = ...
    evaluate_health_status(R, P, C)
    
    % Composite Health Score
    score_hr   = 100 - min(100, 2.5 * abs(R.HR_mean - 72));
    score_hrv  = min(100, R.RMSSD * 1.5);
    score_spo2 = min(100, max(0, (R.SpO2_gl - 85) * 10));
    score_temp = 100 - min(100, 30 * abs(mean(R.temp_sm) - 36.8));
    score_resp = 100 - min(100, 5 * abs(R.RespRate - 16));
    score_sqi  = (R.SQI_ecg + R.SQI_ppg) / 2;

    W = [0.22 0.22 0.22 0.14 0.10 0.10];
    S = [score_hr, score_hrv, score_spo2, score_temp, score_resp, score_sqi];
    health_score = max(0, min(100, round(dot(W, S))));

    if R.SpO2_gl < 95
        health_score = min(health_score, 85); 
    end
    
    if R.SpO2_gl < 92
        health_score = min(health_score, 70); 
    end

    if R.SpO2_gl < 92
        status_str = 'CRITICAL'; 
        status_rgb = C.crit;
    elseif R.SpO2_gl < 95
        status_str = 'WARNING';  
        status_rgb = C.warn;
    elseif health_score >= 80
        status_str = 'HEALTHY';  
        status_rgb = C.ok;
    elseif health_score >= 55
        status_str = 'WARNING';  
        status_rgb = C.warn;
    else
        status_str = 'CRITICAL'; 
        status_rgb = C.crit;
    end

    % Alerts
    alerts = {}; 
    alert_sev = {};
    
    if R.HR_mean < P.HR_LOW
        alerts{end+1} = sprintf('BRADYCARDIA  HR=%.0f BPM (<60)', R.HR_mean);    
        alert_sev{end+1} = 'warn'; 
    end
    
    if R.HR_mean > P.HR_HIGH
        alerts{end+1} = sprintf('TACHYCARDIA  HR=%.0f BPM (>100)', R.HR_mean);   
        alert_sev{end+1} = 'warn'; 
    end
    
    if R.SpO2_gl < P.SPO2_LOW
        alerts{end+1} = sprintf('LOW SpO2  %.1f%% (<95%%)', R.SpO2_gl);          
        alert_sev{end+1} = 'crit'; 
    end
    
    if max(R.temp_sm) > P.FEVER
        alerts{end+1} = sprintf('FEVER  Peak %.2f°C (>37.5)', max(R.temp_sm));   
        alert_sev{end+1} = 'warn'; 
    end
    
    if min(R.temp_sm) < P.HYPO_TEMP
        alerts{end+1} = sprintf('HYPOTHERMIA  Min %.2f°C (<36.0)', min(R.temp_sm));
        alert_sev{end+1} = 'crit';
    end
    
    if R.RMSSD < P.HRV_LOW
        alerts{end+1} = sprintf('LOW HRV  RMSSD=%.1f ms', R.RMSSD);             
        alert_sev{end+1} = 'warn'; 
    end
    
    if R.n_pvc > 3
        alerts{end+1} = sprintf('ECTOPIC BEATS  %d PVCs detected', R.n_pvc);    
        alert_sev{end+1} = 'warn'; 
    end
    
    if R.RespRate > 20
        alerts{end+1} = sprintf('HIGH RESP RATE  %.0f br/min', R.RespRate);      
        alert_sev{end+1} = 'warn'; 
    end
    
    if R.SQI_ecg < 60
        alerts{end+1} = sprintf('POOR ECG QUALITY  SQI=%.0f%%', R.SQI_ecg);     
        alert_sev{end+1} = 'info'; 
    end
    
    if isempty(alerts)
        alerts{1} = 'All vitals within normal limits'; 
        alert_sev{1} = 'ok'; 
    end
end

% -----------------------------------------------------------
%  UI Dashboard Construction
% -----------------------------------------------------------
function fig = create_dashboard(t, ecg_raw, R, P, C, health_score, ...
    status_str, status_rgb, alerts, alert_sev)
    
    FW = 1520; FH = 920; 
    fig = uifigure('Name', 'Health Monitoring Dashboard', ...
        'Color', C.bg, 'Position', [10 10 FW FH]);

    % Header
    HDR = 56;
    hdr = uipanel(fig, 'Position', [0 FH-HDR FW HDR], ...
        'BackgroundColor', [0.09 0.09 0.15], 'BorderType', 'none');
        
    uilabel(hdr, 'Position', [14 18 520 28], ...
        'Text', '🫀  HUMAN HEALTH MONITORING SYSTEM', ...
        'FontColor', [0.95 0.95 0.98], 'FontSize', 15, 'FontWeight', 'bold');
        
    uilabel(hdr, 'Position', [14 4 700 14], ...
        'Text', sprintf('ID: %s   |   %s   |   Age: %d   |   %s   |   Duration: %d s', ...
        P.pat.id, P.pat.name, P.pat.age, P.pat.sex, P.dur), ...
        'FontColor', C.sub, 'FontSize', 8);
        
    uilabel(hdr, 'Position', [870 18 150 28], ...
        'Text', ['● ' status_str], 'FontColor', status_rgb, ...
        'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        
    uilabel(hdr, 'Position', [1030 18 180 28], ...
        'Text', sprintf('♥ Score: %d / 100', health_score), ...
        'FontColor', status_rgb, 'FontSize', 11, 'FontWeight', 'bold');
        
    uilabel(hdr, 'Position', [1230 18 278 22], ...
        'Text', ['🕐  ' char(datetime('now', 'Format', 'dd-MMM-yyyy  HH:mm:ss'))], ...
        'FontColor', C.sub, 'FontSize', 9, 'HorizontalAlignment', 'right');

    % Tabs
    TAB_BAR = 28;
    TH = FH - HDR - TAB_BAR;   
    TW = FW;                    

    tg   = uitabgroup(fig, 'Position', [0 0 FW FH-HDR]);
    tab1 = uitab(tg, 'Title', '  Main Dashboard  ', 'BackgroundColor', C.bg);
    tab2 = uitab(tg, 'Title', '  HRV Deep Dive   ', 'BackgroundColor', C.bg);
    tab3 = uitab(tg, 'Title', '  Report & Export ', 'BackgroundColor', C.bg);

    np = @(r) [r(1)/TW,  r(2)/TH,  r(3)/TW,  r(4)/TH];
    
    % --- TAB 1: Main Dashboard ---
    build_tab1(tab1, TH, TW, np, t, R, P, C, health_score, ...
        status_rgb, alerts, alert_sev);

    % --- TAB 2: HRV Deep Dive ---
    build_tab2(tab2, TH, TW, np, t, R, P, C);

    % --- TAB 3: Report & Export ---
    build_tab3(tab3, TH, TW, np, R, P, C, health_score, ...
        status_str, status_rgb, alerts, alert_sev);
end

% -----------------------------------------------------------
%  Tab Builder Functions
% -----------------------------------------------------------
function build_tab1(tab, TH, TW, np, t, R, P, C, health_score, ...
    status_rgb, alerts, alert_sev)
    
    CARD_H  = 104; 
    ECG_H   = 148; 
    SL_H    = 34; 
    GAP     = 14;

    % Cards
    card_labels = {'Heart Rate', 'SpO₂', 'Temperature', 'Resp Rate', ...
                   'RMSSD (HRV)', 'ECG SQI', 'Health Score'};
    card_vals   = {sprintf('%.0f', R.HR_mean), ...
                   sprintf('%.1f', R.SpO2_gl), ...
                   sprintf('%.2f', mean(R.temp_sm)), ...
                   sprintf('%.0f', R.RespRate), ...
                   sprintf('%.1f', R.RMSSD), ...
                   sprintf('%.0f%%', R.SQI_ecg), ...
                   sprintf('%d', health_score)};
    card_units  = {'BPM', '%', '°C', 'br/min', 'ms', '', '/ 100'};
    card_arrows = {R.hr_arrow, R.spo2_arrow, R.temp_arrow, '→', '→', '→', '→'};
    card_cols   = {C.hr, C.spo2, C.temp, C.resp, C.hrv, C.info, status_rgb};
    card_status = repmat({'normal'}, 1, 7);
    
    if R.HR_mean < P.HR_LOW || R.HR_mean > P.HR_HIGH
        card_status{1} = 'warn'; 
    end
    if R.SpO2_gl < P.SPO2_LOW
        card_status{2} = 'crit'; 
    end
    if mean(R.temp_sm) > P.FEVER || mean(R.temp_sm) < P.HYPO_TEMP
        card_status{3} = 'warn'; 
    end
    if R.RespRate > 20
        card_status{4} = 'warn'; 
    end
    if R.RMSSD < P.HRV_LOW
        card_status{5} = 'warn'; 
    end

    CW = floor((TW - 8 * GAP) / 7); 
    CY = TH - CARD_H - GAP;   
    
    for k = 1:7
        cx = GAP + (k - 1) * (CW + GAP);
        ring_c = C.border;
        
        if strcmp(card_status{k}, 'crit')
            ring_c = C.crit; 
        elseif strcmp(card_status{k}, 'warn')
            ring_c = C.warn; 
        end
        
        ax_c = axes('Parent', tab, 'Units', 'normalized', ...
            'Position', np([cx CY CW CARD_H]), 'Color', C.card, 'Visible', 'off');
        hold(ax_c, 'on'); 
        axis(ax_c, 'off'); 
        xlim(ax_c, [0 1]); 
        ylim(ax_c, [0 1]);
        
        rectangle(ax_c, 'Position', [0.01 0.01 0.98 0.98], ...
            'Curvature', [0.10 0.15], 'EdgeColor', ring_c, ...
            'LineWidth', 1.6, 'FaceColor', C.card);
            
        text(ax_c, 0.5, 0.84, card_labels{k}, 'Color', C.sub, ...
            'FontSize', 8.5, 'HorizontalAlignment', 'center');
            
        text(ax_c, 0.5, 0.52, card_vals{k}, 'Color', card_cols{k}, ...
            'FontSize', 21, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
            
        text(ax_c, 0.5, 0.20, [card_arrows{k} '  ' card_units{k}], ...
            'Color', C.sub, 'FontSize', 9, 'HorizontalAlignment', 'center');
    end

    % ECG Strip
    ECG_Y = CY - GAP - ECG_H;
    ax_ecg = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([GAP ECG_Y TW-2*GAP ECG_H]), 'Color', C.panel);
        
    view_s = 5; 
    view_e = 15; 
    y_lo = min(R.ecg_filt) - 0.1; 
    y_hi = max(R.ecg_filt) + 0.15;
    
    draw_ecg_strip(ax_ecg, t, R.ecg_filt, R.rl, view_s, view_e, y_lo, y_hi, C);
    style_ax(ax_ecg, C);
    
    title_str = sprintf('ECG  |  %s HR: %.1f BPM  |  RMSSD: %.1f ms  |  SDNN: %.1f ms  |  Resp: %.0f br/min', ...
        R.hr_arrow, R.HR_mean, R.RMSSD, R.SDNN, R.RespRate);
    title(ax_ecg, title_str, 'Color', C.txt, 'FontSize', 9);
    ylabel(ax_ecg, 'mV', 'Color', C.sub, 'FontSize', 8); 
    xlabel(ax_ecg, 'Time (s)', 'Color', C.sub, 'FontSize', 8);

    % Slider
    SL_Y = ECG_Y - SL_H - GAP;
    uilabel(tab, 'Position', [GAP SL_Y+4 65 18], 'Text', 'Window:', ...
        'FontColor', C.sub, 'FontSize', 8);
        
    sld = uislider(tab, 'Position', [GAP+68 SL_Y+14 TW-160 3], ...
        'Limits', [0 P.dur-10], 'Value', view_s, 'MajorTicks', 0:10:P.dur, ...
        'FontColor', C.sub, 'FontSize', 7);
        
    sld.ValueChangingFcn = @(s, e) draw_ecg_strip(ax_ecg, t, R.ecg_filt, ...
        R.rl, e.Value, e.Value+10, y_lo, y_hi, C);

    % Bottom Panels
    RC_Y = GAP; 
    RC_H = SL_Y - 2 * GAP; 
    COL_W = floor((TW - 7 * GAP) / 4);

    % HR Trend
    ax_hr = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([GAP RC_Y COL_W RC_H]), 'Color', C.panel);
    v2 = ~isnan(R.HR_sl); 
    fill_area(ax_hr, R.t_sl(v2), R.HR_sl(v2), min(R.HR_sl(v2)) - 2, C.hr, 0.13); 
    plot(ax_hr, R.t_sl(v2), R.HR_sl(v2), 'Color', C.hr, 'LineWidth', 2); 
    hold(ax_hr, 'on');
    
    yline(ax_hr, P.HR_LOW, '--', 'Color', C.sub, 'LineWidth', 0.9, ...
        'Label', '60', 'LabelHorizontalAlignment', 'left', ...
        'LabelVerticalAlignment', 'bottom', 'FontSize', 7);
    yline(ax_hr, P.HR_HIGH, '--', 'Color', C.sub, 'LineWidth', 0.9, ...
        'Label', '100', 'LabelHorizontalAlignment', 'left', ...
        'LabelVerticalAlignment', 'top', 'FontSize', 7);
        
    style_ax(ax_hr, C); 
    title(ax_hr, sprintf('%s  Heart Rate', R.hr_arrow), ...
        'Color', C.hr, 'FontSize', 9, 'FontWeight', 'bold');
    xlabel(ax_hr, 'Time (s)', 'Color', C.sub, 'FontSize', 8); 
    ylabel(ax_hr, 'BPM', 'Color', C.sub, 'FontSize', 8); 
    ylim(ax_hr, [40 150]);

    % SpO2 Trend
    ax_sp = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([3*GAP+COL_W RC_Y COL_W RC_H]), 'Color', C.panel);
    fill_area(ax_sp, R.t_sl, R.SpO2_hi, min(R.SpO2_lo) - 0.3, C.spo2, 0.08); 
    fill_area(ax_sp, R.t_sl, R.SpO2_lo, min(R.SpO2_lo) - 0.3, C.panel, 1.0); 
    plot(ax_sp, R.t_sl, R.SpO2_sl, 'Color', C.spo2, 'LineWidth', 2); 
    hold(ax_sp, 'on');
    
    yline(ax_sp, P.SPO2_LOW, '--', 'Color', C.crit, 'LineWidth', 1, ...
        'Label', '95%', 'LabelHorizontalAlignment', 'left', 'FontSize', 7);
        
    style_ax(ax_sp, C); 
    title(ax_sp, sprintf('%s  SpO₂', R.spo2_arrow), ...
        'Color', C.spo2, 'FontSize', 9, 'FontWeight', 'bold');
    xlabel(ax_sp, 'Time (s)', 'Color', C.sub, 'FontSize', 8); 
    ylabel(ax_sp, '%', 'Color', C.sub, 'FontSize', 8); 
    ylim(ax_sp, [88 102]);

    % Temp Trend
    ax_tp = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([5*GAP+2*COL_W RC_Y COL_W RC_H]), 'Color', C.panel);
    patch(ax_tp, [0 P.dur P.dur 0], [P.FEVER P.FEVER 39 39], ...
        [1 0.3 0.3], 'FaceAlpha', 0.09, 'EdgeColor', 'none'); 
    patch(ax_tp, [0 P.dur P.dur 0], [35.5 35.5 P.HYPO_TEMP P.HYPO_TEMP], ...
        [0.3 0.6 1], 'FaceAlpha', 0.09, 'EdgeColor', 'none'); 
    hold(ax_tp, 'on');
    
    fill_area(ax_tp, R.t_temp, R.temp_sm, min(R.temp_sm) - 0.05, C.temp, 0.13); 
    plot(ax_tp, R.t_temp, R.temp_sm, 'Color', C.temp, 'LineWidth', 2);
    
    yline(ax_tp, P.FEVER, '--', 'Color', C.warn, 'LineWidth', 1, ...
        'Label', 'Fever', 'LabelHorizontalAlignment', 'left', 'FontSize', 7);
    yline(ax_tp, P.HYPO_TEMP, '--', 'Color', C.spo2, 'LineWidth', 1, ...
        'Label', 'Hypo', 'LabelHorizontalAlignment', 'left', 'FontSize', 7);
        
    style_ax(ax_tp, C); 
    title(ax_tp, sprintf('%s  Temperature', R.temp_arrow), ...
        'Color', C.temp, 'FontSize', 9, 'FontWeight', 'bold');
    xlabel(ax_tp, 'Time (s)', 'Color', C.sub, 'FontSize', 8); 
    ylabel(ax_tp, '°C', 'Color', C.sub, 'FontSize', 8);

    % Alerts Panel
    ax_al_pos = np([7*GAP+3*COL_W RC_Y TW-(7*GAP+3*COL_W)-GAP RC_H]);
    ax_al = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', ax_al_pos, 'Color', C.panel, 'Visible', 'off');
    hold(ax_al, 'on'); 
    axis(ax_al, 'off'); 
    xlim(ax_al, [0 1]); 
    ylim(ax_al, [0 1]);
    
    text(ax_al, 0.5, 0.96, 'ALERTS & FLAGS', 'Color', C.txt, ...
        'FontSize', 9, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
        'FontName', 'Courier New');
        
    n_al = min(length(alerts), 8);
    for k = 1:n_al
        yp = 0.87 - (k - 1) * (0.86 / (n_al + 1)); 
        sev = alert_sev{k};
        
        if strcmp(sev, 'crit')
            ic = '⛔ '; ac = C.crit; 
        elseif strcmp(sev, 'warn')
            ic = '⚠  '; ac = C.warn; 
        elseif strcmp(sev, 'ok')
            ic = '✓  '; ac = C.ok; 
        else
            ic = 'ℹ  '; ac = C.info; 
        end
        
        text(ax_al, 0.04, yp, [ic alerts{k}], 'Color', ac, ...
            'FontSize', 8, 'FontName', 'Courier New');
    end
end

function build_tab2(tab, TH, TW, np, t, R, P, C)
    T2MID = floor(TH / 2); 
    GAP = 14; 
    PW3 = floor((TW - 8 * GAP) / 3);
    AX_TOP_H = TH - T2MID - 2 * GAP; 
    AX_TOP_Y = T2MID + GAP;

    % Poincare
    ax_pc = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([GAP AX_TOP_Y PW3 AX_TOP_H]), 'Color', C.panel);
    scatter(ax_pc, R.RR_n, R.RR_n1, 10, 'filled', ...
        'MarkerFaceColor', C.spo2, 'MarkerFaceAlpha', 0.4); 
    hold(ax_pc, 'on');
    
    lim_ = [min([R.RR_n R.RR_n1]) - 15, max([R.RR_n R.RR_n1]) + 15]; 
    plot(ax_pc, lim_, lim_, '--', 'Color', C.sub, 'LineWidth', 1);
    
    draw_poincare_ellipse(ax_pc, mean(R.RR_n), mean(R.RR_n1), ...
        R.SD1, R.SD2, C.warn); 
    style_ax(ax_pc, C);
    
    title(ax_pc, sprintf('Poincaré  SD1=%.1f ms  SD2=%.1f ms', R.SD1, R.SD2), ...
        'Color', C.spo2, 'FontSize', 9, 'FontWeight', 'bold');
    xlabel(ax_pc, 'RR_n (ms)', 'Color', C.sub, 'FontSize', 8); 
    ylabel(ax_pc, 'RR_{n+1} (ms)', 'Color', C.sub, 'FontSize', 8);

    % Spectrum
    ax_spk = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([3*GAP+PW3 AX_TOP_Y PW3 AX_TOP_H]), 'Color', C.panel);
    plot(ax_spk, R.f_hrv, R.PSD_hrv, 'Color', C.sub, 'LineWidth', 0.8); 
    hold(ax_spk, 'on');
    
    area(ax_spk, R.f_hrv(R.LF_b), R.PSD_hrv(R.LF_b), ...
        'FaceColor', C.hr, 'FaceAlpha', 0.55, 'EdgeColor', 'none');
    area(ax_spk, R.f_hrv(R.HF_b), R.PSD_hrv(R.HF_b), ...
        'FaceColor', C.spo2, 'FaceAlpha', 0.55, 'EdgeColor', 'none');
        
    style_ax(ax_spk, C); 
    legend(ax_spk, 'Total', 'LF (0.04-0.15 Hz)', 'HF (0.15-0.40 Hz)', ...
        'TextColor', C.txt, 'EdgeColor', 'none', 'Color', 'none', ...
        'FontSize', 7.5, 'Location', 'northeast');
        
    title(ax_spk, sprintf('HRV Spectrum  |  LF/HF=%.2f', R.LF_HF), ...
        'Color', C.txt, 'FontSize', 9, 'FontWeight', 'bold');
    xlabel(ax_spk, 'Frequency (Hz)', 'Color', C.sub, 'FontSize', 8); 
    ylabel(ax_spk, 'PSD (s²/Hz)', 'Color', C.sub, 'FontSize', 8); 
    xlim(ax_spk, [0 0.5]);

    % Tachogram
    ax_rr_pos = np([5*GAP+2*PW3 AX_TOP_Y TW-5*GAP-2*PW3-GAP AX_TOP_H]);
    ax_rr = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', ax_rr_pos, 'Color', C.panel);
    beat_t = cumsum(R.RR_clean / 1000); 
    
    fill_area(ax_rr, beat_t, R.RR_clean, min(R.RR_clean) - 10, C.ok, 0.10); 
    plot(ax_rr, beat_t, R.RR_clean, 'Color', C.ok, 'LineWidth', 1.3); 
    hold(ax_rr, 'on');
    
    yline(ax_rr, mean(R.RR_clean), '--', 'Color', C.warn, 'LineWidth', 1, ...
        'Label', 'Mean', 'LabelHorizontalAlignment', 'left', 'FontSize', 7); 
    style_ax(ax_rr, C);
    
    title(ax_rr, 'RR Tachogram  (ectopics removed)', ...
        'Color', C.ok, 'FontSize', 9, 'FontWeight', 'bold');
    xlabel(ax_rr, 'Time (s)', 'Color', C.sub, 'FontSize', 8); 
    ylabel(ax_rr, 'RR (ms)', 'Color', C.sub, 'FontSize', 8);

    % Bottom Row
    AX_BOT_H = T2MID - 2 * GAP; 
    AX_BOT_Y = GAP;

    % PPG
    ax_ppg = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([GAP AX_BOT_Y PW3 AX_BOT_H]), 'Color', C.panel);
    ppg_s = round(P.Fs * 20) + 1; 
    ppg_e = round(P.Fs * 24); 
    t_ppg = t(ppg_s:ppg_e);
    
    plot(ax_ppg, t_ppg, R.ppg_ir(ppg_s:ppg_e), 'Color', C.ppg_ir, ...
        'LineWidth', 1.5); 
    hold(ax_ppg, 'on');
    plot(ax_ppg, t_ppg, R.ppg_red(ppg_s:ppg_e), 'Color', C.ppg_red, ...
        'LineWidth', 1.5); 
    style_ax(ax_ppg, C);
    
    legend(ax_ppg, 'IR', 'Red', 'TextColor', C.txt, 'EdgeColor', 'none', ...
        'Color', 'none', 'FontSize', 8, 'Location', 'northeast');
    title(ax_ppg, sprintf('PPG Waveform  |  SQI: %.0f%%', R.SQI_ppg), ...
        'Color', C.hrv, 'FontSize', 9, 'FontWeight', 'bold'); 
    xlabel(ax_ppg, 'Time (s)', 'Color', C.sub, 'FontSize', 8);

    % Gauge
    ax_g = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', np([3*GAP+PW3 AX_BOT_Y PW3 AX_BOT_H]), ...
        'Color', C.panel, 'Visible', 'off');
    draw_hr_gauge(ax_g, R.HR_mean, C);

    % Metrics Table
    ax_mt_pos = np([5*GAP+2*PW3 AX_BOT_Y TW-5*GAP-2*PW3-GAP AX_BOT_H]);
    ax_mt = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', ax_mt_pos, 'Color', C.panel, 'Visible', 'off');
    hold(ax_mt, 'on'); 
    axis(ax_mt, 'off'); 
    xlim(ax_mt, [0 1]); 
    ylim(ax_mt, [0 1]);
    
    text(ax_mt, 0.5, 0.97, 'HRV METRICS TABLE', 'Color', C.txt, ...
        'FontSize', 9, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
        'FontName', 'Courier New');
        
    hrv_rows = {
        'Mean HR',   sprintf('%.1f BPM', R.HR_mean),        get_hr_color(R.HR_mean, P, C);
        'RMSSD',     sprintf('%.1f ms', R.RMSSD),            get_rmssd_color(R.RMSSD, C);
        'SDNN',      sprintf('%.1f ms', R.SDNN),             get_rmssd_color(R.SDNN, C);
        'pNN50',     sprintf('%.1f %%', R.pNN50),            C.ok;
        'LF/HF',     sprintf('%.2f', R.LF_HF),               get_lfhf_color(R.LF_HF, C);
        'SD1',       sprintf('%.1f ms', R.SD1),              C.spo2;
        'SD2',       sprintf('%.1f ms', R.SD2),              C.spo2;
        'HTI',       sprintf('%.1f', R.HTI),                 C.hrv;
        'DFA a1',    sprintf('%.3f', R.alpha1),              get_dfa_color(R.alpha1, C);
        'LF Power',  sprintf('%.2e s2/Hz', R.LF_p),          C.hr;
        'HF Power',  sprintf('%.2e s2/Hz', R.HF_p),          C.spo2;
        'Resp Rate', sprintf('%.0f br/min', R.RespRate),     C.resp;
        'ANS Class', classify_hrv(R.RMSSD, R.LF_HF),         C.hrv;
    };
    
    for k = 1:size(hrv_rows, 1)
        yp = 0.91 - (k - 1) * 0.068;
        text(ax_mt, 0.04, yp, sprintf('%-12s', hrv_rows{k, 1}), ...
            'Color', C.sub, 'FontSize', 10, 'FontName', 'Courier New');
        text(ax_mt, 0.54, yp, hrv_rows{k, 2}, 'Color', hrv_rows{k, 3}, ...
            'FontSize', 8.5, 'FontName', 'Courier New', 'FontWeight', 'bold');
    end
end

function build_tab3(tab, TH, TW, np, R, P, C, health_score, status_str, ...
    status_rgb, alerts, alert_sev)
    
    GAP   = 14; 
    LW3   = floor(TW * 0.36); 
    RW3   = TW - LW3 - 3 * GAP; 
    BAR_H = floor(TH * 0.50); 
    GAUGE_H = TH - BAR_H - 3 * GAP;

    % Bar Chart
    ax_sc_pos = np([GAP BAR_H+2*GAP LW3 GAUGE_H-GAP]);
    ax_sc = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', ax_sc_pos, 'Color', C.panel);
    score_labels = {'Heart Rate', 'HRV', 'SpO2', 'Temperature', ...
                    'Resp Rate', 'SQI'};
                    
    score_hr   = 100 - min(100, 2.5 * abs(R.HR_mean - 72)); 
    score_hrv  = min(100, R.RMSSD * 1.5); 
    score_spo2 = min(100, max(0, (R.SpO2_gl - 85) * 10)); 
    score_temp = 100 - min(100, 30 * abs(mean(R.temp_sm) - 36.8)); 
    score_resp = 100 - min(100, 5 * abs(R.RespRate - 16)); 
    score_sqi  = (R.SQI_ecg + R.SQI_ppg) / 2;
    
    score_vals2  = [score_hr, score_hrv, score_spo2, score_temp, ...
                    score_resp, score_sqi];
    score_colors = {C.hr, C.hrv, C.spo2, C.temp, C.resp, C.info};
    
    for k = 1:6
        bh2 = score_vals2(k) / 100; 
        patch(ax_sc, [k-0.38 k+0.38 k+0.38 k-0.38], [0 0 bh2 bh2], ...
            score_colors{k}, 'EdgeColor', 'none', 'FaceAlpha', 0.85); 
        hold(ax_sc, 'on');
        text(ax_sc, k, bh2 + 0.02, sprintf('%.0f', score_vals2(k)), ...
            'Color', score_colors{k}, 'FontSize', 8, ...
            'HorizontalAlignment', 'center');
    end
    
    yline(ax_sc, 0.80, '--', 'Color', C.ok, 'LineWidth', 1, ...
        'Label', '80', 'LabelHorizontalAlignment', 'right', 'FontSize', 8); 
    yline(ax_sc, 0.55, '--', 'Color', C.warn, 'LineWidth', 1, ...
        'Label', '55', 'LabelHorizontalAlignment', 'right', 'FontSize', 8);
        
    style_ax(ax_sc, C); 
    set(ax_sc, 'XTick', 1:6, 'XTickLabel', score_labels, ...
        'YTick', 0:0.25:1, 'YTickLabel', {'0', '25', '50', '75', '100'}); 
    xtickangle(ax_sc, 15); 
    ylim(ax_sc, [0 1.10]);
    
    title(ax_sc, 'Health Score Breakdown', 'Color', C.txt, ...
        'FontSize', 9.5, 'FontWeight', 'bold'); 
    ylabel(ax_sc, 'Score', 'Color', C.sub, 'FontSize', 8);

    % Arc Gauge
    ax_cg_pos = np([GAP GAP LW3 BAR_H]);
    ax_cg = axes('Parent', tab, 'Units', 'normalized', ...
        'Position', ax_cg_pos, 'Color', C.panel, 'Visible', 'off');
    draw_arc_gauge(ax_cg, health_score, 0, 100, '/100', ...
        'Composite Health Score', status_rgb, C);

    % Report Text
    report_txt = build_report(P, R, health_score, status_str, ...
        alerts, alert_sev);
    uitextarea(tab, 'Position', [LW3+2*GAP GAP RW3 TH-2*GAP], ...
        'Value', report_txt, 'Editable', 'off', ...
        'BackgroundColor', C.panel, 'FontColor', C.txt, ...
        'FontSize', 10, 'FontName', 'Courier New');
end

% -----------------------------------------------------------
%  Helper Functions (Plotting & Math)
% -----------------------------------------------------------
function draw_ecg_strip(ax, t, ecg, rl, ws, we, y_lo, y_hi, C)
    cla(ax); 
    mask = t >= ws & t <= we;
    
    for xt = ws:0.04:we
        line(ax, [xt xt], [y_lo y_hi], 'Color', [0.42 0.16 0.16], ...
            'LineWidth', 0.35); 
    end
    for yt = y_lo:0.1:y_hi
        line(ax, [ws we], [yt yt], 'Color', [0.42 0.16 0.16], ...
            'LineWidth', 0.35); 
    end
    for xt = ws:0.2:we
        line(ax, [xt xt], [y_lo y_hi], 'Color', [0.60 0.20 0.20], ...
            'LineWidth', 0.75); 
    end
    for yt = y_lo:0.5:y_hi
        line(ax, [ws we], [yt yt], 'Color', [0.60 0.20 0.20], ...
            'LineWidth', 0.75); 
    end
    
    hold(ax, 'on'); 
    plot(ax, t(mask), ecg(mask), 'Color', C.ecg, 'LineWidth', 1.3);
    
    rp_w = rl(t(rl) >= ws & t(rl) <= we); 
    scatter(ax, t(rp_w), ecg(rp_w), 55, 'r', 'filled', ...
        'MarkerFaceColor', [1 0.28 0.28]);
        
    xlim(ax, [ws we]); 
    ylim(ax, [y_lo y_hi]);
end

function style_ax(ax, C)
    set(ax, 'Color', [0.10 0.10 0.16], 'XColor', C.sub, 'YColor', C.sub, ...
        'GridColor', C.border, 'GridAlpha', 0.4, 'XGrid', 'on', ...
        'YGrid', 'on', 'FontSize', 9, 'TickDir', 'out', 'Box', 'off');
end

function fill_area(ax, x, y, y0, col, alpha)
    xf = [x, fliplr(x)]; 
    yf = [y, y0 * ones(1, length(x))]; 
    fill(ax, xf, yf, col, 'FaceAlpha', alpha, 'EdgeColor', 'none'); 
    hold(ax, 'on');
end

function draw_poincare_ellipse(ax, mx, my, SD1, SD2, col)
    theta = linspace(0, 2*pi, 300); 
    xe = mx + SD2 * cos(theta) * cos(pi/4) - SD1 * sin(theta) * sin(pi/4); 
    ye = my + SD2 * cos(theta) * sin(pi/4) + SD1 * sin(theta) * cos(pi/4);
    
    plot(ax, xe, ye, '--', 'Color', col, 'LineWidth', 1.5); 
    scatter(ax, mx, my, 60, 'r', 'filled');
end

function draw_hr_gauge(ax, hr, C)
    hold(ax, 'on'); 
    axis(ax, 'equal'); 
    axis(ax, 'off'); 
    set(ax, 'DataAspectRatio', [1 1 1]); 
    xlim(ax, [-1.3 1.3]); 
    ylim(ax, [-0.6 1.3]);
    
    zones = [
        40,  60, [0.25 0.55 1.0]; 
        60, 100, [0.20 0.85 0.35]; 
       100, 180, [1.00 0.30 0.30]
    ];
    
    for z = 1:3
        lo = zones(z, 1); 
        hi = zones(z, 2); 
        zc = zones(z, 3:5); 
        alo = pi - (lo - 40) / (180 - 40) * pi; 
        ahi = pi - (hi - 40) / (180 - 40) * pi; 
        ta = linspace(alo, ahi, 60); 
        fill(ax, [cos(ta)*1.0, cos(fliplr(ta))*0.75], ...
            [sin(ta)*1.0, sin(fliplr(ta))*0.75], zc, ...
            'EdgeColor', 'none', 'FaceAlpha', 0.88); 
    end
    
    for bpm = 40:20:180
        ang = pi - (bpm - 40) / (180 - 40) * pi; 
        line(ax, [0.75*cos(ang) 1.0*cos(ang)], ...
            [0.75*sin(ang) 1.0*sin(ang)], ...
            'Color', [0.8 0.8 0.8], 'LineWidth', 1.2); 
        text(ax, 1.12*cos(ang), 1.12*sin(ang), num2str(bpm), ...
            'Color', [0.7 0.7 0.7], 'FontSize', 6.5, ...
            'HorizontalAlignment', 'center'); 
    end
    
    hr_c = max(40, min(180, hr)); 
    ang_n = pi - (hr_c - 40) / (180 - 40) * pi; 
    line(ax, [0 0.90*cos(ang_n)], [0 0.90*sin(ang_n)], ...
        'Color', 'w', 'LineWidth', 2.5); 
    scatter(ax, 0, 0, 80, 'w', 'filled');
    
    text(ax, 0, -0.30, sprintf('%.0f', hr), 'Color', C.hr, ...
        'FontSize', 16, 'FontWeight', 'bold', ...
        'HorizontalAlignment', 'center'); 
    text(ax, 0, -0.46, 'BPM', 'Color', C.sub, 'FontSize', 8, ...
        'HorizontalAlignment', 'center'); 
    text(ax, 0, 1.22, 'Heart Rate Gauge', 'Color', C.hr, ...
        'FontSize', 9, 'FontWeight', 'bold', ...
        'HorizontalAlignment', 'center');
end

function draw_arc_gauge(ax, val, vmin, vmax, unit, label, col, C)
    hold(ax, 'on'); 
    axis(ax, 'equal'); 
    axis(ax, 'off'); 
    set(ax, 'DataAspectRatio', [1 1 1]); 
    xlim(ax, [-1.3 1.3]); 
    ylim(ax, [-1.3 1.3]);
    
    ts = pi * 0.75; 
    te = pi * 2.25; 
    t_bg = linspace(ts, te, 200); 
    r = 1.0; 
    w = 0.22;
    
    for k = 1:length(t_bg)-1
        ta = [t_bg(k), t_bg(k+1)]; 
        fill(ax, [(r-w)*cos(ta), r*cos(fliplr(ta))], ...
            [(r-w)*sin(ta), r*sin(fliplr(ta))], ...
            [0.18 0.18 0.28], 'EdgeColor', 'none'); 
    end
    
    frac = (val - vmin) / (vmax - vmin); 
    tf = ts + frac * (te - ts); 
    t_f = linspace(ts, tf, 200);
    
    for k = 1:length(t_f)-1
        ta = [t_f(k), t_f(k+1)]; 
        fill(ax, [(r-w)*cos(ta), r*cos(fliplr(ta))], ...
            [(r-w)*sin(ta), r*sin(fliplr(ta))], col, ...
            'EdgeColor', 'none', 'FaceAlpha', 0.9); 
    end
    
    text(ax, 0, 0.15, sprintf('%.0f', val), 'Color', col, ...
        'FontSize', 20, 'FontWeight', 'bold', ...
        'HorizontalAlignment', 'center'); 
    text(ax, 0, -0.15, unit, 'Color', C.sub, 'FontSize', 11, ...
        'HorizontalAlignment', 'center'); 
    text(ax, 0, -0.45, label, 'Color', col, 'FontSize', 10, ...
        'FontWeight', 'bold', 'HorizontalAlignment', 'center'); 
    text(ax, -0.95, -0.90, num2str(vmin), 'Color', C.sub, ...
        'FontSize', 7, 'HorizontalAlignment', 'center'); 
    text(ax, 0.95, -0.90, num2str(vmax), 'Color', C.sub, ...
        'FontSize', 7, 'HorizontalAlignment', 'center');
end

function a1 = compute_dfa(RR, n_min, n_max)
    RR_z = RR - mean(RR); 
    y = cumsum(RR_z); 
    n_range = n_min:2:n_max; 
    F = zeros(1, length(n_range));
    
    for i = 1:length(n_range)
        n = n_range(i); 
        nb = floor(length(y) / n); 
        if nb < 2
            F(i) = NaN; 
            continue; 
        end
        seg = reshape(y(1:nb*n), n, nb); 
        x_ = (1:n)'; 
        det_rms = zeros(1, nb);
        for j = 1:nb
            c = polyfit(x_, seg(:, j), 1); 
            trend = polyval(c, x_); 
            det_rms(j) = sqrt(mean((seg(:, j) - trend).^2)); 
        end
        F(i) = mean(det_rms);
    end
    
    valid = ~isnan(F) & F > 0; 
    if sum(valid) < 2
        a1 = 1.0; 
        return; 
    end
    p = polyfit(log(n_range(valid)), log(F(valid)), 1); 
    a1 = p(1);
end

function r = build_report(P, R, health_score, status_str, alerts, alert_sev)
    ts = char(datetime('now', 'Format', 'dd-MMM-yyyy HH:mm:ss')); 
    hdr_line = repmat('═', 1, 54); 
    sep_line = repmat('─', 1, 54);
    
    lines = {
        hdr_line; 
        '  HUMAN HEALTH MONITORING SYSTEM'; 
        sprintf('  Generated: %s', ts); 
        hdr_line; 
        '';
        '  PATIENT INFORMATION'; 
        sep_line; 
        sprintf('  ID          : %s', P.pat.id); 
        sprintf('  Name        : %s', P.pat.name); 
        sprintf('  Age         : %d years', P.pat.age); 
        sprintf('  Sex         : %s', P.pat.sex); 
        sprintf('  Recording   : %d seconds', P.dur); 
        '';
        '  VITAL SIGNS SUMMARY'; 
        sep_line; 
        sprintf('  Heart Rate  : %.1f BPM  (SD=%.1f)', R.HR_mean, R.HR_std); 
        sprintf('  SpO2        : %.1f %%  (±%.1f, 95%% CI)', R.SpO2_gl, R.SpO2_std); 
        sprintf('  Temperature : %.2f °C  (peak %.2f °C)', ...
            mean(R.temp_sm), max(R.temp_sm)); 
        sprintf('  Resp Rate   : %.0f breaths/min', R.RespRate); 
        '';
        '  HRV — TIME DOMAIN'; 
        sep_line; 
        sprintf('  RMSSD       : %.1f ms  [Normal > 40]', R.RMSSD); 
        sprintf('  SDNN        : %.1f ms  [Normal > 50]', R.SDNN); 
        sprintf('  pNN50       : %.1f %%  [Normal > 20]', R.pNN50); 
        sprintf('  SD1         : %.1f ms', R.SD1); 
        sprintf('  SD2         : %.1f ms', R.SD2); 
        sprintf('  HTI         : %.1f', R.HTI); 
        sprintf('  DFA α1      : %.3f  [Normal 1.0-1.5]', R.alpha1); 
        '';
        '  HRV — FREQUENCY DOMAIN'; 
        sep_line; 
        sprintf('  LF Power    : %.3e s²/Hz', R.LF_p); 
        sprintf('  HF Power    : %.3e s²/Hz', R.HF_p); 
        sprintf('  LF/HF Ratio : %.2f  [Normal 1.0-2.0]', R.LF_HF); 
        '';
        '  SIGNAL QUALITY'; 
        sep_line; 
        sprintf('  ECG SQI     : %.1f %%', R.SQI_ecg); 
        sprintf('  PPG SQI     : %.1f %%', R.SQI_ppg); 
        sprintf('  PVCs        : %d detected', R.n_pvc); 
        '';
        sprintf('  COMPOSITE HEALTH SCORE : %d / 100  [%s]', ...
            health_score, status_str); 
        ''; 
        '  ALERTS & CLINICAL FLAGS'; 
        sep_line;
    };
    
    for k = 1:length(alerts)
        sev = alert_sev{k}; 
        if strcmp(sev, 'crit')
            pfx = '[CRITICAL] '; 
        elseif strcmp(sev, 'warn')
            pfx = '[WARNING]  '; 
        elseif strcmp(sev, 'ok')
            pfx = '[OK]       '; 
        else
            pfx = '[INFO]     '; 
        end
        lines{end+1} = ['  ' pfx alerts{k}]; %#ok<AGROW>
    end
    
    lines{end+1} = ''; 
    lines{end+1} = '  ANS INTERPRETATION'; 
    lines{end+1} = sep_line; 
    lines{end+1} = ['  ' classify_hrv(R.RMSSD, R.LF_HF)]; 
    lines{end+1} = ''; 
    lines{end+1} = hdr_line; 
    lines{end+1} = '  END OF REPORT — Health Monitoring System'; 
    lines{end+1} = hdr_line;
    
    r = lines;
end

function s = arrow_str(delta, threshold)
    if delta > threshold
        s = '↑'; 
    elseif delta < -threshold
        s = '↓'; 
    else
        s = '→'; 
    end
end

function s = classify_hrv(rmssd, lf_hf)
    if rmssd > 50 && lf_hf >= 0.5 && lf_hf <= 2.5
        s = 'Balanced Autonomic Nervous System (Healthy)'; 
    elseif rmssd > 30
        s = 'Moderate Autonomic Activity / Mild Stress'; 
    else
        s = 'Reduced HRV — High Stress or Fatigue Likely'; 
    end
end

function c = get_hr_color(val, P, C)
    if val < P.HR_LOW || val > P.HR_HIGH
        c = C.warn; 
    else
        c = C.ok; 
    end
end

function c = get_rmssd_color(val, C)
    if val >= 40
        c = C.ok; 
    elseif val >= 20
        c = C.warn; 
    else
        c = C.crit; 
    end
end

function c = get_lfhf_color(val, C)
    if val >= 0.5 && val <= 2.5
        c = C.ok; 
    elseif val < 4
        c = C.warn; 
    else
        c = C.crit; 
    end
end

function c = get_dfa_color(a1, C)
    if a1 >= 1.0 && a1 <= 1.5
        c = C.ok; 
    elseif a1 >= 0.75
        c = C.warn; 
    else
        c = C.crit; 
    end
end
