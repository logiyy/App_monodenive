// Conexión Bluetooth (BLE) con el muñeco de nieve y estado compartido de la app.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Mismos UUID que el programa de la ESP32 (muneco_ble.ino)
final Guid uuidServicio = Guid('c0de0001-4d55-4e45-8000-000000000001');
final Guid uuidOrdenes = Guid('c0de0002-4d55-4e45-8000-000000000001');
final Guid uuidOta = Guid('c0de0003-4d55-4e45-8000-000000000001');
final Guid uuidEstado = Guid('c0de0005-4d55-4e45-8000-000000000001');

enum Estado { desconectado, buscando, conectando, conectado }

/// Las 4 posturas del muñeco (una imagen para cada una).
enum Postura {
  normal('muneco_normal.png'), // los dos brazos arriba
  abajo('muneco_abajo.png'), // los dos brazos abajo
  izquierda('muneco_izquierda_arriba.png'), // solo el izquierdo arriba
  derecha('muneco_derecha_arriba.png'); // solo el derecho arriba

  final String imagen;
  const Postura(this.imagen);
}

class Muneco extends ChangeNotifier {
  Muneco._();
  static final Muneco i = Muneco._();

  // ---------- Estado de conexión ----------
  Estado estado = Estado.desconectado;
  bool get conectado => estado == Estado.conectado;
  BluetoothDevice? _dispositivo;
  BluetoothCharacteristic? _chOrdenes, _chOta, _chEstado;
  StreamSubscription? _subConexion, _subScan, _subEstado;
  bool _olvidado = false;
  Timer? _reintento;

  // ---------- Brazos ----------
  bool izqArriba = true; // "izquierdo" y "derecho" como se ve el muñeco de frente
  bool derArriba = true;
  bool automatico = false;
  DateTime _tocadoBrazos = DateTime(2000); // para que la imagen no "brinque" al tocar

  Postura get postura {
    if (izqArriba && derArriba) return Postura.normal;
    if (!izqArriba && !derArriba) return Postura.abajo;
    return izqArriba ? Postura.izquierda : Postura.derecha;
  }

  // ---------- Luces ----------
  static const modos = ['FIJO', 'PARPADEO', 'ARCOÍRIS', 'NIEVE'];
  bool tiraOn = true;
  int modo = 0; // 0 fijo, 1 parpadeo, 2 arcoíris, 3 nieve
  int hue = 200; // 0..359
  bool blanco = false;
  int brillo = 40; // 5..100 %
  int velLuz = 5; // 1..10
  bool fiesta = false;

  // ---------- Ajustes ----------
  String nombre = 'Muñeco';
  int velMov = 100; // 50..150 %
  int pausa = 3; // 1..10 s
  bool _ajustesLeidos = false; // la primera vez que llega el estado, se toman los ajustes de la ESP32

  SharedPreferences? _prefs;

  Future<void> iniciar() async {
    final p = await SharedPreferences.getInstance();
    _prefs = p;
    nombre = p.getString('nombre') ?? nombre;
    notifyListeners();
    await conectar();
  }

  void _guardar() => _prefs?.setString('nombre', nombre);

  void _cambiar(Estado e) {
    estado = e;
    notifyListeners();
  }

  // =====================================================================
  //  CONECTAR
  // =====================================================================
  Future<bool> _permisos() async {
    final r = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final scan = r[Permission.bluetoothScan];
    final con = r[Permission.bluetoothConnect];
    // En Android 11 o menos los permisos de Bluetooth no existen y salen como concedidos o restringidos.
    return (scan == null || scan.isGranted || scan.isRestricted || scan.isLimited) &&
        (con == null || con.isGranted || con.isRestricted || con.isLimited);
  }

  Future<void> conectar() async {
    if (estado == Estado.buscando || estado == Estado.conectando || conectado) return;
    _olvidado = false;
    _reintento?.cancel();
    if (!await _permisos()) return;
    try {
      if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
        await FlutterBluePlus.turnOn();
      }
    } catch (_) {}

