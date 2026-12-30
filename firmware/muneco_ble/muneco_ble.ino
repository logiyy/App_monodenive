// =====================================================================
//  MUÑECO DE NIEVE — Programa de la ESP32 con Bluetooth (BLE)
//  ESP32-C3 Super Mini + 1 servo SG90 (mueve los dos brazos) + tira WS2812B
// ---------------------------------------------------------------------
//  Placa en Arduino IDE: "ESP32C3 Dev Module" (núcleo ESP32 versión 3.x)
//  Partition Scheme:     "Minimal SPIFFS (1.9MB APP with OTA)"
//                        (necesario para poder actualizar desde la app)
//  USB CDC On Boot:      "Enabled"
//  Biblioteca:           Adafruit NeoPixel (para la tira). Los servos usan el PWM
//                        (LEDC) que ya trae la ESP32.
// ---------------------------------------------------------------------
//  PENSADO PARA CUIDAR LA CORRIENTE
//   - Bluetooth de baja energía (BLE). La radio va a +9 dBm porque la antena de la
//     Super Mini es débil; aun así, BLE gasta muy poco.
//   - Procesador a 80 MHz (suficiente y gasta menos).
//   - El servo se mueve grado por grado, arrancando y frenando suave.
//   - Quieto, el servo se "relaja" (sin fuerza, no gasta ni se calienta).
//   - Las luces tienen límite de corriente y de brillo.
//   - Si la app se desconecta, se apaga el modo automático y el modo fiesta.
// ---------------------------------------------------------------------
//  CONEXIONES
//   Servo de los brazos:   GPIO7
//   Tira WS2812B (DIN):    GPIO10 (con resistencia de 330 Ω)
//   LED de la placa:       GPIO8 (parpadea mientras espera la conexión)
//   "Izquierdo" y "derecho" son como se ve el muñeco de frente (igual que en la app).
// =====================================================================

#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <Update.h>
#include <Preferences.h>
#include <Adafruit_NeoPixel.h>

#define VERSION "Muneco v1.0"

// Una orden de la app (va aquí arriba para que Arduino la conozca antes de usarla)
struct Orden { uint8_t d[8]; uint8_t n; };

// ---------- Pines ----------
const int IZQ = 0, DER = 1;
const int PIN_SERVO = 7;                          // servo que mueve los brazos
#define PIN_LED 10                                // DIN de la tira
const int LED_PLACA = 8;                          // se enciende con LOW

// ---------- Brazos ----------
// La app tiene 4 posturas; con un solo servo cada una es un ángulo.
// Si el servo zumba o se esfuerza al llegar, ese número va más allá de lo que
// el mecanismo deja: acércalo a 90 de 5 en 5 hasta que llegue suave.
// Si los brazos suben cuando deberían bajar, intercambia ANG_NORMAL y ANG_ABAJO.
const int ANG_NORMAL = 105;          // los dos brazos arriba
const int ANG_ABAJO  = 75;           // los dos brazos abajo
const int ANG_IZQ    = 90;           // "izquierdo arriba"  (con un servo: a la mitad)
const int ANG_DER    = 90;           // "derecho arriba"    (con un servo: a la mitad)
const int SERVO_US_MIN = 500, SERVO_US_MAX = 2400; // pulso para 0° y 180°
const int MS_POR_GRADO = 22;                       // a velocidad 100 % (más grande = más lento)
const unsigned long RELAJAR_TRAS = 300;            // al llegar, en 0,3 s se relaja y deja de empujar
const int SERVO_INICIO = 90;                       // al encender va a la mitad del recorrido

// ---------- Tira de luces ----------
#define NUM_LEDS  81                 // cuántos LEDs tiene la tira (con el P0)
#define USAR_P0   1                  // 1 si el primer LED es el "traductor" con diodo; 0 si no
#define MAX_MA    500                // límite de corriente de las luces
#define BRILLO_MAX 150               // brillo al 100 % de la app (de 255): cuida la corriente

Adafruit_NeoPixel pixeles(NUM_LEDS, PIN_LED, NEO_GRB + NEO_KHZ800);

