clear; clc; close all;

% =========================
% CONFIGURACION DEL PUERTO
% =========================
puerto = "COM7";     % Cambia esto segun tu PC
baud = 115200;

s = serialport(puerto, baud);
configureTerminator(s, "LF");
flush(s);

disp("Esperando calibracion del ESP32...");

% =========================
% ESPERAR READY
% =========================
while true
    linea = strtrim(readline(s));
    disp(linea);

    if contains(linea, "READY")
        disp("ESP32 listo. Esperando encabezado...");
        break;
    end
end

% Leer encabezado CSV
encabezado = strtrim(readline(s));
disp("Encabezado recibido:");
disp(encabezado);

% =========================
% RECOLECCION DE DATOS
% =========================
N = 300;  % 300 muestras x 200 ms = 60 segundos aprox.

datos = [];

disp("Recolectando datos...");
disp("Haz pasar el vehiculo sobre el loop.");

for i = 1:N
    linea = strtrim(readline(s));

    valores = str2double(split(linea, ","));

    if numel(valores) == 7 && all(~isnan(valores))
        datos = [datos; valores'];
    end
end

% Convertir a tabla
datos = array2table(datos, ...
    "VariableNames", ["Tiempo_ms", ...
                      "Frecuencia_Hz", ...
                      "Baseline_Hz", ...
                      "Delta_Hz", ...
                      "AbsDelta_Hz", ...
                      "Ocupado", ...
                      "Conteo"]);

% Guardar datos completos
writetable(datos, "datos_completos.csv");
disp("Datos completos guardados en datos_completos.csv");

% =========================
% GRAFICA COMPLETA
% =========================
tiempo = (datos.Tiempo_ms - datos.Tiempo_ms(1)) / 1000;

figure;
plot(tiempo, datos.Delta_Hz, "LineWidth", 1.5);
xlabel("Tiempo [s]");
ylabel("Delta de frecuencia [Hz]");
title("Medicion completa - Delta vs tiempo");
grid on;

figure;
plot(tiempo, datos.Frecuencia_Hz, "LineWidth", 1.5);
hold on;
plot(tiempo, datos.Baseline_Hz, "--", "LineWidth", 1.2);
xlabel("Tiempo [s]");
ylabel("Frecuencia [Hz]");
title("Frecuencia medida y linea base");
legend("Frecuencia", "Baseline");
grid on;

% =========================
% DETECCION DE FIRMA
% =========================
umbral = 1000; % mismo umbralEntrada del ESP32

idxEvento = datos.AbsDelta_Hz > umbral;

if ~any(idxEvento)
    disp("No se detecto ningun evento sobre el umbral.");
    disp("Prueba pasando el vehiculo mas cerca del loop o baja el umbral.");
else
    inicio = find(idxEvento, 1, "first");
    fin    = find(idxEvento, 1, "last");

    % Margen antes y despues del evento
    margen = 10; % 10 muestras x 200 ms = 2 segundos aprox.

    inicio = max(1, inicio - margen);
    fin    = min(height(datos), fin + margen);

    firma = datos(inicio:fin, :);

    % Tiempo relativo de la firma
    tiempoFirma = (firma.Tiempo_ms - firma.Tiempo_ms(1)) / 1000;

    % Guardar firma
    writetable(firma, "firma_vehiculo.csv");
    disp("Firma guardada en firma_vehiculo.csv");

    % =========================
    % PARAMETROS DE LA FIRMA
    % =========================
    deltaMax = max(firma.AbsDelta_Hz);
    deltaPromedio = mean(firma.AbsDelta_Hz);
    duracion = tiempoFirma(end) - tiempoFirma(1);
    frecuenciaMin = min(firma.Frecuencia_Hz);
    frecuenciaMax = max(firma.Frecuencia_Hz);
    conteoEvento = max(firma.Conteo);

    fprintf("\n===== RESUMEN DE LA FIRMA =====\n");
    fprintf("Vehiculo detectado N: %d\n", conteoEvento);
    fprintf("Delta maximo: %.1f Hz\n", deltaMax);
    fprintf("Delta promedio: %.1f Hz\n", deltaPromedio);
    fprintf("Duracion aproximada: %.2f s\n", duracion);
    fprintf("Frecuencia minima: %.1f Hz\n", frecuenciaMin);
    fprintf("Frecuencia maxima: %.1f Hz\n", frecuenciaMax);

    % Clasificacion basica experimental
    if deltaMax < 1200
        tipo = "Moto / objeto pequeno";
    elseif deltaMax < 3000
        tipo = "Auto liviano";
    else
        tipo = "Camioneta / vehiculo grande";
    end

    fprintf("Clasificacion estimada: %s\n", tipo);

    % =========================
    % GRAFICA DE LA FIRMA
    % =========================
    figure;
    plot(tiempoFirma, firma.Delta_Hz, "LineWidth", 2);
    xlabel("Tiempo [s]");
    ylabel("Delta de frecuencia [Hz]");
    title("Firma del vehiculo - Delta vs tiempo");
    grid on;

    figure;
    plot(tiempoFirma, firma.Frecuencia_Hz, "LineWidth", 2);
    hold on;
    plot(tiempoFirma, firma.Baseline_Hz, "--", "LineWidth", 1.2);
    xlabel("Tiempo [s]");
    ylabel("Frecuencia [Hz]");
    title("Firma del vehiculo - Frecuencia y baseline");
    legend("Frecuencia", "Baseline");
    grid on;
end

% =========================
% CERRAR PUERTO
% =========================
clear s;
disp("Puerto serial cerrado.");