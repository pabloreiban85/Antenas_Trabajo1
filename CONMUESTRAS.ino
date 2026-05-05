#include <LiquidCrystal.h>

// RS, E, D4, D5, D6, D7
LiquidCrystal lcd(8, 5, 6, 7, 15, 16);

const int PIN_FREQ = 4;
const int LED_PIN = 2;

volatile uint32_t pulseCount = 0;

const unsigned long gateTime = 200;
unsigned long lastTime = 0;

float frecuencia = 0;
float baseline = 0;

const float umbralEntrada = 1000.0;
const float umbralSalida  = 500.0;

bool ocupado = false;
bool ignorarPrimerEvento = true;
uint32_t contadorVehiculos = 0;

void IRAM_ATTR countPulse() {
  pulseCount++;
}

float medirFrecuencia() {
  noInterrupts();
  uint32_t counts = pulseCount;
  pulseCount = 0;
  interrupts();

  return counts * (1000.0 / gateTime);
}

void calibrarBase() {
  Serial.println("Calibrando base...");

  lcd.clear();
  lcd.setCursor(0, 0);
  lcd.print("Calibrando...");

  float suma = 0;
  int muestras = 20;

  for (int i = 0; i < muestras; i++) {
    pulseCount = 0;
    delay(gateTime);
    suma += medirFrecuencia();
  }

  baseline = suma / muestras;

  Serial.print("Base inicial: ");
  Serial.print(baseline, 1);
  Serial.println(" Hz");

  // Señal para MATLAB: desde aquí los datos ya son válidos
  Serial.println("READY");

  // Encabezado CSV para MATLAB
  Serial.println("tiempo_ms,frecuencia_hz,baseline_hz,delta_hz,abs_delta_hz,ocupado,conteo");

  lcd.clear();
}

void setup() {
  Serial.begin(115200);

  lcd.begin(16, 2);

  pinMode(PIN_FREQ, INPUT);
  pinMode(LED_PIN, OUTPUT);

  attachInterrupt(digitalPinToInterrupt(PIN_FREQ), countPulse, RISING);

  delay(1000);
  calibrarBase();

  lastTime = millis();
}

void loop() {
  unsigned long now = millis();

  if (now - lastTime >= gateTime) {
    frecuencia = medirFrecuencia();
    float delta = frecuencia - baseline;
    float absDelta = abs(delta);

    if (!ocupado) {
      baseline = 0.995 * baseline + 0.005 * frecuencia;

      if (absDelta > umbralEntrada) {

        if (ignorarPrimerEvento) {
          ignorarPrimerEvento = false;
        } else {
          ocupado = true;
          contadorVehiculos++;
          digitalWrite(LED_PIN, HIGH);
        }
      }
    } else {
      if (absDelta < umbralSalida) {
        ocupado = false;
        digitalWrite(LED_PIN, LOW);
      }
    }

    // -------- SALIDA SERIAL PARA MATLAB EN FORMATO CSV --------
    Serial.print(now);
    Serial.print(",");
    Serial.print(frecuencia, 1);
    Serial.print(",");
    Serial.print(baseline, 1);
    Serial.print(",");
    Serial.print(delta, 1);
    Serial.print(",");
    Serial.print(absDelta, 1);
    Serial.print(",");
    Serial.print(ocupado ? 1 : 0);
    Serial.print(",");
    Serial.println(contadorVehiculos);

    // -------- LCD: SE MANTIENE IGUAL --------
    lcd.setCursor(0, 0);
    lcd.print("F:");
    lcd.print((int)frecuencia);
    lcd.print("Hz    ");

    lcd.setCursor(0, 1);
    lcd.print(ocupado ? "OCUPADO " : "LIBRE   ");
    lcd.print("C:");
    lcd.print(contadorVehiculos);
    lcd.print("   ");

    lastTime = now;
  }
}