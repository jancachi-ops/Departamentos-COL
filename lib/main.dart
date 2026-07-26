import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main(List<String> args) {
  runApp(MyApp());
}

// =====================================================
// DISEÑO 3: "RADAR COLOMBIA"
// Panel de datos tipo instrumento de monitoreo: cifras en
// tipografía monoespaciada (como un tablero meteorológico),
// un punto "en vivo" pulsante en cada tarjeta, y una
// cuadrícula tenue de fondo como papel de gráfico técnico.
// =====================================================

const Color bgPanel = Color(0xFFF4F7FA);
const Color tintaOscura = Color(0xFF1B2430);
const Color azulRadar = Color(0xFF1868DB);
const Color naranjaAlerta = Color(0xFFFF7A33);
const Color lineaGrid = Color(0xFFD8DEE5);

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Radar Colombia",
      theme: ThemeData(scaffoldBackgroundColor: bgPanel),
      home: PantallaLista(),
    );
  }
}

const double ANCHO_MAXIMO_CONTENIDO = 480;

Widget _contenidoLimitado(Widget hijo) {
  return Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: ANCHO_MAXIMO_CONTENIDO),
      child: hijo,
    ),
  );
}

// Fondo tipo papel de gráfico: cuadrícula tenue de líneas.
class FondoCuadricula extends StatelessWidget {
  final Widget child;
  const FondoCuadricula({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: _PintorCuadricula())),
        child,
      ],
    );
  }
}

class _PintorCuadricula extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineaGrid
      ..strokeWidth = 1;
    const paso = 24.0;
    for (double x = 0; x < size.width; x += paso) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += paso) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Punto "en vivo" con pulso animado.
class PuntoEnVivo extends StatefulWidget {
  final Color color;
  const PuntoEnVivo({Key? key, this.color = azulRadar}) : super(key: key);
  @override
  State<PuntoEnVivo> createState() => _PuntoEnVivoState();
}

class _PuntoEnVivoState extends State<PuntoEnVivo>
    with SingleTickerProviderStateMixin {
  late AnimationController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador =
        AnimationController(duration: Duration(milliseconds: 1400), vsync: this)
          ..repeat();
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) {
        final valor = _controlador.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 14 + (valor * 10),
              height: 14 + (valor * 10),
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withOpacity((1 - valor) * 0.4)),
            ),
            Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: widget.color)),
          ],
        );
      },
    );
  }
}

// =====================================================
// MODELO Y SERVICIOS
// =====================================================

class Departamento {
  final int id;
  final String nombre;
  final String capital;
  final int municipios;
  final String descripcion;
  final int regionId;

  Departamento({
    required this.id,
    required this.nombre,
    required this.capital,
    required this.municipios,
    required this.descripcion,
    required this.regionId,
  });

  factory Departamento.fromJson(Map<String, dynamic> json) {
    return Departamento(
      id: json["id"] ?? 0,
      nombre: json["name"] ?? "",
      capital: json["cityCapital"] != null
          ? (json["cityCapital"]["name"] ?? "")
          : "",
      municipios: json["municipalities"] ?? 0,
      descripcion: json["description"] ?? "",
      regionId: json["regionId"] ?? 0,
    );
  }
}

class ServicioDatos {
  static const String apiKeyClima = "ab03f85822c986649f50bcd1a1cfb259";

  static Future<List<Departamento>> obtenerDepartamentos() async {
    final url = Uri.parse("https://api-colombia.com/api/v1/Department");
    final respuesta = await http.get(url);
    if (respuesta.statusCode == 200) {
      final List datos = jsonDecode(respuesta.body);
      final lista = datos.map((d) => Departamento.fromJson(d)).toList();
      lista.sort((a, b) => a.nombre.compareTo(b.nombre));
      return lista;
    } else {
      throw Exception("No se pudieron cargar los departamentos");
    }
  }

