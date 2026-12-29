%% Valutazione di continuità delle variabili - HomeWork_Regression.xls
% Genera e salva i grafici di TUTTE le variabili numeriche (una figura
% riepilogativa per foglio, più salvataggio opzionale dei singoli grafici).

clear; clc; close all;

%% 1. Parametri configurabili
fileExcel         = 'HomeWork_Regression.xls';
salvaCSV          = true;       % Esporta il riepilogo in valutazione_continuita.csv

% Opzioni grafici e salvataggio
salvaImmagini     = true;       % Salva i grafici su disco
mostraFinestre    = true;       % Metti false per salvare senza aprire finestre
salvaAncheSingole = false;      % Metti true per salvare anche 1 immagine per variabile
cartellaGrafici   = 'grafici_continuita';
formatoImmagine   = 'png';      % 'png', 'jpg' oppure 'pdf'
risoluzioneDPI    = 200;        % Usata per formati raster ('png', 'jpg')

% Soglie euristiche di classificazione (modificabili)
sogliaPochiValori = 10;         % <= 10 valori distinti: non continua
sogliaGradini     = 30;         % <= 30 valori distinti: pochi gradini / da verificare
sogliaRapportoPct = 5.0;        % < 5% valori unici sul totale: bassa cardinalità relativa
tolInteri         = 1e-9;       % Tolleranza numerica per il controllo dei valori interi

% Colori plot
coloreContinua = [0.00 0.45 0.74];   % Blu
coloreCritica  = [0.85 0.33 0.10];   % Arancione

%% 2. Verifica file, cartelle ed elenco fogli
if ~isfile(fileExcel)
    error('File "%s" non trovato nella cartella corrente (%s).', fileExcel, pwd);
end

if salvaImmagini && ~isfolder(cartellaGrafici)
    mkdir(cartellaGrafici);
end
if salvaImmagini && salvaAncheSingole && ~isfolder(fullfile(cartellaGrafici, 'singole'))
    mkdir(fullfile(cartellaGrafici, 'singole'));
end

% Funzione per rendere sicuri i nomi file (rimuove spazi, parentesi, "/")
sanitizzaNome = @(s) regexprep(regexprep(strtrim(char(s)), '[^a-zA-Z0-9_-]+', '_'), '^_+|_+$', '');

% Legge automaticamente tutti i fogli presenti nel file Excel
fogli = sheetnames(fileExcel);
% In alternativa, puoi specificarli manualmente:
% fogli = {'EXP1','EXP2','os1','os2','os3','VMres1','VMres2','VMres3'};

nomiColTabella = { ...
    'Foglio', 'Variabile', 'N_Validi', 'N_NaN', 'N_Unici', ...
    'Rapporto_Pct', 'Pct_Ripetuti_Consec', 'Solo_Interi', ...
    'Passo_Min', 'Valori_Se_Pochi', 'Classificazione'};

righe = {};

