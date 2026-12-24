// Las cuatro pantallas de la app, copiadas del diseño (lienzo de 390 x 844).
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'ble.dart';
import 'widgets.dart';

// =====================================================================
//  CONTROL
// =====================================================================
class PantallaControl extends StatelessWidget {
  const PantallaControl({super.key});

  Widget _tarjeta(String titulo, int lado, bool arriba) {
    final r = Muneco.i;
    return Expanded(
      child: Marco(
        archivo: 'panel_nariz_rojo.png',
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(titulo, textAlign: TextAlign.center, style: ps(8, cRojoTit).copyWith(height: 1.5)),
          const SizedBox(height: 6),
          Flecha(
            imagen: 'direccion_arriba.png',
            activa: arriba,
            etiqueta: 'Subir ${titulo.replaceAll('\n', ' ').toLowerCase()}',
            alTocar: () => r.brazo(lado, true),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
            decoration: BoxDecoration(
              color: cMarino,
              border: Border.all(color: cOro, width: 2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(arriba ? 'ARRIBA' : 'ABAJO', style: vt(18, cCrema)),
          ),
          const SizedBox(height: 4),
          Flecha(
            imagen: 'direccion_abajo.png',
            activa: !arriba,
            etiqueta: 'Bajar ${titulo.replaceAll('\n', ' ').toLowerCase()}',
            alTocar: () => r.brazo(lado, false),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = Muneco.i;
    final auto = r.automatico || r.fiesta;
    return Stack(children: [
      // Etiqueta de Bluetooth (tócala para conectar)
      Positioned(
        left: 124,
        top: 21,
        width: 142,
        height: 44,
        child: GestureDetector(
          onTap: r.conectado ? null : r.conectar,
          child: Center(
            child: AnimatedOpacity(
              opacity: r.estado == Estado.buscando || r.estado == Estado.conectando ? 0.5 : 1,
              duration: const Duration(milliseconds: 300),
              child: Image.asset(img(r.conectado ? 'esp32_conectado.png' : 'esp32_desconectado.png'), width: 142, height: 33),
            ),
          ),
        ),
      ),
      // El muñeco, grande y al centro: muestra la postura de los brazos
      Positioned(
        left: 45,
        top: 74,
        width: 300,
        height: 381,
        child: Image.asset(
          img(r.postura.imagen),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none,
          gaplessPlayback: true,
          semanticLabel: 'Muñeco de nieve',
        ),
      ),
      // Un control para cada brazo
      Positioned(
        left: 22,
        top: 466,
        width: 346,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _tarjeta('BRAZO\nIZQUIERDO', 0, r.izqArriba),
          const SizedBox(width: 10),
          _tarjeta('BRAZO\nDERECHO', 1, r.derArriba),
        ]),
      ),
      // Modo automático
      Positioned(
        left: 22,
        top: 690,
        width: 346,
        height: 54,
        child: Semantics(
          button: true,
          label: auto ? 'Detener modo automático' : 'Modo automático',
          child: GestureDetector(
            onTap: () => r.ponerAutomatico(!auto),
            child: Container(
              decoration: BoxDecoration(
                color: auto ? const Color(0xFFF2B731) : cVerde,
                border: Border.all(color: cCafeBorde, width: 3),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [BoxShadow(color: cOro, spreadRadius: 3)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: auto ? const Color(0xFFB07A12) : cVerdeOsc, width: 5)),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Image.asset(img('estrella_icono.png'), width: 22),
                    const SizedBox(width: 12),
                    Text(auto ? 'DETENER AUTO' : 'MODO AUTOMÁTICO', style: ps(10, auto ? cCafe : cCrema)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

// =====================================================================
//  LUCES
// =====================================================================
class PantallaLuces extends StatelessWidget {
  const PantallaLuces({super.key});

  static const colores = [
    ['rojo', 0],
    ['naranja', 25],
    ['amarillo', 55],
    ['verde', 120],
    ['cian', 180],
    ['azul', 230],
    ['morado', 285],
    ['blanco', -1],
  ];

  @override
  Widget build(BuildContext context) {
    final r = Muneco.i;
    return Stack(children: [
      Positioned(left: 22, top: 12, width: 346, child: Image.asset(img('serie_luces_navidenas.png'))),
      EstadoChico(), // sin const: así se redibuja cuando cambia la conexión
      Positioned(
        left: 22,
        top: 111,
        width: 350,
        child: Column(children: [
          Marco(
            archivo: 'panel_nariz_rojo.png',
            padding: const EdgeInsets.fromLTRB(34, 58, 34, 50),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Image.asset(img('menu_luces.png'), width: 24),
                const SizedBox(width: 10),
                Expanded(child: Text('TIRA LED', style: ps(12, cRojoTit))),
                Interruptor(valor: r.tiraOn, cambio: r.ponerTira),
              ]),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 138 / 34,
                children: [
                  for (int k = 0; k < 4; k++)
                    BotonPixel(
                      texto: Muneco.modos[k],
                      elegido: !r.fiesta && r.modo == k,
                      alto: 34,
                      letra: 8,
                      alTocar: () => r.ponerModo(k),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Barra(
                min: 0,
                max: 359,
                valor: r.hue.toDouble(),
                cambio: (v) => r.ponerHue(v.round()),
                arcoiris: const LinearGradient(colors: [
                  Color(0xFFFF0000),
                  Color(0xFFFFFF00),
                  Color(0xFF00FF00),
                  Color(0xFF00FFFF),
                  Color(0xFF0000FF),
                  Color(0xFFFF00FF),
                  Color(0xFFFF0000),
                ]),
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final c in colores)
                  Builder(builder: (_) {
                    final h = c[1] as int;
                    final on = h < 0 ? r.blanco : (!r.blanco && r.hue == h);
                    return Semantics(
                      button: true,
                      label: c[0] as String,
                      child: GestureDetector(
                        onTap: () => h < 0 ? r.ponerBlanco() : r.ponerHue(h),
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Center(
                            child: Transform.translate(
                              offset: Offset(0, on ? -2 : 0),
                              child: Transform.scale(
                                scale: on ? 1.12 : 1,
                                child: Image.asset(img('cuadrado_color_${c[0]}.png'), width: 26),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                SizedBox(width: 78, child: Text('BRILLO', style: ps(8))),
                const SizedBox(width: 10),
                Expanded(
                  child: Barra(
                    min: 5,
                    max: 100,
                    valor: r.brillo.toDouble(),
                    cambio: (v) => r.ponerBrillo(v.round()),
                    perilla: cRojo,
                    relleno: cRojo,
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                SizedBox(width: 78, child: Text('VELOCIDAD', style: ps(8))),
                const SizedBox(width: 10),
                Expanded(
                  child: Barra(
                    min: 1,
                    max: 10,
                    valor: r.velLuz.toDouble(),
                    cambio: (v) => r.ponerVelLuz(v.round()),
                    perilla: cRojo,
                    relleno: cRojo,
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 10),
          Marco(
            archivo: 'panel_modo_fiesta.png',
            padding: const EdgeInsets.fromLTRB(28, 26, 28, 20),
            child: Row(children: [
              Image.asset(img('estrella_icono.png'), width: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('MODO FIESTA', style: ps(10, cRojoTit)),
                  const SizedBox(height: 3),
                  Text('Luces y brazos bailan juntos', style: vt(17)),
                ]),
              ),
              Interruptor(valor: r.fiesta, cambio: r.ponerFiesta),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

// =====================================================================
//  AJUSTES
// =====================================================================
class PantallaAjustes extends StatefulWidget {
  const PantallaAjustes({super.key});
  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  late final TextEditingController _nombre = TextEditingController(text: Muneco.i.nombre);

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  // Mantener presionado el nombre (arriba a la derecha) abre la actualización.
  Future<void> _actualizar() async {
    final r = Muneco.i;
    if (!r.conectado) {
      _aviso('Primero conecta el muñeco.');
      return;
    }
    final res = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    final bytes = res?.files.single.bytes;
    if (bytes == null || !mounted) return;
    final avance = ValueNotifier<double>(0);
    final texto = ValueNotifier<String>('Preparando…');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: cCrema,
        title: Text('ACTUALIZANDO', style: ps(11, cRojoTit)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ValueListenableBuilder<double>(
            valueListenable: avance,
            builder: (_, v, __) => LinearProgressIndicator(value: v, color: cRojo, backgroundColor: Colors.white),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<String>(valueListenable: texto, builder: (_, t, __) => Text(t, style: vt(20))),
          const SizedBox(height: 6),
          Text('No cierres la app ni apagues el muñeco.', style: vt(16)),
        ]),
      ),
    );
    String fin;
    try {
      await r.actualizar(bytes, (a, t) {
        avance.value = a;
        texto.value = t;
      });
      fin = '¡Listo! El muñeco se reinicia y se vuelve a conectar solo.';
    } catch (e) {
      fin = 'No se pudo actualizar: $e';
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    _aviso(fin);
  }

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Widget _fila(String nombre, double min, double max, int valor, String texto, ValueChanged<double> cambio) => Row(children: [
        SizedBox(width: 76, child: Text(nombre, style: ps(7).copyWith(height: 1.5))),
        const SizedBox(width: 10),
        Expanded(child: Barra(min: min, max: max, valor: valor.toDouble(), cambio: cambio, perilla: cOro, relleno: cOro)),
        SizedBox(width: 40, child: Text(texto, textAlign: TextAlign.right, softWrap: false, style: vt(19))),
      ]);

  @override
  Widget build(BuildContext context) {
    final r = Muneco.i;
    return Stack(children: [
      EstadoChico(alMantener: _actualizar),
      Positioned(
        left: 20,
        top: 104,
        width: 350,
        child: Column(children: [
          // BRAZOS
          Marco(
            archivo: 'panel_astas_dorado.png',
            padding: const EdgeInsets.fromLTRB(34, 40, 34, 36),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Image.asset(img('menu_control.png'), width: 28),
                const SizedBox(width: 10),
                Text('BRAZOS', style: ps(11, const Color(0xFF8A5A0B))),
              ]),
              const SizedBox(height: 12),
              _fila('VELOCIDAD', 50, 150, r.velMov, '${r.velMov}%', (v) => r.ponerVelMov(v.round())),
              const SizedBox(height: 8),
              _fila('PAUSA EN AUTO', 1, 10, r.pausa, '${r.pausa} s', (v) => r.ponerPausa(v.round())),
            ]),
          ),
          const SizedBox(height: 8),
          // NOMBRE
          Marco(
            archivo: 'panel_nariz_rojo.png',
            padding: const EdgeInsets.fromLTRB(32, 30, 32, 26),
            child: Row(children: [
              Image.asset(img('icono_jugador.png'), width: 26, filterQuality: FilterQuality.none),
              const SizedBox(width: 8),
              Text('NOMBRE', style: ps(10, cRojoTit)),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: TextField(
                    controller: _nombre,
                    onSubmitted: r.ponerNombre,
                    onChanged: r.ponerNombre,
                    maxLength: 12,
                    style: vt(22),
                    decoration: InputDecoration(
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFFFBE7CF),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFF8A5A2B), width: 3)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: cRojo, width: 3)),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          // CONEXIÓN
          Marco(
            archivo: 'panel_modo_fiesta.png',
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
            child: Row(children: [
              const Icon(Icons.bluetooth, color: Color(0xFF1F5FBF), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: BotonPixel(
                  texto: 'BUSCAR MUÑECO',
                  alto: 38,
                  letra: 7,
                  fondo: cRojo,
                  sombra: cRojoOsc,
                  color: cCrema,
                  alTocar: r.buscarDeNuevo,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BotonPixel(texto: 'OLVIDAR', alto: 38, letra: 7, alTocar: r.olvidar),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

// =====================================================================
//  CUIDADOS
// =====================================================================
class PantallaCuidados extends StatelessWidget {
  const PantallaCuidados({super.key});

  static const puntos = [
    ['No mover los brazos con la mano.', 'El motor se fuerza y se rompe.'],
    ['No dejarlo caer.', 'Se rompen piezas o se sueltan cables.'],
    ['No dejarlo al sol ni dentro de un carro.', 'El calor deforma el plástico y daña la pila.'],
    ['No dejarlo encendido siempre.', 'Apágalo con el switch al terminar.'],
    ['No mojarlo.', 'Las placas hacen corto y se queman.'],
    ['No tirarlo a la basura.', 'La pila contamina y puede incendiarse.'],
  ];

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned(
        left: 29,
        top: 40,
        width: 332,
        child: Text(
          'CUIDA TU MUÑECO',
          textAlign: TextAlign.center,
          style: ps(12, cCrema).copyWith(shadows: const [Shadow(color: cRojoOsc, offset: Offset(0, 3))]),
        ),
      ),
      Positioned(
        left: 29,
        top: 80,
        width: 332,
        child: Column(children: [
          for (final p in puntos) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
              decoration: BoxDecoration(
                color: cCrema,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cCafeBorde, width: 3),
                boxShadow: const [
                  BoxShadow(color: cRojo, spreadRadius: 3),
                  BoxShadow(color: Color(0x73000000), offset: Offset(0, 5), spreadRadius: 3),
                ],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: cRojo, borderRadius: BorderRadius.circular(6)),
                  child: Text('NO', style: ps(9, cCrema)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p[0], style: vt(19, cCafeBorde)),
                    const SizedBox(height: 2),
                    Text('→ ${p[1]}', style: vt(16, cVerde)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: cRojo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cOro, width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0xFF6E120F), spreadRadius: 3),
                BoxShadow(color: Color(0x73000000), offset: Offset(0, 5), spreadRadius: 3),
              ],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SI ALGO SALE MAL', style: ps(9, const Color(0xFFFFE08A))),
              const SizedBox(height: 6),
              Text(
                'Apaga el switch, desconecta el cable y avisa a un adulto. Si sale humo, aléjate y no le eches agua.',
                style: vt(18, cCrema).copyWith(height: 1.1),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }
}