// Aquí se "pinta" cada efecto a todo color; el brillo y el límite de corriente
// se aplican al final, en mostrarTira(). Así los efectos no pierden color.
struct Color { uint8_t r, g, b; };
Color buf[NUM_LEDS];
Color* tira = buf + USAR_P0;         // tira[0] = primer LED visible (se salta P0)
const int NV = NUM_LEDS - USAR_P0;   // cuántos LEDs visibles hay

// ---------- Bluetooth (mismos UUID que la app) ----------
#define UUID_SERVICIO "c0de0001-4d55-4e45-8000-000000000001"
#define UUID_ORDENES  "c0de0002-4d55-4e45-8000-000000000001"
#define UUID_OTA      "c0de0003-4d55-4e45-8000-000000000001"
#define UUID_INFO     "c0de0004-4d55-4e45-8000-000000000001"
#define UUID_ESTADO   "c0de0005-4d55-4e45-8000-000000000001"

// =====================================================================
//  AJUSTES QUE MANDA LA APP (se guardan en la ESP32)
// =====================================================================
Preferences memoria;
bool tiraOn = true;
int  modo = 0;              // 0 fijo, 1 parpadeo, 2 arcoíris, 3 nieve
int  hue = 200;             // 0..359
bool blanco = false;
int  brillo = 40;           // 5..100 %
int  velLuz = 5;            // 1..10
int  velMov = 100;          // 50..150 %
int  pausa = 3;             // 1..10 s entre movimientos del modo automático
unsigned long guardarEn = 0;

void cargarAjustes() {
  memoria.begin("muneco", true);
  tiraOn = memoria.getBool("tira", true);
  modo   = constrain((int)memoria.getUChar("modo", 0), 0, 3);
  hue    = constrain((int)memoria.getUShort("hue", 200), 0, 359);
  blanco = memoria.getBool("blanco", false);
  brillo = constrain((int)memoria.getUChar("brillo", 40), 5, 100);
  velLuz = constrain((int)memoria.getUChar("vluz", 5), 1, 10);
  velMov = constrain((int)memoria.getUChar("vmov", 100), 50, 150);
  pausa  = constrain((int)memoria.getUChar("pausa", 3), 1, 10);
  memoria.end();
}

void guardarAjustes() {
  memoria.begin("muneco", false);
  memoria.putBool("tira", tiraOn);
  memoria.putUChar("modo", (uint8_t)modo);
  memoria.putUShort("hue", (uint16_t)hue);
  memoria.putBool("blanco", blanco);
  memoria.putUChar("brillo", (uint8_t)brillo);
  memoria.putUChar("vluz", (uint8_t)velLuz);
  memoria.putUChar("vmov", (uint8_t)velMov);
  memoria.putUChar("pausa", (uint8_t)pausa);
  memoria.end();
}

// =====================================================================
//  SERVOS (PWM de 50 Hz con el LEDC de la ESP32)
// =====================================================================
const uint32_t SERVO_HZ = 50;
const uint8_t  SERVO_BITS = 14;
bool activo = false;
int  ang;                            // ángulo actual del servo
bool arriba[2] = {true, true};       // postura pedida por la app (true = brazo arriba)
int  desde;                          // ángulo donde empezó el movimiento (para frenar suave)

uint32_t usADuty(int us) { return (uint32_t)((uint64_t)us * ((1u << SERVO_BITS) - 1) / 20000u); }

int meta() {                         // ángulo de la postura pedida
  if (arriba[IZQ] && arriba[DER]) return ANG_NORMAL;
  if (!arriba[IZQ] && !arriba[DER]) return ANG_ABAJO;
  return arriba[IZQ] ? ANG_IZQ : ANG_DER;
}

void escribirServo() {
  int us = SERVO_US_MIN + (long)constrain(ang, 0, 180) * (SERVO_US_MAX - SERVO_US_MIN) / 180;
  if (!activo) {
    ledcAttach(PIN_SERVO, SERVO_HZ, SERVO_BITS);
    activo = true;
  }
  ledcWrite(PIN_SERVO, usADuty(us));
}

void relajarServos() {
  if (!activo) return;
  ledcDetach(PIN_SERVO);
  pinMode(PIN_SERVO, OUTPUT);
  digitalWrite(PIN_SERVO, LOW);
  activo = false;
}

