%% Analisi di Regressione Lineare (OLS) e Diagnostica
% Ogni foglio del file Excel è trattato come un unico esperimento già separato.
% Stima y = b0 + b1*x con fitlm (+ IC 95% e R^2) e salva la figura diagnostica 2x2:
% scatter + retta OLS, residui in ordine di raccolta, residui vs stimati,
% Q-Q plot con bande di confidenza puntuali al livello (1 - livelloAlpha).

clear; clc; close all;

%% 1. Parametri configurabili
fileExcel        = 'HomeWork_Regression.xlsx';  % Aggiorna nome o estensione (.xlsx) se serve
livelloAlpha     = 0.05;         % 0.05 -> IC al 95% (usato sia per OLS sia per bande Q-Q)
mostraBandeQQ    = true;         % Aggiunge le bande di confidenza puntuali al Q-Q plot
salvaCSV         = true;         % Esporta risultati_regressione_ols.csv

% Opzioni grafici e salvataggio
salvaImmagini    = true;
mostraFinestre   = false;        % Metti true per visualizzare le figure a schermo
cartellaGrafici  = 'grafici_regressione';
formatoImmagine  = 'png';        % 'png', 'jpg' oppure 'pdf'
risoluzioneDPI   = 200;

% Colori
colorePunti      = [0.00 0.45 0.74];
coloreRetta      = [0.85 0.33 0.10];

%% 2. Verifica file, cartelle ed elenco fogli
if ~isfile(fileExcel)
    error('File "%s" non trovato nella cartella corrente (%s).', fileExcel, pwd);
end

if salvaImmagini && ~isfolder(cartellaGrafici)
    mkdir(cartellaGrafici);
end

sanitizzaNome = @(s) regexprep(regexprep(strtrim(char(s)), '[^a-zA-Z0-9_-]+', '_'), '^_+|_+$', '');

% Legge automaticamente tutti i fogli (inclusi quelli creati a mano)
fogli = sheetnames(fileExcel);
% In alternativa, specifica manualmente i nomi:
% fogli = {'EXP1_a','EXP1_b','EXP2','os1','os2','os3','VMres1','VMres2','VMres3'};

nomiColOLS = { ...
    'Foglio', 'Predittore', 'Variabile', 'N_Validi', ...
    'Intercetta_b0', 'Pendenza_b1', 'IC95_b1_Low', 'IC95_b1_High', ...
    'IC_Contiene_Zero', 'pValue_b1', 'R2', 'R2_Adj', 'RMSE', 'Esito_Preliminare_OLS'};

righeOLS = {};

