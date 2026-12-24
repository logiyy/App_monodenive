// Muñeco de nieve — app de control por Bluetooth.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ble.dart';
import 'pantallas.dart';
import 'widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // El fondo se dibuja también detrás de la barra de estado y la de navegación.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const AppMuneco());
}

class AppMuneco extends StatelessWidget {
  const AppMuneco({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Muñeco',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: cRojo),
        fontFamily: 'VT323',
        scaffoldBackgroundColor: cMarino,
      ),
      // Ignora el tamaño de letra que el alumno tenga puesto en su celular:
      // los textos quedan del tamaño del diseño y no se salen de sus marcos.
      // (El Lienzo ya escala todo el diseño 390 x 844 a la pantalla.)
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, boldText: false),
        child: child!,
      ),
      home: const Inicio(),
    );
  }
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _pestana = 0; // 0 Control, 1 Luces, 2 Ajustes, 3 Cuidados

  @override
  void initState() {
    super.initState();
    Muneco.i.addListener(_refrescar);
    Muneco.i.iniciar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Carga las 4 posturas del muñeco desde el inicio para que no parpadee al cambiar.
    for (final p in Postura.values) {
      precacheImage(AssetImage(img(p.imagen)), context);
    }
  }

  @override
  void dispose() {
    Muneco.i.removeListener(_refrescar);
    super.dispose();
  }

  void _refrescar() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Sin 'const' para que se redibujen cuando cambia el estado del muñeco.
    final pantallas = <Widget>[PantallaControl(), PantallaLuces(), PantallaAjustes(), PantallaCuidados()];
    const fondos = ['fondo_control.jpg', 'fondo.jpg', 'fondo.jpg', 'fondo.jpg'];
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Lienzo(
        fondo: fondos[_pestana],
        child: IndexedStack(index: _pestana, children: pantallas),
        menu: Menu(
          actual: _pestana,
          ir: (k) {
            FocusScope.of(context).unfocus(); // cierra el teclado si estaba escribiendo el nombre
            setState(() => _pestana = k);
          },
        ),
      ),
    );
  }
}
