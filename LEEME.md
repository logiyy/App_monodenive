# Muñeco de nieve — app Bluetooth y programa de la ESP32

En esta carpeta va todo lo necesario para que el muñeco funcione con la app:

| Carpeta | Qué es |
|---|---|
| `firmware/muneco_ble/muneco_ble.ino` | Programa de la ESP32 (Bluetooth BLE, 2 servos de los brazos, tira de luces, actualización desde la app) |
| `app/` | App Android hecha en Flutter, con las 4 pantallas del diseño |
| `.github/workflows/compilar.yml` | Receta para que GitHub compile todo solo, sin instalar nada |
| `compilar.yml` | Copia de la receta, por si la carpeta `.github` no se sube (ver paso 5) |
| `GUIA_LLAMADA.md` | Pasos para dictarle por teléfono a quien tiene el muñeco |

---

## 1. Conseguir los archivos listos (`.apk` y `.bin`) con GitHub

GitHub compila la app y el programa en sus computadoras. Tú no instalas nada.

1. Crea una cuenta gratis en **github.com** (si no tienes).
2. Arriba a la derecha: **+ → New repository**. Nombre: `muneco`. Déjalo **Private** y dale **Create repository**.
3. En la página del repositorio nuevo, toca **uploading an existing file**.
4. Arrastra **el contenido** de esta carpeta (las carpetas `app`, `firmware` y los archivos `.md` y `.yml`) y dale **Commit changes**.
5. La carpeta `.github` empieza con punto y a veces la computadora la esconde y no se sube. Para asegurarte:
   - Toca **Add file → Create new file**.
   - En el nombre escribe exactamente: `.github/workflows/compilar.yml`
   - Copia y pega el contenido del archivo `compilar.yml` de esta carpeta.
   - **Commit changes**.
6. Entra a la pestaña **Actions**. Verás "Compilar Muneco" trabajando (unos 10 minutos). Si no arranca solo, entra a "Compilar Muneco" y toca **Run workflow**.
7. Cuando salga la palomita verde ✅, entra a esa ejecución y abajo, en **Artifacts**, descarga:
   - **app-android** → adentro está `Muneco.apk` (la app para el celular).
   - **programa-esp32** → adentro están:
     - `muneco_completo.bin` → para cargarlo **la primera vez** con Chrome (ver la guía de la llamada).
     - `muneco_actualizacion.bin` → para actualizar después **desde la app**, sin computadora.

Si sale una ❌ roja, entra a la ejecución, copia el error y pásamelo.

---

## 2. Si prefieres compilar en tu computadora

**Programa de la ESP32 (Arduino IDE):**
1. Placa: **ESP32C3 Dev Module** (núcleo ESP32 de Espressif, versión 3.x).
2. Herramientas → **Partition Scheme: "Minimal SPIFFS (1.9MB APP with OTA)"**.
3. Herramientas → **USB CDC On Boot: Enabled**.
4. Biblioteca: **Adafruit NeoPixel** (de Adafruit, en el Administrador de bibliotecas). Los servos no necesitan biblioteca.
5. Programa → **Exportar binario compilado**. En la carpeta del programa aparece `build/…/muneco_ble.ino.merged.bin` (es el "completo").

**App (Flutter 3.24):** dentro de `app/` corre
`flutter create --platforms=android --project-name muneco --org mx.muneco .`, luego `python3 tool/preparar_android.py` y `flutter build apk --release`.

---

## 3. Conexiones del muñeco

| Pieza | Pin de la ESP32-C3 |
|---|---|
| Servo brazo izquierdo (cable naranja) | GPIO7 |
| Servo brazo derecho (cable naranja) | GPIO6 |
| Tira WS2812B (DIN) | GPIO10, con resistencia de 330 Ω |
| LED de la placa | GPIO8 (ya viene en la placa) |

- "Izquierdo" y "derecho" son **como se ve el muñeco de frente**, igual que en la app.
- Los cables rojo y café de los servos van al bus de **5V** y **GND**, con el capacitor de **1000 µF** cerca.
- La tira usa el mismo arreglo que el ejemplo: **81 LEDs** contando el primero, que es el "traductor" (P0). Si tu tira tiene otro número, cambia `NUM_LEDS` al principio del programa.
- **Si un brazo se mueve al revés** (sube cuando debería bajar): en el programa, en `ANG_ABAJO` y `ANG_ARRIBA`, intercambia los números de ese brazo.
- **Si un brazo sube o baja demasiado o muy poco:** ajusta esos mismos números (más cerca de 90 = menos recorrido).

---

## 4. Cómo se usa la app

- Al abrirla pide permiso de **Dispositivos cercanos** (Bluetooth): hay que aceptarlo.
- Se conecta sola al muñeco. La etiqueta de arriba en **Control** cambia a "Conectado" y el LED de la placa deja de parpadear.
- **Control:**
  - Un control para cada brazo: **▲ sube** y **▼ baja**. El muñeco de la pantalla cambia igual que el de verdad.
  - **MODO AUTOMÁTICO:** los brazos se mueven solos. Se detiene con **DETENER AUTO** o tocando cualquier flecha.
- **Luces:** prender o apagar la tira, 4 modos (**Fijo, Parpadeo, Arcoíris, Nieve**), color, brillo y velocidad del efecto. **Modo fiesta:** luces de colores y los brazos bailan juntos.
- **Ajustes:** velocidad de los brazos, pausa del modo automático, nombre del muñeco, **Buscar muñeco** y **Olvidar**.
- **Actualizar el programa del muñeco sin computadora:** en **Ajustes**, mantén presionado el nombre del muñeco (arriba a la derecha) y elige el archivo `muneco_actualizacion.bin`.
- La ESP32 recuerda los ajustes de luces y brazos aunque se apague.

## 5. Cuidado de la corriente (ya viene así)

- Bluetooth BLE a 0 dBm y procesador a 80 MHz: consume poco y alcanza unos 10 m.
- Se mueve **un brazo a la vez**, grado por grado, arrancando y frenando suave.
- Al encender, los brazos se acomodan uno por uno (evita el pico de corriente).
- Quietos, los servos se relajan: no hacen fuerza, no gastan y no se calientan.
- Luces con límite de **500 mA** y brillo máximo de 60 % aunque la app diga 100 %.
- Si la app se desconecta, se apagan el modo automático y el modo fiesta.