  static Future<Map<String, dynamic>> obtenerClima(String ciudad) async {
    final nombreLimpio = ciudad.replaceAll("D.C.", "").trim();
    final url = Uri.parse(
      "https://api.openweathermap.org/data/2.5/weather?q=${Uri.encodeComponent(nombreLimpio)},co&appid=$apiKeyClima&units=metric",
    );
    final respuesta = await http.get(url);
    if (respuesta.statusCode == 200) {
      final datos = jsonDecode(respuesta.body);
      return {
        "temperatura": datos["main"]["temp"],
        "humedad": datos["main"]["humidity"]
      };
    } else {
      throw Exception("Clima no disponible");
    }
  }

  static Future<String?> obtenerResumenWikipedia(
      String nombreDepartamento) async {
    final candidatos = [
      nombreDepartamento,
      "$nombreDepartamento (Colombia)",
      "Departamento de $nombreDepartamento"
    ];
    for (final candidato in candidatos) {
      try {
        final url = Uri.parse(
          "https://es.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(candidato.replaceAll(' ', '_'))}",
        );
        final respuesta = await http.get(url);
        if (respuesta.statusCode == 200) {
          final datos = jsonDecode(respuesta.body);
          final tipo = datos["type"];
          final extracto = datos["extract"];
          final esValido = tipo != "disambiguation" &&
              extracto != null &&
              extracto.toString().trim().isNotEmpty;
          if (esValido) return extracto;
        }
      } catch (error) {
        print(error);
      }
    }
    return null;
  }
}

// =====================================================
// PANTALLA LISTA
// =====================================================

class PantallaLista extends StatefulWidget {
  const PantallaLista({Key? key}) : super(key: key);
  @override
  State<PantallaLista> createState() => _PantallaListaState();
}

class _PantallaListaState extends State<PantallaLista> {
  List<Departamento> departamentos = [];
  bool cargando = true;
  bool error = false;

  @override
  void initState() {
    super.initState();
    cargarDepartamentos();
  }

  Future<void> cargarDepartamentos() async {
    try {
      final lista = await ServicioDatos.obtenerDepartamentos();
      setState(() {
        departamentos = lista;
        cargando = false;
      });
    } catch (e) {
      setState(() {
        error = true;
        cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgPanel,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: Row(
          children: [
            PuntoEnVivo(),
            SizedBox(width: 10),
            Text("RADAR COLOMBIA",
                style: TextStyle(
                    color: tintaOscura,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    letterSpacing: 0.5)),
          ],
        ),
        bottom: PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Container(height: 1, color: lineaGrid)),
      ),
      body: FondoCuadricula(
        child: _contenidoLimitado(
          cargando
              ? Center(child: CircularProgressIndicator(color: azulRadar))
              : error
                  ? Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.signal_wifi_off,
                                size: 44, color: naranjaAlerta),
                            SizedBox(height: 12),
                            Text("SEÑAL PERDIDA",
                                style: TextStyle(
                                    color: tintaOscura,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1)),
                            SizedBox(height: 4),
                            Text("No se pudo conectar con el servidor.",
                                style: TextStyle(
                                    color: tintaOscura.withOpacity(0.6),
                                    fontSize: 12)),
                            SizedBox(height: 16),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: azulRadar,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4))),
                              onPressed: () {
                                setState(() {
                                  cargando = true;
                                  error = false;
                                });
                                cargarDepartamentos();
                              },
                              child: Text("RECONECTAR"),
                            ),
                          ],
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: EdgeInsets.all(14),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.05,
                      ),
                      itemCount: departamentos.length,
                      itemBuilder: (context, index) {
                        final dep = departamentos[index];
                        return GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (context) =>
                                    PantallaDetalle(departamento: dep)),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: lineaGrid),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black.withOpacity(0.03),
                                    blurRadius: 4,
                                    offset: Offset(0, 2))
                              ],
                            ),
                            padding: EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                        "DPT-${dep.id.toString().padLeft(2, '0')}",
                                        style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 9,
                                            color:
                                                tintaOscura.withOpacity(0.4))),
                                    PuntoEnVivo(color: azulRadar),
                                  ],
                                ),
                                Spacer(),
                                Text(
                                  dep.nombre.toUpperCase(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: tintaOscura,
                                      letterSpacing: 0.2),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  dep.capital,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      color: azulRadar,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ),
    );
  }
}

