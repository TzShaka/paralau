import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '/prefs_helper.dart';
import 'dart:math' as math;

class AsistenciasScreen extends StatefulWidget {
  const AsistenciasScreen({super.key});

  @override
  State<AsistenciasScreen> createState() => _AsistenciasScreenState();
}

class _AsistenciasScreenState extends State<AsistenciasScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _currentUserId;
  String? _currentUserName;
  bool _isLoadingAsistencias = false;
  List<Map<String, dynamic>> _misAsistencias = [];

  @override
  void initState() {
    super.initState();
    _getCurrentUserId();
  }

  // Obtener el ID del usuario actual
  Future<void> _getCurrentUserId() async {
    try {
      final userId = await PrefsHelper.getCurrentUserId();
      final userName = await PrefsHelper.getUserName();
      if (userId != null) {
        setState(() {
          _currentUserId = userId;
          _currentUserName = userName;
        });
        _cargarMisAsistencias();
      } else {
        _showSnackBar('No se pudo obtener el usuario actual', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error al obtener usuario: $e', isError: true);
    }
  }

  // Cargar mis asistencias
  Future<void> _cargarMisAsistencias() async {
    if (_currentUserId == null) return;

    setState(() {
      _isLoadingAsistencias = true;
      _misAsistencias.clear();
    });

    try {
      final QuerySnapshot snapshot = await _firestore
          .collection('asistencias')
          .where('studentId', isEqualTo: _currentUserId)
          .orderBy('timestamp', descending: true)
          .get();

      List<Map<String, dynamic>> asistenciasList = [];

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;

        // Si el documento ya tiene los datos del evento guardados
        if (data['eventName'] != null && data['eventDescription'] != null) {
          // Usar los datos ya guardados
          asistenciasList.add(data);
        } else if (data['eventId'] != null) {
          // Para asistencias antiguas, buscar los datos del evento
          try {
            final eventDoc = await _firestore
                .collection('events')
                .doc(data['eventId'])
                .get();

            if (eventDoc.exists) {
              final eventData = eventDoc.data() as Map<String, dynamic>;
              data['eventName'] =
                  data['eventName'] ?? eventData['name'] ?? 'Sin nombre';
              data['eventDescription'] =
                  data['eventDescription'] ?? eventData['description'] ?? '';
              data['eventDate'] = data['eventDate'] ?? eventData['date'];

              data['eventFacultad'] =
                  data['eventFacultad'] ?? eventData['facultad'] ?? '';
              data['eventCarrera'] =
                  data['eventCarrera'] ?? eventData['carrera'] ?? '';
            } else {
              data['eventName'] = 'Evento eliminado';
              data['eventDescription'] = '';
              data['eventDate'] = null;
              data['eventLocation'] = '';
              data['eventFacultad'] = '';
              data['eventCarrera'] = '';
            }
            asistenciasList.add(data);
          } catch (e) {
            print('Error obteniendo datos del evento: $e');
            data['eventName'] = 'Error cargando evento';
            data['eventDescription'] = '';
            data['eventDate'] = null;
            data['eventLocation'] = '';
            data['eventFacultad'] = '';
            data['eventCarrera'] = '';
            asistenciasList.add(data);
          }
        } else {
          // Asistencia sin eventId válido
          data['eventName'] = 'Sin evento';
          data['eventDescription'] = '';
          data['eventDate'] = null;
          data['eventLocation'] = '';
          data['eventFacultad'] = '';
          data['eventCarrera'] = '';
          asistenciasList.add(data);
        }
      }

      setState(() {
        _misAsistencias = asistenciasList;
      });

      _showSnackBar('Se cargaron ${_misAsistencias.length} asistencia(s)');
    } catch (e) {
      _showSnackBar('Error al cargar asistencias: $e', isError: true);
      print('Error detallado: $e');
    } finally {
      setState(() {
        _isLoadingAsistencias = false;
      });
    }
  }

  // Mostrar mensaje
  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Obtener color según categoría de investigación
  Color _getColorByCategoria(String? categoria) {
    if (categoria == null || categoria.isEmpty) return Colors.grey;

    // Usar un hash simple del string para generar colores consistentes
    final hash = categoria.hashCode;
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.indigo,
      Colors.pink,
      Colors.amber,
      Colors.cyan,
      Colors.lime,
    ];
    return colors[hash.abs() % colors.length];
  }

  // Obtener icono según categoría de investigación
  IconData _getIconByCategoria(String? categoria) {
    if (categoria == null || categoria.isEmpty) return Icons.help;

    final categoriaLower = categoria.toLowerCase();

    if (categoriaLower.contains('revisión') ||
        categoriaLower.contains('revision')) {
      return Icons.library_books;
    } else if (categoriaLower.contains('empírico') ||
        categoriaLower.contains('empirico')) {
      return Icons.science;
    } else if (categoriaLower.contains('innovación') ||
        categoriaLower.contains('innovacion') ||
        categoriaLower.contains('tecnológica') ||
        categoriaLower.contains('tecnologica')) {
      return Icons.lightbulb;
    } else if (categoriaLower.contains('narrativa')) {
      return Icons.auto_stories;
    } else if (categoriaLower.contains('descriptiv')) {
      return Icons.description;
    } else if (categoriaLower.contains('experimental')) {
      return Icons.biotech;
    } else if (categoriaLower.contains('teóric') ||
        categoriaLower.contains('teorico')) {
      return Icons.psychology;
    } else if (categoriaLower.contains('cualitativ')) {
      return Icons.forum;
    } else if (categoriaLower.contains('cuantitativ')) {
      return Icons.analytics;
    } else {
      return Icons.assignment;
    }
  }

  // Método para obtener estadísticas de las categorías
  Map<String, int> _getCategoriaStats() {
    final categoriasCount = <String, int>{};

    for (var asistencia in _misAsistencias) {
      final categoria =
          asistencia['categoria'] ??
          asistencia['tipoInvestigacion'] ?? // Compatibilidad con registros antiguos
          'Sin categoría';
      categoriasCount[categoria] = (categoriasCount[categoria] ?? 0) + 1;
    }

    return categoriasCount;
  }

  // Widget para crear un sello de asistencia
  Widget _buildSelloAsistencia(Map<String, dynamic> asistencia) {
    final timestamp = (asistencia['timestamp'] as Timestamp?)?.toDate();
    final categoria =
        asistencia['categoria'] ??
        asistencia['tipoInvestigacion'] ??
        'Sin categoría';
    final color = _getColorByCategoria(categoria);

    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withOpacity(0.8),
            color.withOpacity(0.6),
            color.withOpacity(0.4),
          ],
          stops: const [0.0, 0.7, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: color.withOpacity(0.8), width: 3),
      ),
      child: Stack(
        children: [
          // Patrón de fondo decorativo
          Positioned.fill(
            child: CustomPaint(
              painter: SelloPainter(color: color.withOpacity(0.2)),
            ),
          ),
          // Contenido del sello
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _getIconByCategoria(categoria),
                  color: Colors.white,
                  size: 24,
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.3),
                      offset: const Offset(1, 1),
                      blurRadius: 2,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (timestamp != null)
                  Text(
                    '${timestamp.day}/${timestamp.month}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      shadows: [
                        Shadow(
                          color: Colors.black54,
                          offset: Offset(0.5, 0.5),
                          blurRadius: 1,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          // Texto "ASISTENCIA" curvado
          Positioned.fill(child: CustomPaint(painter: TextoCurvadoPainter())),
        ],
      ),
    );
  }

  // Widget para mostrar la colección de sellos
  Widget _buildColeccionSellos() {
    if (_misAsistencias.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue.shade50, Colors.purple.shade50],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.workspace_premium,
                color: Colors.amber.shade600,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Text(
                'Mis Sellos de Asistencia',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 16),

          const SizedBox(height: 16),

          // Grid de sellos (máximo 12 visibles, luego paginación)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1,
            ),
            itemCount: _misAsistencias.length > 12
                ? 12
                : _misAsistencias.length,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () {
                  _mostrarDetallesSello(context, _misAsistencias[index]);
                },
                child: Hero(
                  tag: 'sello_${_misAsistencias[index]['id']}',
                  child: _buildSelloAsistencia(_misAsistencias[index]),
                ),
              );
            },
          ),

          // Indicador de más sellos si hay más de 12
          if (_misAsistencias.length > 12) ...[
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  // Aquí podrías navegar a una pantalla completa de sellos
                  _mostrarTodosLosSellos();
                },
                icon: const Icon(Icons.more_horiz),
                label: Text('Ver todos los ${_misAsistencias.length} sellos'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.blue.shade700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Obtener icono de logro según número de asistencias
  IconData _getAchievementIcon(int count) {
    if (count >= 20) return Icons.emoji_events;
    if (count >= 10) return Icons.star;
    if (count >= 5) return Icons.trending_up;
    return Icons.play_arrow;
  }

  // Obtener color de logro según número de asistencias
  Color _getAchievementColor(int count) {
    if (count >= 20) return Colors.amber;
    if (count >= 10) return Colors.purple;
    if (count >= 5) return Colors.green;
    return Colors.blue;
  }

  // Mostrar detalles del sello en un diálogo
  void _mostrarDetallesSello(
    BuildContext context,
    Map<String, dynamic> asistencia,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  spreadRadius: 2,
                  blurRadius: 10,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Hero(
                  tag: 'sello_${asistencia['id']}',
                  child: _buildSelloAsistencia(asistencia),
                ),
                const SizedBox(height: 16),
                Text(
                  asistencia['eventName'] ?? 'Sin nombre',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                if (asistencia['eventDescription']?.isNotEmpty == true)
                  Text(
                    asistencia['eventDescription'],
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Mostrar todos los sellos (implementar según necesidad)
  void _mostrarTodosLosSellos() {
    // Aquí podrías navegar a una pantalla completa con todos los sellos
    // o mostrar un bottom sheet con scroll
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentUserName != null
              ? 'Mis Asistencias - $_currentUserName'
              : 'Mis Asistencias',
        ),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _cargarMisAsistencias,
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: _currentUserId == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargarMisAsistencias,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sección de sellos
                    _buildColeccionSellos(),

                    const SizedBox(height: 16),

                    // Lista detallada de asistencias
                    _buildAsistenciasCard(),
                  ],
                ),
              ),
            ),
    );
  }

  // Widget de lista de asistencias (tu código original)
  Widget _buildAsistenciasCard() {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Historial Detallado',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (_misAsistencias.isNotEmpty)
                Text(
                  '${_misAsistencias.length} registros',
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                ),
            ],
          ),
          const SizedBox(height: 16),

          if (_isLoadingAsistencias)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Cargando asistencias...'),
                  ],
                ),
              ),
            )
          else if (_misAsistencias.isEmpty)
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Column(
                  children: [
                    Icon(Icons.event_busy, size: 64, color: Colors.grey),
                    SizedBox(height: 16),
                    Text(
                      'No tienes asistencias registradas',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Escanea un código QR para registrar tu primera asistencia',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _misAsistencias.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final asistencia = _misAsistencias[index];
                return _buildAsistenciaCard(asistencia);
              },
            ),
        ],
      ),
    );
  }

  // Widget individual para cada asistencia (código completo original)
  Widget _buildAsistenciaCard(Map<String, dynamic> asistencia) {
    final timestamp = (asistencia['timestamp'] as Timestamp?)?.toDate();
    final eventDate = (asistencia['eventDate'] as Timestamp?)?.toDate();

    // Obtener la categoría (nuevo campo) o el tipo de investigación (compatibilidad)
    final categoria =
        asistencia['categoria'] ??
        asistencia['tipoInvestigacion'] ??
        'Sin categoría';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.05),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header del evento con información de la categoría
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _getColorByCategoria(categoria).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _getIconByCategoria(categoria),
                  color: _getColorByCategoria(categoria),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asistencia['eventName'] ?? 'Sin nombre',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _getColorByCategoria(categoria),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            categoria,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ],
                ),
              ),
              // Pequeño sello en la esquina de cada card
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _getColorByCategoria(categoria).withOpacity(0.8),
                  boxShadow: [
                    BoxShadow(
                      color: _getColorByCategoria(categoria).withOpacity(0.3),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Icon(Icons.verified, color: Colors.white, size: 20),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Información adicional del evento
          if ((asistencia['eventFacultad']?.isNotEmpty == true ||
                  asistencia['facultad']?.isNotEmpty == true) &&
              (asistencia['eventCarrera']?.isNotEmpty == true ||
                  asistencia['carrera']?.isNotEmpty == true)) ...[
            Row(
              children: [
                Icon(Icons.school, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${asistencia['eventFacultad'] ?? asistencia['facultad'] ?? ''} - ${asistencia['eventCarrera'] ?? asistencia['carrera'] ?? ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],

          // Descripción del evento
          if (asistencia['eventDescription']?.isNotEmpty == true) ...[
            Text(
              asistencia['eventDescription'],
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
          ],

          // Fechas
          Row(
            children: [
              // Fecha del evento
              if (eventDate != null) ...[
                Icon(Icons.event, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text(
                  'Evento: ${eventDate.day}/${eventDate.month}/${eventDate.year}',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ],
          ),

          if (eventDate != null) const SizedBox(height: 4),

          // Timestamp de asistencia
          if (timestamp != null) ...[
            Row(
              children: [
                Icon(
                  Icons.check_circle,
                  size: 16,
                  color: Colors.green.shade600,
                ),
                const SizedBox(width: 6),
                Text(
                  'Registrado: ${timestamp.day}/${timestamp.month}/${timestamp.year} ${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.green.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],

          // Información del proyecto (si está disponible)
          if (asistencia['proyectoData'] != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Proyecto asociado:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.blue.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (asistencia['proyectoData']['Título del Proyecto'] != null)
                    Text(
                      asistencia['proyectoData']['Título del Proyecto'],
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (asistencia['proyectoData']['Autor principal'] != null)
                    Text(
                      'Autor: ${asistencia['proyectoData']['Autor principal']}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Painter personalizado para el patrón decorativo del sello
class SelloPainter extends CustomPainter {
  final Color color;

  SelloPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Dibujar patrón de rayos
    for (int i = 0; i < 12; i++) {
      final angle = (i * 30) * (3.14159 / 180);
      final startRadius = radius * 0.6;
      final endRadius = radius * 0.9;

      final start = Offset(
        center.dx + startRadius * cos(angle),
        center.dy + startRadius * sin(angle),
      );
      final end = Offset(
        center.dx + endRadius * cos(angle),
        center.dy + endRadius * sin(angle),
      );

      canvas.drawLine(start, end, paint..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

// Painter para texto curvado (opcional, simplificado)
class TextoCurvadoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Implementación simplificada - podrías agregar texto curvado aquí
    // Por ahora solo agregamos un borde decorativo
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2 - 8,
      paint,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

double cos(double radians) => math.cos(radians);
double sin(double radians) => math.sin(radians);

// Importar math para las funciones trigonométricas