void pedirBrazo(int s, bool a) {
  if (s < 0 || s > 1) return;
  if (arriba[s] == a) return;
  arriba[s] = a;
  desde = ang;
}

bool brazosQuietos() { return ang == meta(); }

// =====================================================================
//  MODO AUTOMÁTICO Y MODO FIESTA
// =====================================================================
bool automatico = false;
bool fiesta = false;
const bool SECUENCIA[][2] = {        // {izquierdo arriba, derecho arriba}
  {false, false}, {true, true}, {false, false}, {true, true}, {true, false}, {true, true}
};
const int N_SEC = sizeof(SECUENCIA) / sizeof(SECUENCIA[0]);
int pasoAuto = 0;
unsigned long tLlego = 0;            // cuándo terminaron de moverse los brazos
bool esperando = false;

void ponerAutomatico(bool on) {
  automatico = on;
  pasoAuto = 0;
  esperando = true;                  // el primer movimiento empieza de inmediato
  tLlego = millis() - 20000;
  if (!on && !fiesta) { pedirBrazo(IZQ, true); pedirBrazo(DER, true); }   // regresa a la posición normal
}

void actualizarAutomatico() {
  if (!automatico && !fiesta) return;
  if (!brazosQuietos()) { esperando = false; return; }
  unsigned long ahora = millis();
  if (!esperando) { esperando = true; tLlego = ahora; return; }
  unsigned long espera = fiesta ? 500 : (unsigned long)pausa * 1000;
  if (ahora - tLlego < espera) return;
  pedirBrazo(IZQ, SECUENCIA[pasoAuto][0]);
  pedirBrazo(DER, SECUENCIA[pasoAuto][1]);
  pasoAuto = (pasoAuto + 1) % N_SEC;
  esperando = false;
}

// =====================================================================
//  MOVER: grado por grado, frenando al llegar
// =====================================================================
unsigned long tSiguiente = 0, tQuieto = 0;

void actualizarServos() {
  unsigned long ahora = millis();
  int m = meta();
  if (ang == m) {
    if (ahora - tQuieto > RELAJAR_TRAS) relajarServos();
    return;
  }
  tQuieto = ahora;
  if ((long)(ahora - tSiguiente) < 0) return;
  ang += (m > ang) ? 1 : -1;
  escribirServo();
  // Suave: lento al arrancar, más rápido a la mitad y lento al llegar (curva seno).
  int total = max(1, abs(m - desde));
  float f = (abs(ang - desde) - 0.5f) / total;     // 0 = empezando, 1 = llegando
  float lento = 1.0f + 3.0f * (1.0f - sinf(PI * constrain(f, 0.0f, 1.0f)));
  int ms = (int)(MS_POR_GRADO * lento) * 100 / velMov;
  tSiguiente = ahora + ms;
}

// =====================================================================
//  LUCES
// =====================================================================
bool lucesCambiaron = true;
uint16_t tonoArcoiris = 0;           // 0..65535 (una vuelta completa de colores)

Color rgb(uint8_t r, uint8_t g, uint8_t b) { Color c = {r, g, b}; return c; }
const Color NEGRO = {0, 0, 0}, BLANCO = {255, 255, 255};

Color hsv(uint16_t tono) {           // color puro del arcoíris (tono 0..65535)
  uint32_t c = Adafruit_NeoPixel::ColorHSV(tono, 255, 255);
  return rgb(c >> 16, c >> 8, c);
}

void rellenar(Color c) { for (int i = 0; i < NV; i++) tira[i] = c; }

void arcoiris(uint16_t inicio) {     // reparte todos los colores en la tira
  for (int i = 0; i < NV; i++) tira[i] = hsv(inicio + (uint32_t)i * 65536 / NV);
}

void acercar(Color& c, Color meta, uint8_t paso) {   // mezcla poco a poco hacia "meta"
  c.r += ((int)meta.r - c.r) * paso / 256;
  c.g += ((int)meta.g - c.g) * paso / 256;
  c.b += ((int)meta.b - c.b) * paso / 256;
}

void apagarTira() {
  pixeles.clear();
  pixeles.show();
}