// =====================================================
// PANTALLA DETALLE
// =====================================================

class PantallaDetalle extends StatefulWidget {
  final Departamento departamento;
  const PantallaDetalle({Key? key, required this.departamento})
      : super(key: key);
  @override
  State<PantallaDetalle> createState() => _PantallaDetalleState();
}

class _PantallaDetalleState extends State<PantallaDetalle> {
  bool cargandoClima = true;
  String temperatura = "--";
  String humedad = "--";
  bool cargandoHistoria = true;
  String historia = "";

  @override
  void initState() {
    super.initState();
    cargarClima();
    cargarHistoria();
  }

  Future<void> cargarClima() async {
    try {
      final datos =
          await ServicioDatos.obtenerClima(widget.departamento.capital);
      setState(() {
        temperatura = "${datos["temperatura"].toStringAsFixed(1)}";
        humedad = "${datos["humedad"]}";
        cargandoClima = false;
      });
    } catch (e) {
      setState(() {
        temperatura = "N/D";
        humedad = "N/D";
        cargandoClima = false;
      });
    }
  }

  Future<void> cargarHistoria() async {
    final resumen =
        await ServicioDatos.obtenerResumenWikipedia(widget.departamento.nombre);
    setState(() {
      historia = (resumen != null && resumen.trim().isNotEmpty)
          ? resumen
          : widget.departamento.descripcion;
      cargandoHistoria = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dep = widget.departamento;

    return Scaffold(
      backgroundColor: bgPanel,
      body: FondoCuadricula(
        child: _contenidoLimitado(
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: Colors.white,
                  padding: EdgeInsets.fromLTRB(20, 50, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child:
                                  Icon(Icons.arrow_back, color: tintaOscura)),
                          Spacer(),
                          PuntoEnVivo(color: azulRadar),
                          SizedBox(width: 6),
                          Text("EN VIVO",
                              style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10,
                                  color: azulRadar,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                      SizedBox(height: 16),
                      Text("DPT-${dep.id.toString().padLeft(2, '0')}",
                          style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: tintaOscura.withOpacity(0.4))),
                      Text(dep.nombre.toUpperCase(),
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: tintaOscura,
                              letterSpacing: 0.3)),
                    ],
                  ),
                ),
                Container(height: 1, color: lineaGrid),
                Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: _lectura(
                                  "TEMP",
                                  cargandoClima ? "--" : temperatura,
                                  "°C",
                                  azulRadar)),
                          SizedBox(width: 10),
                          Expanded(
                              child: _lectura(
                                  "HUM",
                                  cargandoClima ? "--" : humedad,
                                  "%",
                                  naranjaAlerta)),
                        ],
                      ),
                      SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                              child: _lectura(
                                  "CAPITAL", dep.capital, "", tintaOscura)),
                          SizedBox(width: 10),
                          Expanded(
                              child: _lectura("MUNICIPIOS",
                                  dep.municipios.toString(), "", tintaOscura)),
                        ],
                      ),
                      SizedBox(height: 24),
                      Text("REGISTRO",
                          style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: tintaOscura.withOpacity(0.5),
                              letterSpacing: 1)),
                      SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: lineaGrid),
                            borderRadius: BorderRadius.circular(6)),
                        child: cargandoHistoria
                            ? Center(
                                child:
                                    CircularProgressIndicator(color: azulRadar))
                            : Text(
                                historia.isNotEmpty
                                    ? historia
                                    : "Sin datos registrados para este departamento.",
                                style: TextStyle(
                                    fontSize: 14,
                                    height: 1.6,
                                    color: tintaOscura.withOpacity(0.8)),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _lectura(String etiqueta, String valor, String unidad, Color color) {
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: lineaGrid),
          borderRadius: BorderRadius.circular(6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(etiqueta,
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  color: tintaOscura.withOpacity(0.45),
                  letterSpacing: 0.5)),
          SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(valor,
                  style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: color)),
              if (unidad.isNotEmpty)
                Text(unidad,
                    style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: color.withOpacity(0.6))),
            ],
          ),
        ],
      ),
    );
  }
}
