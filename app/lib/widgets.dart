// Piezas de diseño compartidas por las pantallas.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'ble.dart';

const cRojo = Color(0xFFC8342B);
const cRojoOsc = Color(0xFF6E1712);
const cRojoTit = Color(0xFF8E1A16);
const cCrema = Color(0xFFF3E6C8);
const cCafe = Color(0xFF3B1A0E);
const cCafeBorde = Color(0xFF2A1A0E);
const cMarino = Color(0xFF14213D);
const cOro = Color(0xFFE9B949);
const cVerde = Color(0xFF1F5E3B);
const cVerdeOsc = Color(0xFF0F3320);

String img(String n) => 'assets/img/$n';

TextStyle ps(double size, [Color color = cCafe]) =>
    TextStyle(fontFamily: 'PressStart', fontSize: size, color: color, height: 1.3);
TextStyle vt(double size, [Color color = cCafe]) =>
    TextStyle(fontFamily: 'VT323', fontSize: size, color: color, height: 1.05);

/// Adapta el diseño (390 x 844) a cualquier pantalla:
/// - el fondo llena TODA la pantalla, incluso detrás de la barra de estado;
/// - el contenido se escala sin deformarse (centrado a lo ancho, pegado arriba);
/// - el menú queda siempre pegado abajo.
class Lienzo extends StatelessWidget {
  final String fondo;
  final Widget child;
  final Widget menu;
  const Lienzo({super.key, required this.fondo, required this.child, required this.menu});

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final h = box.maxHeight - pad.top - pad.bottom;
      final s = math.min(w / 390, h / 844);
      final cw = w / s, ch = h / s; // tamaño del lienzo en "puntos de diseño"
      return Stack(children: [
        Positioned.fill(child: Image.asset(img(fondo), fit: BoxFit.fill)),
        Positioned(
          left: 0,
          right: 0,
          top: pad.top,
          bottom: pad.bottom,
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: cw,
              height: ch,
              child: Stack(children: [
                // Arriba se pega al borde superior; si la pantalla es más alta, el espacio extra queda antes del menú.
                Positioned(left: (cw - 390) / 2, top: 0, width: 390, height: 844, child: child),
                Positioned(left: (cw - 390) / 2, width: 390, bottom: 0, height: 66, child: Stack(children: [menu])),
              ]),
            ),
          ),
        ),
      ]);
    });
  }
}

/// Fondo de imagen estirado a todo el lienzo.
class Fondo extends StatelessWidget {
  final String archivo;
  const Fondo(this.archivo, {super.key});
  @override
  Widget build(BuildContext context) =>
      Positioned.fill(child: Image.asset(img(archivo), fit: BoxFit.fill));
}

/// Tarjeta con marco de imagen (los marcos con nieve).
class Marco extends StatelessWidget {
  final String archivo;
  final EdgeInsets padding;
  final Widget child;
  const Marco({super.key, required this.archivo, required this.padding, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        image: DecorationImage(image: AssetImage(img(archivo)), fit: BoxFit.fill),
      ),
      child: child,
    );
  }
}

/// Switch ON / OFF con las imágenes del diseño.
class Interruptor extends StatelessWidget {
  final bool valor;
  final ValueChanged<bool> cambio;
  const Interruptor({super.key, required this.valor, required this.cambio});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => cambio(!valor),
      child: SizedBox(
        width: 66,
        height: 30,
        child: Image.asset(img(valor ? 'switch_verde_ON.png' : 'switch_amarillo_OFF.png'), fit: BoxFit.contain),
      ),
    );
  }
}

/// Barra deslizable de estilo pixel.
class Barra extends StatelessWidget {
  final double min, max, valor;
  final ValueChanged<double> cambio;
  final Color perilla;
  final Gradient? arcoiris; // para la barra de color
  final Color? relleno; // parte llena a la izquierda
  const Barra({
    super.key,
    required this.min,
    required this.max,
    required this.valor,
    required this.cambio,
    this.perilla = cRojo,
    this.arcoiris,
    this.relleno,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final frac = ((valor - min) / (max - min)).clamp(0.0, 1.0);
      void mover(double x) => cambio(min + (x / w).clamp(0.0, 1.0) * (max - min));
      final pista = arcoiris ??
          LinearGradient(colors: [
            relleno ?? cCrema,
            relleno ?? cCrema,
            cCrema,
            cCrema,
          ], stops: [0, frac, frac, 1]);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => mover(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => mover(d.localPosition.dx),
        child: SizedBox(
          height: 30,
          child: Stack(alignment: Alignment.centerLeft, clipBehavior: Clip.none, children: [
            Container(
              height: 16,
              decoration: BoxDecoration(
                gradient: pista,
                border: Border.all(color: cCafe, width: 3),
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            Positioned(
              left: frac * (w - 22),
              child: arcoiris != null
                  ? Container(
                      width: 14,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                          color: cCrema, border: Border.all(color: cCafe, width: 3), borderRadius: BorderRadius.circular(3)),
                    )
                  : Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(color: perilla, shape: BoxShape.circle, border: Border.all(color: cCafe, width: 3)),
                    ),
            ),
          ]),
        ),
      );
    });
  }
}