// Manda los colores a la tira con el brillo elegido y sin pasar de MAX_MA.
void mostrarTira() {
  uint32_t escala = (uint32_t)brillo * BRILLO_MAX / 100;          // 0..255
  // Cada color de cada LED gasta hasta ~20 mA a todo brillo.
  uint32_t suma = 0;
  for (int i = 0; i < NV; i++) suma += tira[i].r + tira[i].g + tira[i].b;
  uint32_t ma = suma * escala / 255 * 20 / 255 + NUM_LEDS;        // + ~1 mA por LED encendido en reposo
  if (ma > MAX_MA) escala = escala * MAX_MA / ma;
  for (int i = 0; i < NV; i++)
    pixeles.setPixelColor(i + USAR_P0, tira[i].r * escala / 255, tira[i].g * escala / 255, tira[i].b * escala / 255);
  if (USAR_P0) pixeles.setPixelColor(0, 0, 0, 6);                  // P0 siempre tenue
  pixeles.show();
}

void actualizarLuces() {
  static unsigned long t = 0;
  static bool apagada = false;
  if (millis() - t < 20) return;
  t = millis();

  if (!tiraOn) {
    if (!apagada || lucesCambiaron) { apagarTira(); apagada = true; lucesCambiaron = false; }
    return;
  }
  apagada = false;

  Color c = blanco ? rgb(255, 220, 180) : hsv((uint32_t)hue * 65536 / 360);
  int efecto = fiesta ? 4 : modo;
  if (efecto == 0) {                                     // fijo: solo se manda cuando cambia
    if (!lucesCambiaron) return;
    rellenar(c);
  } else if (efecto == 1) {                              // parpadeo
    unsigned long periodo = 1100 - velLuz * 100;
    rellenar(((millis() / periodo) % 2) ? NEGRO : c);
  } else if (efecto == 2) {                              // arcoíris que avanza
    tonoArcoiris += velLuz * 256;
    arcoiris(tonoArcoiris);
  } else if (efecto == 3) {                              // nieve: el color de fondo con destellos blancos
    Color fondo = rgb(c.r * 70 / 255, c.g * 70 / 255, c.b * 70 / 255);
    for (int i = 0; i < NV; i++) acercar(tira[i], fondo, 8 + velLuz * 2);
    if (random(256) < 20 + velLuz * 8) tira[random(NV)] = BLANCO;
  } else {                                               // fiesta: arcoíris rápido con destellos
    tonoArcoiris += 1536;
    arcoiris(tonoArcoiris);
    if (random(256) < 90) tira[random(NV)] = BLANCO;
  }
  mostrarTira();
  lucesCambiaron = false;
}

// =====================================================================
//  BLUETOOTH
// =====================================================================
BLEServer* servidor;
BLECharacteristic* chOta;
BLECharacteristic* chEstado;
volatile bool conectado = false;
volatile bool seDesconecto = false;

// Las órdenes llegan en otra tarea: se guardan aquí y se ejecutan en loop().
const int MAX_ORD = 16;
Orden ordenes[MAX_ORD];
volatile int ordIni = 0, ordN = 0;
portMUX_TYPE candado = portMUX_INITIALIZER_UNLOCKED;

class AlConectar : public BLEServerCallbacks {
  void onConnect(BLEServer* s) { conectado = true; }
  void onDisconnect(BLEServer* s) { conectado = false; seDesconecto = true; }
};

class AlRecibirOrden : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) {
    auto v = c->getValue();
    const uint8_t* d = (const uint8_t*)v.c_str();
    size_t n = v.length();
    if (n < 1) return;
    portENTER_CRITICAL(&candado);
    if (ordN < MAX_ORD) {
      Orden& o = ordenes[(ordIni + ordN) % MAX_ORD];
      o.n = (uint8_t)min(n, sizeof(o.d));
      memcpy(o.d, d, o.n);
      ordN++;
    }
    portEXIT_CRITICAL(&candado);
  }
};

// ---------- Actualización desde la app ----------
size_t otaTotal = 0, otaRecibido = 0;
volatile bool otaActivo = false, otaReiniciar = false;
void otaAviso(const char* txt) { chOta->setValue((uint8_t*)txt, strlen(txt)); chOta->notify(); }

