#include <Wire.h>
#include <Adafruit_MPR121.h>

#define ISM330DLC_ADDR 0x6A

#define WHO_AM_I     0x0F
#define CTRL1_XL     0x10
#define CTRL2_G      0x11
#define CTRL3_C      0x12
#define OUTX_L_G     0x22

Adafruit_MPR121 cap = Adafruit_MPR121();

// STRETCH SENSOR CALIBRATION
const float CAP_REST_COUNT = 350.0; // Raw filteredData value at 0 cm stretch
const float CAP_MAX_COUNT  = 150.0; // Raw filteredData value at MAX stretch (5 cm)
const float MAX_STRETCH_CM = 5.0;   // Known stretch distance in cm

// Helper function: Converts raw capacity count to stretch in cm
float rawToStretchCm(uint16_t rawCount) {
  // Prevent division by zero
  if (CAP_MAX_COUNT == CAP_REST_COUNT) return 0.0f; 
  
  // Linear interpolation: (Current - Rest) / (Max - Rest) * Known_CM
  float stretch_cm = ((float)rawCount - CAP_REST_COUNT) / (CAP_MAX_COUNT - CAP_REST_COUNT) * MAX_STRETCH_CM;
  
  // Constrain output so noise doesn't yield negative stretch
  if (stretch_cm < 0.0f) stretch_cm = 0.0f;
  
  return stretch_cm;
}

void writeRegister(uint8_t reg, uint8_t value) {
  Wire.beginTransmission(ISM330DLC_ADDR);
  Wire.write(reg);
  Wire.write(value); // Fixed: Added value transmission
  Wire.endTransmission();
}

void readRegisters(uint8_t startReg, uint8_t *buffer, uint8_t len) {
  Wire.beginTransmission(ISM330DLC_ADDR);
  Wire.write(startReg);
  Wire.endTransmission(false);
  Wire.requestFrom((uint8_t)ISM330DLC_ADDR, len);
  for (uint8_t i = 0; i < len; i++) {
    if (Wire.available()) {
      buffer[i] = Wire.read();
    }
  }
}

void setup() {
  Serial.begin(115200);
  Wire.begin();
  Wire.setClock(400000); // 400 kHz Fast Mode I2C

  delay(100);

  writeRegister(CTRL3_C, 0x04);
  writeRegister(CTRL1_XL, 0x48);
  writeRegister(CTRL2_G, 0x44);

  if (!cap.begin(0x5A)) {
    Serial.println("Error: MPR121 not found!");
    while (1);
  }

  delay(100);
}

const unsigned long SAMPLE_INTERVAL_US = 10000; // 100 Hz
unsigned long previousMicros = 0;

void loop() {
  unsigned long currentMicros = micros();

  if (currentMicros - previousMicros >= SAMPLE_INTERVAL_US) {
    previousMicros += SAMPLE_INTERVAL_US;

    // 1. Read IMU
    uint8_t rawBuf[12];
    readRegisters(OUTX_L_G, rawBuf, 12);

    int16_t gyroX  = (int16_t)(rawBuf[1]  << 8 | rawBuf[0]);
    int16_t gyroY  = (int16_t)(rawBuf[3]  << 8 | rawBuf[2]);
    int16_t gyroZ  = (int16_t)(rawBuf[5]  << 8 | rawBuf[4]);
    int16_t accelX = (int16_t)(rawBuf[7]  << 8 | rawBuf[6]);
    int16_t accelY = (int16_t)(rawBuf[9]  << 8 | rawBuf[8]);
    int16_t accelZ = (int16_t)(rawBuf[11] << 8 | rawBuf[10]);

    float aX = (accelX * 0.122f / 1000.0f) * 9.80665f;
    float aY = (accelY * 0.122f / 1000.0f) * 9.80665f;
    float aZ = (accelZ * 0.122f / 1000.0f) * 9.80665f;
    float gX = (gyroX * 17.50f) / 1000.0f;
    float gY = (gyroY * 17.50f) / 1000.0f;
    float gZ = (gyroZ * 17.50f) / 1000.0f;

    // 2. Output MCU Time + 6 IMU values
    Serial.print(millis()); Serial.print(",");
    Serial.print(aX, 4); Serial.print(",");
    Serial.print(aY, 4); Serial.print(",");
    Serial.print(aZ, 4); Serial.print(",");
    Serial.print(gX, 4); Serial.print(",");
    Serial.print(gY, 4); Serial.print(",");
    Serial.print(gZ, 4); Serial.print(",");

    // 3. Read 12 Capacitive Sensors & Output Converted Stretch (cm)
    for (uint8_t i = 0; i < 12; i++) {
      uint16_t rawCap = cap.filteredData(i);
      float stretch_cm = rawToStretchCm(rawCap);
      
      Serial.print(rawCap, 3);
      
      // Print comma if not the last item, else print newline
      if (i < 11) {
        Serial.print(",");
      } else {
        Serial.println();
      }
    }
  }
}