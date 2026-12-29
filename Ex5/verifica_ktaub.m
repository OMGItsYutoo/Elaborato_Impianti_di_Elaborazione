%% Verifica della tabella con ktaub.m
% Per ogni variabile di ogni foglio chiama ktaub (Mann-Kendall + pendenza di
% Sen con IC 95%), stampa i risultati e li salva in risultati_ktaub.csv.
% ktaub.m deve trovarsi nella stessa cartella di questo script.

clear; clc;

%% Parametri
fileExcel = 'homework_regression.xlsx';
fileCSV   = 'risultati_ktaub.csv';
alpha     = 0.05;                     % IC al 95%

fogli = cellstr(sheetnames(fileExcel));
% ktaub crea matrici n x n: con i fogli VMres (oltre 9000 righe) puo' servire
% parecchia RAM (indicativamente 8 GB). Per provare solo alcuni fogli:
% fogli = {'EXP1_3'};

%% Calcolo
righe = {};
fprintf('%-8s %-24s %6s %9s %9s   %s\n', ...
    'Foglio', 'Variabile', 'n', 'tau', 'p-value', 'Sen [IC 95%]');

for f = 1:numel(fogli)
    foglio = fogli{f};
    T = readtable(fileExcel, 'Sheet', foglio, 'VariableNamingRule', 'preserve');
    nomi = T.Properties.VariableNames;
    x = inNumeri(T.(nomi{1}));        % prima colonna = observation / TIME / T

    for c = 2:numel(nomi)
        y = inNumeri(T.(nomi{c}));
        ok = isfinite(x) & isfinite(y);
        datain = [x(ok), y(ok)];      % ktaub vuole una matrice N x 2: [tempo, valore]

        try
            % ---------------- chiamata a ktaub ----------------
            [taub, tau, h, sig, Z, S, sigma, sen, n, senplot, CIlower, CIupper] = ...
                ktaub(datain, alpha, 0); %#ok<ASGLU>
            % --------------------------------------------------
        catch err
            fprintf('%-8s %-24s NON CALCOLATO: %s\n', foglio, nomi{c}, err.message);
            continue;
        end

        fprintf('%-8s %-24s %6d %9.4f %9.4f   %.4g [%.4g; %.4g]\n', ...
            foglio, nomi{c}, n, tau, sig, sen, CIlower, CIupper);

        righe(end+1, :) = {foglio, nomi{c}, n, S, Z, tau, taub, sig, ...
            sen, CIlower, CIupper}; %#ok<SAGROW>
    end
end

%% Esportazione
if isempty(righe)
    error('Nessuna variabile calcolata.');
end
tab = cell2table(righe, 'VariableNames', {'Foglio', 'Variabile', 'N', 'S', 'Z', ...
    'Tau', 'TauB', 'pValue', 'Sen', 'IC95_Low', 'IC95_High'});
writetable(tab, fileCSV);
fprintf('\nRisultati salvati in %s\n', fileCSV);

%% Funzione locale
function v = inNumeri(col)
    % Converte una colonna in double (i valori non numerici diventano NaN)
    if isnumeric(col)
        v = double(col);
    else
        v = str2double(strrep(string(col), ',', '.'));
    end
    v = v(:);
end