%% 3. Elaborazione foglio per foglio
for f = 1:numel(fogli)
    nomeFoglio       = char(fogli(f));
    nomeFoglioSicuro = sanitizzaNome(nomeFoglio);
    T = readtable(fileExcel, 'Sheet', nomeFoglio, 'VariableNamingRule', 'preserve');
    nomiVar = T.Properties.VariableNames;

    if isempty(nomiVar)
        warning('Foglio "%s" vuoto. Saltato.', nomeFoglio);
        continue;
    end

    % Individua la colonna predittore (observation, TIME (s), T (s))
    idxPred  = trovaColonnaPredittore(nomeFoglio, nomiVar);
    nomePred = nomiVar{idxPred};
    xAll     = estraiVettoreNumerico(T.(nomePred));

    % Rapido controllo passivo (non spezza i dati)
    xFin = xAll(isfinite(xAll));
    if numel(xFin) >= 2
        if any(diff(xFin) < 0)
            warning('Foglio "%s": "%s" contiene %d salti decrescenti.', ...
                nomeFoglio, nomePred, sum(diff(xFin) < 0));
        end
        if any(diff(xFin) == 0)
            fprintf('Nota - Foglio "%s": "%s" ha %d valori consecutivi uguali.\n', ...
                nomeFoglio, nomePred, sum(diff(xFin) == 0));
        end
    end

    % Regressione su tutte le altre colonne
    for c = 1:numel(nomiVar)
        if c == idxPred
            continue;
        end
        nomeY = nomiVar{c};
        yAll  = estraiVettoreNumerico(T.(nomeY));

        % Mantiene solo le coppie (x, y) finite nell'ordine di raccolta
        maskCoppia = isfinite(xAll) & isfinite(yAll);
        xObs = xAll(maskCoppia);
        yObs = yAll(maskCoppia);
        nObs = numel(xObs);

        % Casi degeneri non stimabili
        if nObs < 3
            righeOLS{end+1} = table( ... %#ok<SAGROW>
                string(nomeFoglio), string(nomePred), string(nomeY), nObs, ...
                NaN, NaN, NaN, NaN, true, NaN, NaN, NaN, NaN, ...
                "Non stimabile (< 3 osservazioni)", 'VariableNames', nomiColOLS);
            continue;
        end
        if numel(unique(xObs)) < 2
            righeOLS{end+1} = table( ... %#ok<SAGROW>
                string(nomeFoglio), string(nomePred), string(nomeY), nObs, ...
                NaN, NaN, NaN, NaN, true, NaN, NaN, NaN, NaN, ...
                "Non stimabile (predittore costante)", 'VariableNames', nomiColOLS);
            continue;
        end
        if numel(unique(yObs)) < 2
            righeOLS{end+1} = table( ... %#ok<SAGROW>
                string(nomeFoglio), string(nomePred), string(nomeY), nObs, ...
                yObs(1), 0, NaN, NaN, true, NaN, NaN, NaN, 0, ...
                "Variabile costante (nessun trend)", 'VariableNames', nomiColOLS);
            continue;
        end

        % Stima OLS tramite fitlm
        mdl      = fitlm(xObs, yObs);
        b0       = mdl.Coefficients.Estimate(1);
        b1       = mdl.Coefficients.Estimate(2);
        pVal_b1  = mdl.Coefficients.pValue(2);
        ci       = coefCI(mdl, livelloAlpha);
        ciLow    = ci(2, 1);
        ciHigh   = ci(2, 2);
        contZero = (ciLow <= 0) && (ciHigh >= 0);
        r2       = mdl.Rsquared.Ordinary;
        r2Adj    = mdl.Rsquared.Adjusted;
        rmse     = mdl.RMSE;

        residui  = mdl.Residuals.Raw;
        yStimati = mdl.Fitted;

        if contZero
            esito = "Non significativo (IC contiene 0)";
        elseif b1 > 0
            esito = "Trend + (verificare residui)";
        else
            esito = "Trend - (verificare residui)";
        end

        righeOLS{end+1} = table( ... %#ok<SAGROW>
            string(nomeFoglio), string(nomePred), string(nomeY), nObs, ...
            b0, b1, ciLow, ciHigh, contZero, pVal_b1, r2, r2Adj, rmse, esito, ...
            'VariableNames', nomiColOLS);

        % Figura diagnostica 2x2
        if mostraFinestre || salvaImmagini
            visFlag = 'off';
            if mostraFinestre
                visFlag = 'on';
            end
            fig = figure('Color', 'w', 'Visible', visFlag, ...
                'Units', 'pixels', 'Position', [80 80 1150 760], ...
                'Name', sprintf('%s - %s', nomeFoglio, nomeY));
            tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

            % (1) Scatter plot + retta OLS + banda IC 95%
            nexttile;
            plot(xObs, yObs, '.', 'Color', colorePunti, 'MarkerSize', 8, ...
                'DisplayName', 'Osservazioni');
            hold on;
            xGrid = linspace(min(xObs), max(xObs), 200)';
            [yGrid, yGridCI] = predict(mdl, xGrid, 'Alpha', livelloAlpha);
            if all(isfinite(yGridCI(:)))
                fill([xGrid; flipud(xGrid)], [yGridCI(:,1); flipud(yGridCI(:,2))], ...
                    coloreRetta, 'FaceAlpha', 0.15, 'EdgeColor', 'none', ...
                    'DisplayName', sprintf('IC %d%%', round(100*(1 - livelloAlpha))));
            end
            plot(xGrid, yGrid, '-', 'Color', coloreRetta, 'LineWidth', 1.8, ...
                'DisplayName', 'Retta OLS');
            hold off;
            grid on;
            xlabel(nomePred, 'Interpreter', 'none');
            ylabel(nomeY, 'Interpreter', 'none');
            title(sprintf('y = %.3g + (%.3g)·x  |  R² = %.3f', b0, b1, r2));
            legend('show', 'Location', 'best');

            % (2) Residui in ordine di raccolta
            nexttile;
            plot(1:numel(residui), residui, 'o', 'MarkerSize', 4, 'Color', colorePunti);
            hold on;
            yline(0, '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.1);
            hold off;
            grid on;
            xlabel('Ordine di raccolta');
            ylabel('Residuo');
            title('Residui in ordine di raccolta');

            % (3) Residui rispetto ai valori stimati
            nexttile;
            plot(yStimati, residui, 'o', 'MarkerSize', 4, 'Color', colorePunti);
            hold on;
            yline(0, '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.1);
            hold off;
            grid on;
            xlabel('Valore stimato (ŷ)');
            ylabel('Residuo');
            title('Residui vs valori stimati (linearità/omosched.)');

            % (4) Q-Q plot dei residui + bande di confidenza puntuali
            nexttile;
            if std(residui) > 0 && numel(residui) >= 3
                hQQ = qqplot(residui);
                titoloQQ = 'Q-Q plot dei residui';

                if mostraBandeQQ
                    [zOrd, idxOrd] = sort(hQQ(1).XData(:));
                    yOrd = hQQ(1).YData(:);
                    yOrd = yOrd(idxOrd);
                    maskFin = isfinite(zOrd) & isfinite(yOrd);
                    zOrd = zOrd(maskFin);
                    yOrd = yOrd(maskFin);
                    nRes = numel(yOrd);

                    % Retta robusta passante per Q1 e Q3 (stessa convenzione di qqplot)
                    qY = prctile(yOrd, [25 75]);
                    qZ = norminv([0.25 0.75]);
                    sHat = (qY(2) - qY(1))/(qZ(2) - qZ(1));

                    if nRes >= 3 && isfinite(sHat) && sHat > 0
                        aHat = qY(1) - sHat*qZ(1);
                        yRef = aHat + sHat*zOrd;

                        % Errore standard asintotico delle statistiche d'ordine normali
                        pOrd = min(max(normcdf(zOrd), eps), 1 - eps);
                        pdfOrd = normpdf(zOrd);
                        zCrit = norminv(1 - livelloAlpha/2);
                        seOrd = (sHat./pdfOrd).*sqrt(pOrd.*(1 - pOrd)/nRes);
                        yLow = yRef - zCrit*seOrd;
                        yHigh = yRef + zCrit*seOrd;

                        if all(isfinite(yLow)) && all(isfinite(yHigh))
                            hold on;
                            hBand = fill([zOrd; flipud(zOrd)], [yLow; flipud(yHigh)], ...
                                coloreRetta, 'FaceAlpha', 0.15, 'EdgeColor', 'none');
                            uistack(hBand, 'bottom');
                            hold off;

                            nFuori = sum(yOrd < yLow | yOrd > yHigh);
                            pctIC = round(100*(1 - livelloAlpha));
                            titoloQQ = sprintf('Q-Q plot residui | IC %d%%', ...
                                pctIC, nFuori, nRes, 100*nFuori/nRes);
                            legend([hQQ(1), hQQ(2), hBand], ...
                                {'Residui', 'Retta Q1-Q3', sprintf('Banda IC %d%% (puntuale)', pctIC)}, ...
                                'Location', 'best');
                        end
                    else
                        titoloQQ = 'Q-Q plot residui (banda non applicabile: IQR=0)';
                    end
                end

                grid on;
                title(titoloQQ);
                xlabel('Quantili teorici (Normale)');
                ylabel('Quantili dei residui');
            else
                axis off;
                text(0.5, 0.5, 'Residui nulli (fit esatto): Q-Q plot non applicabile', ...
                    'HorizontalAlignment', 'center');
            end

            titoloSup = { ...
                sprintf('Foglio: %s  |  %s vs %s', nomeFoglio, nomeY, nomePred), ...
                sprintf('b₁ = %.3g   |   IC %.0f%% = [%.3g, %.3g]   |   p = %.3g   |   %s', ...
                    b1, 100*(1 - livelloAlpha), ciLow, ciHigh, pVal_b1, char(esito))};
            title(tl, titoloSup, 'Interpreter', 'none', 'FontWeight', 'bold');

            if salvaImmagini
                nomeFile = sprintf('ols_%s_%02d_%s.%s', ...
                    nomeFoglioSicuro, c, sanitizzaNome(nomeY), formatoImmagine);
                percorso = fullfile(cartellaGrafici, nomeFile);
                drawnow;
                if strcmpi(formatoImmagine, 'pdf')
                    exportgraphics(fig, percorso, 'ContentType', 'vector');
                else
                    exportgraphics(fig, percorso, 'Resolution', risoluzioneDPI);
                end
            end

            if ~mostraFinestre
                close(fig);
            end
        end
    end
end

%% 4. Riepilogo a console ed esportazione CSV
if isempty(righeOLS)
    warning('Nessuna variabile stimata.');
    return;
end

tabOLS = vertcat(righeOLS{:});
disp('=== RIEPILOGO REGRESSIONI LINEARI (OLS) ===');
disp(tabOLS);

if salvaCSV
    writetable(tabOLS, 'risultati_regressione_ols.csv');
    fprintf('Tabella esportata in: risultati_regressione_ols.csv\n');
end
if salvaImmagini
    fprintf('Grafici diagnostici salvati nella cartella: %s\n', cartellaGrafici);
end

%% ==================== Funzioni locali ====================
function idxPred = trovaColonnaPredittore(nomeFoglio, nomiVar)
    s = lower(strtrim(nomeFoglio));
    idxPred = [];

    for k = 1:numel(nomiVar)
        v = lower(strtrim(nomiVar{k}));
        if startsWith(s, 'exp') && (contains(v, 'observation') || strcmp(v, 'obs'))
            idxPred = k; break;
        elseif startsWith(s, 'os') && contains(v, 'time')
            idxPred = k; break;
        elseif startsWith(s, 'vmres') && ~isempty(regexp(v, '^t(\s*\(.*\))?$', 'once'))
            idxPred = k; break;
        end
    end

    % Ricerca di riserva per nome colonna (utile se i fogli sono stati rinominati)
    if isempty(idxPred)
        for k = 1:numel(nomiVar)
            v = lower(strtrim(nomiVar{k}));
            if contains(v, 'observation') || contains(v, 'time') || ...
               ~isempty(regexp(v, '^t(\s*\(.*\))?$', 'once'))
                idxPred = k; break;
            end
        end
    end

    if isempty(idxPred)
        idxPred = 1;
        warning('Foglio "%s": predittore non riconosciuto, usata la colonna 1 ("%s").', ...
            nomeFoglio, nomiVar{1});
    end
end

function x = estraiVettoreNumerico(colRaw)
    if isnumeric(colRaw) || islogical(colRaw)
        x = double(colRaw);
    elseif iscell(colRaw)
        x = nan(size(colRaw));
        for i = 1:numel(colRaw)
            val = colRaw{i};
            if isnumeric(val) && isscalar(val)
                x(i) = double(val);
            elseif ischar(val) || (isstring(val) && isscalar(val))
                x(i) = str2double(strrep(string(val), ',', '.'));
            end
        end
    elseif isstring(colRaw) || iscategorical(colRaw)
        x = str2double(strrep(string(colRaw), ',', '.'));
    else
        x = NaN(numel(colRaw), 1);
    end
    x = x(:);
end