/// Botón de texto estilo pixel (verde, o amarillo cuando está elegido).
class BotonPixel extends StatelessWidget {
  final String texto;
  final bool elegido;
  final VoidCallback alTocar;
  final double alto, letra;
  final Color? fondo, sombra, color;
  const BotonPixel({
    super.key,
    required this.texto,
    required this.alTocar,
    this.elegido = false,
    this.alto = 36,
    this.letra = 6,
    this.fondo,
    this.sombra,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final bg = fondo ?? (elegido ? const Color(0xFFF2B731) : cVerde);
    final sh = sombra ?? (elegido ? const Color(0xFFB07A12) : cVerdeOsc);
    final fg = color ?? (elegido ? cCafe : cCrema);
    return GestureDetector(
      onTap: alTocar,
      child: Container(
        height: alto,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cCafeBorde, width: 3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: sh, width: 4))),
            child: Text(texto, textAlign: TextAlign.center, style: ps(letra, fg)),
          ),
        ),
      ),
    );
  }
}

/// Indicador pequeño "● Muñeco" arriba a la derecha (mantenerlo presionado en Ajustes = actualizar).
class EstadoChico extends StatelessWidget {
  final VoidCallback? alMantener;
  const EstadoChico({super.key, this.alMantener});
  @override
  Widget build(BuildContext context) {
    final r = Muneco.i;
    final color = r.conectado ? const Color(0xFF3DDC84) : (r.estado == Estado.desconectado ? const Color(0xFFFF5A4E) : cOro);
    final texto = switch (r.estado) {
      Estado.conectado => r.nombre,
      Estado.buscando => 'Buscando…',
      Estado.conectando => 'Conectando…',
      Estado.desconectado => 'Sin conexión',
    };
    return Positioned(
      right: 28,
      top: 76,
      child: GestureDetector(
        onTap: r.conectado ? null : r.conectar,
        onLongPress: alMantener,
        child: Row(children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, boxShadow: [BoxShadow(color: color, blurRadius: 6)]),
          ),
          const SizedBox(width: 6),
          Text(texto, style: vt(20, cCrema)),
        ]),
      ),
    );
  }
}

/// Menú de abajo: Control, Luces, Ajustes, Cuidados.
class Menu extends StatelessWidget {
  final int actual;
  final ValueChanged<int> ir;
  const Menu({super.key, required this.actual, required this.ir});
  static const iconos = ['menu_control.png', 'menu_luces.png', 'menu_ajustes.png', 'menu_cuidados.png'];
  static const nombres = ['Control', 'Luces', 'Ajustes', 'Cuidados'];

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 10,
      right: 10,
      bottom: 8,
      height: 50,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: cMarino,
          border: Border.all(color: cOro, width: 3),
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(color: Color(0xFF6E120F), spreadRadius: 3),
            BoxShadow(color: Color(0x73000000), offset: Offset(0, 6)),
          ],
        ),
        child: Row(children: [
          for (int k = 0; k < 4; k++) ...[
            if (k > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                label: nombres[k],
                button: true,
                child: GestureDetector(
                  onTap: () => ir(k),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: k == actual ? cCrema : const Color(0xFF22304F),
                      border: Border.all(color: k == actual ? cRojo : const Color(0xFF0D1730), width: 2),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Image.asset(img(iconos[k]), height: 26),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Flecha para subir o bajar un brazo. Brilla cuando es la posición actual.
class Flecha extends StatefulWidget {
  final String imagen;
  final bool activa;
  final String etiqueta;
  final VoidCallback alTocar;
  const Flecha({super.key, required this.imagen, required this.activa, required this.etiqueta, required this.alTocar});
  @override
  State<Flecha> createState() => _FlechaState();
}

class _FlechaState extends State<Flecha> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.activa ? 1.3 : 0.8; // brillo de la imagen
    return Semantics(
      label: widget.etiqueta,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _abajo = true),
        onTapUp: (_) => setState(() => _abajo = false),
        onTapCancel: () => setState(() => _abajo = false),
        onTap: widget.alTocar,
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: Center(
            child: AnimatedScale(
              scale: _abajo ? 0.92 : 1,
              duration: const Duration(milliseconds: 80),
              child: Container(
                decoration: widget.activa
                    ? BoxDecoration(boxShadow: [BoxShadow(color: cOro.withOpacity(0.55), blurRadius: 10)], borderRadius: BorderRadius.circular(14))
                    : null,
                child: ColorFiltered(
                  colorFilter: ColorFilter.matrix([b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]),
                  child: Image.asset(img(widget.imagen), width: 70),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