    _cambiar(Estado.buscando);
    final completer = Completer<BluetoothDevice?>();
    await _subScan?.cancel();
    // Se busca sin filtro y se reconoce al muñeco por su servicio o por su nombre:
    // algunos celulares fallan con el filtro y no encuentran nada.
    _subScan = FlutterBluePlus.scanResults.listen((lista) {
      for (final r in lista) {
        final esMuneco = r.advertisementData.serviceUuids.contains(uuidServicio) ||
            r.advertisementData.advName == 'Muneco' ||
            r.device.platformName == 'Muneco';
        if (esMuneco && !completer.isCompleted) completer.complete(r.device);
      }
    });
    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 12), androidScanMode: AndroidScanMode.lowLatency);
    } catch (_) {}
    final encontrado = await completer.future.timeout(const Duration(seconds: 13), onTimeout: () => null);
    await _subScan?.cancel();
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}

    if (encontrado == null) {
      _cambiar(Estado.desconectado);
      _programarReintento();
      return;
    }
    await _conectarA(encontrado);
  }

  Future<void> _conectarA(BluetoothDevice d) async {
    _cambiar(Estado.conectando);
    try {
      await d.connect(timeout: const Duration(seconds: 15), autoConnect: false);
      try {
        await d.requestMtu(247);
      } catch (_) {}
      final servicios = await d.discoverServices();
      _chOrdenes = null;
      _chOta = null;
      _chEstado = null;
      for (final s in servicios) {
        if (s.uuid != uuidServicio) continue;
        for (final c in s.characteristics) {
          if (c.uuid == uuidOrdenes) _chOrdenes = c;
          if (c.uuid == uuidOta) _chOta = c;
          if (c.uuid == uuidEstado) _chEstado = c;
        }
      }
      if (_chOrdenes == null || _chEstado == null) throw Exception('No es el muñeco');
      _dispositivo = d;

      // Estado que manda la ESP32 cada 200 ms
      await _subEstado?.cancel();
      _subEstado = _chEstado!.onValueReceived.listen(_leerEstado);
      d.cancelWhenDisconnected(_subEstado!);
      await _chEstado!.setNotifyValue(true);

      await _subConexion?.cancel();
      _subConexion = d.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected) {
          _chOrdenes = null;
          _chOta = null;
          _chEstado = null;
          _pendientes.clear();
          automatico = false;
          fiesta = false;
          _cambiar(Estado.desconectado);
          _programarReintento();
        }
      });
      _ajustesLeidos = false;
      _cambiar(Estado.conectado);
    } catch (_) {
      try {
        await d.disconnect();
      } catch (_) {}
      _cambiar(Estado.desconectado);
      _programarReintento();
    }
  }

  void _programarReintento() {
    if (_olvidado) return;
    _reintento?.cancel();
    _reintento = Timer(const Duration(seconds: 6), conectar);
  }

  Future<void> olvidar() async {
    _olvidado = true;
    _reintento?.cancel();
    await _subConexion?.cancel();
    await _subEstado?.cancel();
    try {
      await _dispositivo?.disconnect();
    } catch (_) {}
    _dispositivo = null;
    _chOrdenes = null;
    _chOta = null;
    _chEstado = null;
    _pendientes.clear();
    automatico = false;
    fiesta = false;
    _cambiar(Estado.desconectado);
  }

  /// Vuelve a buscar al muñeco desde cero (botón BUSCAR MUÑECO).
  Future<void> buscarDeNuevo() async {
    await olvidar();
    await conectar();
  }

  // =====================================================================
  //  ESTADO QUE LLEGA DE LA ESP32 (14 bytes)
  //  'E', izq, der, auto, fiesta, tira, modo, hueAlto, hueBajo, blanco, brillo, velLuz, velMov, pausa
  // =====================================================================
  void _leerEstado(List<int> e) {
    if (e.length < 14 || e[0] != 69) return; // 'E'
    // Mientras el alumno acaba de tocar un brazo, se respeta lo que él puso.
    if (DateTime.now().difference(_tocadoBrazos).inMilliseconds > 600) {
      izqArriba = e[1] != 0;
      derArriba = e[2] != 0;
      automatico = e[3] != 0;
      fiesta = e[4] != 0;
    }
    if (!_ajustesLeidos) {
      _ajustesLeidos = true;
      tiraOn = e[5] != 0;
      modo = e[6].clamp(0, 3);
      hue = ((e[7] << 8) | e[8]).clamp(0, 359);
      blanco = e[9] != 0;
      brillo = e[10].clamp(5, 100);
      velLuz = e[11].clamp(1, 10);
      velMov = e[12].clamp(50, 150);
      pausa = e[13].clamp(1, 10);
    }
    notifyListeners();
  }

  // =====================================================================
  //  ENVIAR ÓRDENES (una a la vez; si se juntan, se manda la más nueva)
  // =====================================================================
  final Map<int, List<int>> _pendientes = {};
  bool _enviando = false;

  /// [clave] agrupa las órdenes: una nueva con la misma clave reemplaza a la vieja.
  void _enviar(List<int> bytes, {int? clave}) {
    if (_chOrdenes == null) return;
    _pendientes.remove(clave ?? bytes[0]); // la nueva queda al final de la fila
    _pendientes[clave ?? bytes[0]] = bytes;
    _vaciar();
  }

  Future<void> _vaciar() async {
    if (_enviando) return;
    _enviando = true;
    while (_pendientes.isNotEmpty && _chOrdenes != null) {
      final k = _pendientes.keys.first;
      final b = _pendientes.remove(k)!;
      try {
        await _chOrdenes!.write(b, withoutResponse: true);
      } catch (_) {}
    }
    _enviando = false;
  }

  // ---------- Brazos ----------
  /// Sube o baja un brazo (lado 0 = izquierdo, 1 = derecho). Apaga el modo automático.
  void brazo(int lado, bool arriba) {
    if (lado == 0) {
      izqArriba = arriba;
    } else {
      derArriba = arriba;
    }
    automatico = false;
    fiesta = false;
    _tocadoBrazos = DateTime.now();
    notifyListeners();
    _enviar([66, lado, arriba ? 1 : 0], clave: 1000 + lado); // 'B'
  }

  void ponerAutomatico(bool v) {
    automatico = v;
    fiesta = false;
    if (!v) {
      izqArriba = true; // al detenerlo, el muñeco regresa a la posición normal
      derArriba = true;
    }
    _tocadoBrazos = DateTime.now();
    notifyListeners();
    _enviar([65, v ? 1 : 0]); // 'A'
  }

  // ---------- Luces ----------
  void ponerTira(bool v) {
    tiraOn = v;
    _enviarLuces();
  }

  void ponerModo(int v) {
    modo = v.clamp(0, 3);
    if (fiesta) ponerFiesta(false);
    _enviarLuces();
  }

  void ponerHue(int v) {
    hue = v.clamp(0, 359);
    blanco = false;
    _enviarLuces();
  }

  void ponerBlanco() {
    blanco = true;
    _enviarLuces();
  }

  void ponerBrillo(int v) {
    brillo = v.clamp(5, 100);
    _enviarLuces();
  }

  void ponerVelLuz(int v) {
    velLuz = v.clamp(1, 10);
    _enviarLuces();
  }

  void _enviarLuces() {
    notifyListeners();
    _enviar([76, tiraOn ? 1 : 0, modo, hue >> 8, hue & 0xFF, blanco ? 1 : 0, brillo, velLuz]); // 'L'
  }

  void ponerFiesta(bool v) {
    fiesta = v;
    automatico = false;
    if (v) tiraOn = true;
    if (!v) {
      izqArriba = true;
      derArriba = true;
    }
    _tocadoBrazos = DateTime.now();
    notifyListeners();
    _enviar([70, v ? 1 : 0]); // 'F'
  }

  // ---------- Ajustes ----------
  void ponerNombre(String v) {
    nombre = v.trim().isEmpty ? 'Muñeco' : v.trim();
    _guardar();
    notifyListeners();
  }

  void ponerVelMov(int v) {
    velMov = v.clamp(50, 150);
    _enviarAjustes();
  }

  void ponerPausa(int v) {
    pausa = v.clamp(1, 10);
    _enviarAjustes();
  }

  void _enviarAjustes() {
    notifyListeners();
    _enviar([86, velMov, pausa]); // 'V'
  }

  // =====================================================================
  //  ACTUALIZAR EL PROGRAMA DEL MUÑECO (archivo .bin) POR BLUETOOTH
  // =====================================================================
  Future<void> actualizar(Uint8List bin, void Function(double avance, String texto) aviso) async {
    final ch = _chOta;
    final d = _dispositivo;
    if (ch == null || d == null) throw Exception('El muñeco no está conectado');
    _pendientes.clear();

    final respuestas = StreamController<String>.broadcast();
    await ch.setNotifyValue(true);
    final sub = ch.onValueReceived.listen((v) => respuestas.add(String.fromCharCodes(v)));
    Future<String> esperar(Duration t) => respuestas.stream.first.timeout(t, onTimeout: () => 'TIEMPO');

    try {
      aviso(0, 'Preparando…');
      final n = bin.length;
      final r1 = esperar(const Duration(seconds: 15));
      await ch.write([66, n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]); // 'B'
      if (await r1 != 'OK') throw Exception('El muñeco no aceptó la actualización');

      int mtu = 23;
      try {
        mtu = d.mtuNow;
      } catch (_) {}
      final int trozo = (mtu - 4).clamp(20, 240).toInt();
      for (int ini = 0; ini < n; ini += trozo) {
        final fin = (ini + trozo < n) ? ini + trozo : n;
        await ch.write([68, ...bin.sublist(ini, fin)]); // 'D'
        if ((ini ~/ trozo) % 20 == 0) aviso(ini / n, 'Enviando ${(ini * 100 / n).round()} %');
      }
      aviso(1, 'Terminando…');
      final r2 = esperar(const Duration(seconds: 20));
      await ch.write([69]); // 'E'
      if (await r2 != 'DONE') throw Exception('La actualización falló');
      aviso(1, '¡Listo! El muñeco se reinicia.');
    } finally {
      await sub.cancel();
      await respuestas.close();
    }
  }
}