%% 3. Scansione di tutti i fogli e di tutte le colonne
for f = 1:numel(fogli)
    nomeFoglio       = char(fogli(f));
    nomeFoglioSicuro = sanitizzaNome(nomeFoglio);
    T = readtable(fileExcel, 'Sheet', nomeFoglio, 'VariableNamingRule', 'preserve');
    nomiVar = T.Properties.VariableNames;

    serieTutte     = {};
    titoliTutte    = {};
    isCriticaSerie = [];

    for c = 1:numel(nomiVar)
        nomeCol = nomiVar{c};
        colRaw  = T.(nomeCol);

        % Estrazione robusta in vettore numerico double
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
            x = NaN(height(T), 1);
        end

        % Esclusione di NaN e Inf (tenendo traccia dei mancanti)
        x = x(:);
        maskValid = ~isnan(x) & ~isinf(x);
        xValid    = x(maskValid);
        nValid    = numel(xValid);
        nNaN      = sum(~maskValid);

        if nValid == 0
            righe{end+1} = table( ... %#ok<SAGROW>
                string(nomeFoglio), string(nomeCol), 0, nNaN, 0, ...
                NaN, NaN, false, NaN, "-", "Non numerica / vuota", ...
                'VariableNames', nomiColTabella);
            continue;
        end

        % Metriche di cardinalità e struttura a gradini
        valUnici    = unique(xValid);             % ordinato crescente
        nUnici      = numel(valUnici);
        rapportoPct = 100 * nUnici / nValid;
        soloInteri  = all(abs(xValid - round(xValid)) < tolInteri);

        if nUnici >= 2
            passoMin = min(diff(valUnici));
        else
            passoMin = NaN;
        end

        if nValid >= 2
            pctRipetuti = 100 * sum(diff(xValid) == 0) / (nValid - 1);
        else
            pctRipetuti = NaN;
        end

        % Elenco esplicito dei valori distinti quando sono pochi
        if nUnici <= sogliaPochiValori
            strValori = "[" + strjoin(string(valUnici(:)'), ", ") + "]";
        else
            strValori = "-";
        end

        % Classificazione euristica
        if nUnici <= 1
            classe = "Costante";
        elseif nUnici <= sogliaPochiValori
            classe = "Discreta (pochi valori)";
        elseif nUnici <= sogliaGradini || rapportoPct < sogliaRapportoPct
            if soloInteri
                classe = "Discreta / a gradini";
            else
                classe = "Quasi-discreta / ripetuta (verificare)";
            end
        elseif soloInteri
            classe = "Quasi-continua (interi, alta card.)";
        else
            classe = "Continua";
        end

        isCritica = (classe ~= "Continua" && ...
                     classe ~= "Quasi-continua (interi, alta card.)");

        righe{end+1} = table( ... %#ok<SAGROW>
            string(nomeFoglio), string(nomeCol), nValid, nNaN, nUnici, ...
            round(rapportoPct, 2), round(pctRipetuti, 2), soloInteri, ...
            passoMin, strValori, classe, ...
            'VariableNames', nomiColTabella);

        % Accoda TUTTE le variabili numeriche al grafico del foglio
        serieTutte{end+1}     = xValid; %#ok<SAGROW>
        titoliTutte{end+1}    = {nomeCol, ... %#ok<SAGROW>
            sprintf('Unici: %d / %d (%.1f%%) - %s', nUnici, nValid, rapportoPct, char(classe))};
        isCriticaSerie(end+1) = isCritica; %#ok<SAGROW>

        % Salvataggio opzionale del grafico singolo (in background, senza aprire finestre)
        if salvaImmagini && salvaAncheSingole
            colore = coloreContinua;
            if isCritica
                colore = coloreCritica;
            end
            figS = figure('Visible', 'off', 'Color', 'w', ...
                'Units', 'pixels', 'Position', [100 100 800 450]);
            plot(xValid, '.-', 'MarkerSize', 7, 'Color', colore);
            grid on;
            title({sprintf('Foglio: %s  |  %s', nomeFoglio, nomeCol), ...
                sprintf('Unici: %d / %d (%.1f%%) - %s', nUnici, nValid, rapportoPct, char(classe))}, ...
                'Interpreter', 'none');
            xlabel('Indice campione valido');
            ylabel('Valore');

            nomeFileS = sprintf('%s__%02d_%s.%s', ...
                nomeFoglioSicuro, c, sanitizzaNome(nomeCol), formatoImmagine);
            percorsoS = fullfile(cartellaGrafici, 'singole', nomeFileS);
            drawnow;
            if strcmpi(formatoImmagine, 'pdf')
                exportgraphics(figS, percorsoS, 'ContentType', 'vector');
            else
                exportgraphics(figS, percorsoS, 'Resolution', risoluzioneDPI);
            end
            close(figS);
        end
    end

    % Figura riepilogativa per foglio con TUTTE le variabili numeriche
    if ~isempty(serieTutte) && (mostraFinestre || salvaImmagini)
        nPlot = numel(serieTutte);
        if nPlot <= 3
            nRow = 1;
            nCol = nPlot;
        else
            nCol = ceil(sqrt(nPlot));
            nRow = ceil(nPlot / nCol);
        end

        larghezza = max(700, 480 * nCol);
        altezza   = max(420, 340 * nRow);
        visFlag   = 'off';
        if mostraFinestre
            visFlag = 'on';
        end

        fig = figure('Name', ['Continuità - ' nomeFoglio], ...
            'Color', 'w', 'Visible', visFlag, ...
            'Units', 'pixels', 'Position', [60 60 larghezza altezza]);
        t = tiledlayout(nRow, nCol, 'TileSpacing', 'compact', 'Padding', 'compact');

        for k = 1:nPlot
            nexttile;
            colore = coloreContinua;
            if isCriticaSerie(k)
                colore = coloreCritica;
            end
            plot(serieTutte{k}, '.-', 'MarkerSize', 7, 'Color', colore);
            grid on;
            title(titoliTutte{k}, 'Interpreter', 'none', 'FontSize', 9);
            xlabel('Indice campione valido');
            ylabel('Valore');
        end

        title(t, {['Foglio: ' nomeFoglio ' - Tutte le variabili'], ...
            'Blu: continua / quasi-continua   |   Arancione: discreta / da verificare'}, ...
            'Interpreter', 'none', 'FontWeight', 'bold');

        if salvaImmagini
            nomeFile = sprintf('continuita_%s.%s', nomeFoglioSicuro, formatoImmagine);
            percorso = fullfile(cartellaGrafici, nomeFile);
            drawnow;
            if strcmpi(formatoImmagine, 'pdf')
                exportgraphics(fig, percorso, 'ContentType', 'vector');
            else
                exportgraphics(fig, percorso, 'Resolution', risoluzioneDPI);
            end
            fprintf('Salvato: %s\n', percorso);
        end

        if ~mostraFinestre
            close(fig);
        end
    end
end

%% 4. Riepilogo a console ed esportazione
if isempty(righe)
    warning('Nessuna colonna trovata nel file Excel.');
    return;
end

risultati = vertcat(righe{:});
disp('=== RIEPILOGO COMPLETO CONTINUITÀ ===');
disp(risultati);

idxCritiche = risultati.Classificazione ~= "Continua" & ...
              risultati.Classificazione ~= "Quasi-continua (interi, alta card.)";
if any(idxCritiche)
    disp('=== VARIABILI NON CONTINUE / DA VERIFICARE ===');
    disp(risultati(idxCritiche, {'Foglio', 'Variabile', 'N_Validi', 'N_Unici', ...
        'Rapporto_Pct', 'Pct_Ripetuti_Consec', 'Valori_Se_Pochi', 'Classificazione'}));
else
    fprintf('Tutte le variabili risultano continue o quasi-continue con le soglie correnti.\n');
end

if salvaCSV
    nomeCSV = 'valutazione_continuita.csv';
    writetable(risultati, nomeCSV);
    fprintf('Tabella esportata in: %s\n', nomeCSV);
end