# Guía para la llamada — poner la app en el muñeco de nieve

Léela tú en voz alta, paso por paso. Entre paréntesis está lo que debe pasar.

## Antes de la llamada

Mándale por WhatsApp a quien tiene el muñeco:
1. `muneco_completo.bin` (se carga a la ESP32 desde la computadora).
2. `Muneco.apk` (se instala en su celular Android).

Necesita: una **computadora con Chrome o Edge** (Windows o Mac, puede ser prestada), un **cable USB-C de datos** (no solo de carga), el **celular Android**, el muñeco y su **cargador USB-C de pared**.

---

## Parte 1 — Revisar el muñeco (2 min)

1. **"Apaga el muñeco con el switch de atrás y desconecta el cargador."**
2. **"Revisa que los brazos estén bien puestos en su poste y que no estén forzados."**
3. **"No muevas los brazos con la mano: eso fuerza los motores."**

## Parte 2 — Cargar el programa nuevo (5 min)

4. **"En la computadora, descarga el archivo `muneco_completo.bin` que te mandé. Guárdalo donde lo encuentres, por ejemplo en el Escritorio."**
5. **"Abre Chrome y entra a esta página:"** `https://espressif.github.io/esptool-js/`
6. **"Con el muñeco APAGADO, conecta el cable USB-C al puerto de la ESP32 (el orificio de atrás, abajo) y a la computadora."**
7. **"En la parte de *Program*, en *Baudrate* elige `460800` y toca el botón *Connect*."**
8. **"Sale una ventanita con una lista. Elige el que dice *USB JTAG/serial debug unit* (o un puerto COM / usbmodem) y toca *Conectar*."**
   - (Abajo, en la consola, aparecen letras y dice *ESP32-C3*.)
   - **Si no aparece nada en la lista:** prueba otro cable USB-C; algunos solo cargan.
9. **"En *Flash Address* debe decir `0x0`. Al lado, toca *Elegir archivo* y selecciona `muneco_completo.bin`."**
10. **"Toca *Program* y espera. No desconectes nada."**
    - (Avanza una barra; tarda 1 o 2 minutos. Al terminar dice algo como *Leaving…* o *Hard resetting*.)
11. **"Desconecta el cable USB de la computadora."**

## Parte 3 — Probar el muñeco (2 min)

12. **"Conecta el cargador USB-C de pared al muñeco y prende el switch."**
    - (Los brazos se acomodan **arriba, uno por uno**, y el LED de la placa da un destello cada 2 segundos: está esperando la app. La tira se prende con el último color guardado.)
    - **Si no se mueve nada:** revisa que el cargador esté conectado y el switch prendido.
    - **Si se reinicia (los brazos se acomodan otra vez solos):** es falta de corriente: revisar el capacitor de 1000 µF junto a los servos.

## Parte 4 — Instalar la app (3 min)

13. **"En el celular Android, abre WhatsApp y toca el archivo `Muneco.apk`."**
14. **"Si dice que no se permiten apps de origen desconocido, toca *Configuración* y activa *Permitir de esta fuente*. Regresa y toca *Instalar*."**
    - Si sale "Google Play Protect" o "app no reconocida": **Más detalles → Instalar de todas formas**.
15. **"Abre la app *Muñeco*. Cuando pida permiso de *Dispositivos cercanos* o Bluetooth, toca *Permitir*."** (Si lo pide, que active el Bluetooth.)
    - (En unos segundos, la etiqueta de arriba cambia a *Conectado* y el LED de la placa deja de parpadear.)
    - **Si no se conecta:** toca la etiqueta de arriba para reintentar. Revisa que el muñeco esté prendido y cerca (menos de 5 m).

## Parte 5 — Probar todo con la app (5 min)

16. **"En *Control*, toca la flecha ▼ de *Brazo izquierdo*."** (Baja el brazo izquierdo del muñeco, el que se ve a la izquierda de frente, y el muñeco de la pantalla también lo baja.)
    - **Si baja el otro brazo:** los cables de los servos están cruzados; intercámbialos en GPIO6 y GPIO7.
    - **Si el brazo sube en lugar de bajar:** avísame; se cambia en el programa y te mando la actualización.
17. **"Toca ▲ de *Brazo izquierdo* y luego prueba ▼ y ▲ de *Brazo derecho*."**
18. **"Toca *MODO AUTOMÁTICO*."** (Los brazos se mueven solos, uno a la vez, con una pausa entre cada movimiento. El botón se pone amarillo.) **"Ahora toca *DETENER AUTO*."** (Los dos brazos regresan arriba.)
19. **"Ve a *Luces*. Prende la tira y toca los colores, luego *Parpadeo*, *Arcoíris* y *Nieve*."** (La tira cambia en cada uno.)
20. **"Mueve la barra de *Brillo* a la mitad."** (Así gasta menos y se ve bien.)
21. **"Prende *Modo fiesta*."** (Colores rápidos y los brazos bailan.) **"Apágalo."**
22. **"Ve a *Ajustes* y escribe el nombre del muñeco."** (Aparece arriba a la derecha.)

---

## Si algo falla

| Qué pasa | Qué hacer |
|---|---|
| Al moverse, los brazos se acomodan otra vez solos (se reinició) | Falta corriente. Revisar el cargador y el capacitor de 1000 µF; bajar el brillo de las luces. |
| Un brazo zumba o tiembla quieto | Normal unos segundos; si sigue, revisar que el brazo no esté rozando el cuerpo. |
| Un brazo se mueve al revés | Avísame: se cambia en el programa (`ANG_ABAJO` / `ANG_ARRIBA`) y te mando la actualización. |
| La tira no prende o sale de colores raros | Revisar el cable DIN en GPIO10, la resistencia de 330 Ω y que la tira tenga 5V y GND. |
| La app dice "Sin conexión" | Prender el muñeco, tocar la etiqueta de arriba, o en **Ajustes → Buscar muñeco**. |
| El programa de la Parte 2 no conecta | Probar otro cable USB-C (algunos solo cargan). Si sigue: desconecta, **mantén presionado el botón BOOT** de la ESP32, conecta sin soltarlo, suelta y vuelve a tocar *Connect*. |

## Después: actualizar sin computadora

Si después hay que corregir algo, te mando `muneco_actualizacion.bin`. Desde la app: **Ajustes → mantener presionado el nombre del muñeco (arriba a la derecha) → elegir el archivo**. Tarda unos 2 o 3 minutos y el muñeco se reinicia solo.