class AlRecibirOta : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) {
    auto v = c->getValue();
    const uint8_t* d = (const uint8_t*)v.c_str();
    size_t n = v.length();
    if (n < 1) return;
    if (d[0] == 'B' && n >= 5) {                                  // inicio + tamaño
      otaTotal = d[1] | (d[2] << 8) | (d[3] << 16) | ((uint32_t)d[4] << 24);
      otaRecibido = 0;
      otaActivo = Update.begin(otaTotal);
      otaAviso(otaActivo ? "OK" : "ERR");
    } else if (d[0] == 'D' && otaActivo) {                        // datos
      if (Update.write((uint8_t*)d + 1, n - 1) != n - 1) { otaActivo = false; Update.abort(); otaAviso("ERR"); return; }
      otaRecibido += n - 1;
    } else if (d[0] == 'E' && otaActivo) {                        // fin
      otaActivo = false;
      if (otaRecibido == otaTotal && Update.end(true)) { otaAviso("DONE"); otaReiniciar = true; }
      else { Update.abort(); otaAviso("ERR"); }
    }
  }
};

// Órdenes de la app (el primer byte dice cuál es):
//   'B' lado arriba                        mover un brazo (lado 0 izq / 1 der, arriba 0/1)
//   'A' on                                 modo automático (0/1)
//   'F' on                                 modo fiesta (0/1)
//   'L' on modo hueAlto hueBajo blanco brillo vel    luces
//   'V' velMov pausa                       velocidad de los brazos (50..150 %) y pausa (1..10 s)
void ejecutar(const Orden& o) {
  const uint8_t* d = o.d;
  switch (d[0]) {
    case 'B':
      if (o.n >= 3) {
        if (fiesta) lucesCambiaron = true;          // las luces regresan a su modo
        automatico = false;
        fiesta = false;
        pedirBrazo(d[1], d[2] != 0);
      }
      break;
    case 'A': if (o.n >= 2) { fiesta = false; ponerAutomatico(d[1] != 0); lucesCambiaron = true; } break;
    case 'F':
      if (o.n >= 2) {
        fiesta = d[1] != 0;
        automatico = false;
        pasoAuto = 0;
        esperando = true;
        tLlego = millis() - 20000;
        if (fiesta) tiraOn = true;
        else { pedirBrazo(IZQ, true); pedirBrazo(DER, true); }
        lucesCambiaron = true;
      }
      break;
    case 'L':
      if (o.n >= 8) {
        tiraOn = d[1] != 0;
        modo   = constrain((int)d[2], 0, 3);
        hue    = constrain((int)((d[3] << 8) | d[4]), 0, 359);
        blanco = d[5] != 0;
        brillo = constrain((int)d[6], 5, 100);
        velLuz = constrain((int)d[7], 1, 10);
        lucesCambiaron = true;
        guardarEn = millis() + 2000;
      }
      break;
    case 'V':
      if (o.n >= 3) {
        velMov = constrain((int)d[1], 50, 150);
        pausa  = constrain((int)d[2], 1, 10);
        guardarEn = millis() + 2000;
      }
      break;
  }
}

void atenderOrdenes() {
  while (ordN > 0) {
    Orden o;
    portENTER_CRITICAL(&candado);
    o = ordenes[ordIni];
    ordIni = (ordIni + 1) % MAX_ORD;
    ordN--;
    portEXIT_CRITICAL(&candado);
    if (!otaActivo) ejecutar(o);
  }
}

// Estado para la app (14 bytes, cada 200 ms):
//   'E', izq, der, auto, fiesta, tira, modo, hueAlto, hueBajo, blanco, brillo, velLuz, velMov, pausa
void enviarEstado() {
  static unsigned long t = 0;
  if (!conectado || otaActivo || millis() - t < 200) return;
  t = millis();
  uint8_t e[14];
  e[0] = 'E';
  e[1] = arriba[IZQ] ? 1 : 0;
  e[2] = arriba[DER] ? 1 : 0;
  e[3] = automatico ? 1 : 0;
  e[4] = fiesta ? 1 : 0;
  e[5] = tiraOn ? 1 : 0;
  e[6] = (uint8_t)modo;
  e[7] = (uint8_t)(hue >> 8);
  e[8] = (uint8_t)(hue & 0xFF);
  e[9] = blanco ? 1 : 0;
  e[10] = (uint8_t)brillo;
  e[11] = (uint8_t)velLuz;
  e[12] = (uint8_t)velMov;
  e[13] = (uint8_t)pausa;
  chEstado->setValue(e, sizeof(e));
  chEstado->notify();
}

// LED de la placa: un destello cada 2 s mientras espera la conexión; apagado conectado.
void actualizarLed() {
  bool encendido = !conectado && (millis() % 2000) < 60;
  digitalWrite(LED_PLACA, encendido ? LOW : HIGH);
}

// =====================================================================
void setup() {
  setCpuFrequencyMhz(80);
  pinMode(LED_PLACA, OUTPUT);
  digitalWrite(LED_PLACA, HIGH);

  cargarAjustes();

  // Luces
  pixeles.begin();
  apagarTira();

  // Al encender: el servo va a la mitad y desde ahí sube suave a la posición normal
  delay(500);
  ang = SERVO_INICIO;
  desde = ang;
  escribirServo();
  delay(400);
  tQuieto = millis();

  // Bluetooth
  BLEDevice::init("Muneco");
  // +9 dBm: la antena de la Super Mini es débil; con más potencia el teléfono la encuentra mejor.
  BLEDevice::setPower(ESP_PWR_LVL_P9, ESP_BLE_PWR_TYPE_DEFAULT);
  BLEDevice::setPower(ESP_PWR_LVL_P9, ESP_BLE_PWR_TYPE_ADV);      // al anunciarse
  BLEDevice::setPower(ESP_PWR_LVL_P9, ESP_BLE_PWR_TYPE_SCAN);
  BLEDevice::setMTU(247);
  servidor = BLEDevice::createServer();
  servidor->setCallbacks(new AlConectar());
  BLEService* serv = servidor->createService(UUID_SERVICIO);

  BLECharacteristic* chOrd = serv->createCharacteristic(UUID_ORDENES,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  chOrd->setCallbacks(new AlRecibirOrden());

  chOta = serv->createCharacteristic(UUID_OTA,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_NOTIFY);
  chOta->addDescriptor(new BLE2902());
  chOta->setCallbacks(new AlRecibirOta());

  BLECharacteristic* chInfo = serv->createCharacteristic(UUID_INFO, BLECharacteristic::PROPERTY_READ);
  chInfo->setValue((uint8_t*)VERSION, strlen(VERSION));

  chEstado = serv->createCharacteristic(UUID_ESTADO,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  chEstado->addDescriptor(new BLE2902());

  serv->start();
  BLEAdvertising* anuncio = BLEDevice::getAdvertising();
  anuncio->addServiceUUID(UUID_SERVICIO);
  anuncio->setScanResponse(true);             // el nombre "Muneco" va en la respuesta
  anuncio->setMinInterval(0x30);              // se anuncia cada 30 a 60 ms: el teléfono
  anuncio->setMaxInterval(0x60);              // la encuentra mucho más rápido
  BLEDevice::startAdvertising();
}

void loop() {
  atenderOrdenes();

  if (seDesconecto) {                           // la app se fue: quieto y volver a anunciarse
    seDesconecto = false;
    if (!otaActivo && (automatico || fiesta)) {
      automatico = false;
      fiesta = false;
      pedirBrazo(IZQ, true);
      pedirBrazo(DER, true);
      lucesCambiaron = true;
    }
    delay(300);                                 // deja que el Bluetooth termine de desconectar
    BLEDevice::startAdvertising();
  }

  if (otaActivo) {                              // durante la actualización: quieto, sin fuerza y sin luces
    static bool lucesApagadas = false;
    relajarServos();
    if (!lucesApagadas) { apagarTira(); lucesApagadas = true; }
  } else {
    actualizarAutomatico();
    actualizarServos();
    actualizarLuces();
  }

  if (guardarEn && (long)(millis() - guardarEn) >= 0) { guardarEn = 0; guardarAjustes(); }
  enviarEstado();
  actualizarLed();
  if (otaReiniciar) { delay(500); ESP.restart(); }
  delay(1);
}
