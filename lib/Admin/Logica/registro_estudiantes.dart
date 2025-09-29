import 'package:flutter/material.dart';
import '/prefs_helper.dart';
import 'estudiantes_registrados.dart';

class RegistroEstudiantesScreen extends StatefulWidget {
  const RegistroEstudiantesScreen({super.key});

  @override
  State<RegistroEstudiantesScreen> createState() =>
      _RegistroEstudiantesScreenState();
}

class _RegistroEstudiantesScreenState extends State<RegistroEstudiantesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombresController =
      TextEditingController(); // Cambiado de _nameController a _nombresController
  final _apellidosController =
      TextEditingController(); // Nuevo campo para apellidos
  final _emailController = TextEditingController();
  final _codigoUniversitarioController = TextEditingController();
  final _dniController = TextEditingController();

  bool _isLoading = false;
  String? _selectedFacultad;
  String? _selectedCarrera;
  String _generatedUsername = '';

  // Definir facultades y sus carreras correspondientes
  final Map<String, List<String>> _facultadesCarreras = {
    'Facultad de Ciencias Empresariales': [
      'Administración',
      'Contabilidad',
      'Gestión Tributaria y Aduanera',
    ],
    'Facultad de Ciencias Humanas y Educación': [
      'Educación, Especialidad Inicial y Puericultura',
      'Educación, Especialidad Primaria y Pedagogía Terapéutica',
      'Educación, Especialidad Inglés y Español',
    ],
    'Facultad de Ciencias de la Salud': [
      'Enfermería',
      'Nutrición Humana',
      'Psicología',
    ],
    'Facultad de Ingeniería y Arquitectura': [
      'Ingeniería Civil',
      'Arquitectura y Urbanismo',
      'Ingeniería Ambiental',
      'Ingeniería de Industrias Alimentarias',
      'Ingeniería de Sistemas',
    ],
  };

  @override
  void initState() {
    super.initState();

    // Listener para generar username automáticamente al escribir los nombres
    _nombresController.addListener(_generateUsername);
    _apellidosController.addListener(_generateUsername);
  }

  void _generateUsername() {
    final nombres = _nombresController.text.trim();
    final apellidos = _apellidosController.text.trim();

    // Generar username basándose en primer nombre y primer apellido
    final newUsername = _generateUsernameFromNamesAndSurnames(
      nombres,
      apellidos,
    );

    if (newUsername != _generatedUsername) {
      setState(() {
        _generatedUsername = newUsername;
      });
    }
  }

  String _generateUsernameFromNamesAndSurnames(
    String nombres,
    String apellidos,
  ) {
    if (nombres.isEmpty && apellidos.isEmpty) return '';

    // Dividir los nombres por espacios y limpiar
    final nombresList = nombres
        .toLowerCase()
        .split(' ')
        .where((name) => name.isNotEmpty)
        .toList();

    // Dividir los apellidos por espacios y limpiar
    final apellidosList = apellidos
        .toLowerCase()
        .split(' ')
        .where((surname) => surname.isNotEmpty)
        .toList();

    String username = '';

    // Usar el primer nombre si está disponible
    if (nombresList.isNotEmpty) {
      username = nombresList[0];
    }

    // Agregar el primer apellido si está disponible
    if (apellidosList.isNotEmpty) {
      if (username.isNotEmpty) {
        username += '.${apellidosList[0]}';
      } else {
        username = apellidosList[0]; // Si no hay nombres, usar solo apellido
      }
    }

    // Limpiar caracteres especiales y acentos
    username = _cleanUsername(username);

    return username;
  }

  String _cleanUsername(String input) {
    // Reemplazar caracteres con acentos
    const accents = {
      'á': 'a',
      'à': 'a',
      'ä': 'a',
      'â': 'a',
      'é': 'e',
      'è': 'e',
      'ë': 'e',
      'ê': 'e',
      'í': 'i',
      'ì': 'i',
      'ï': 'i',
      'î': 'i',
      'ó': 'o',
      'ò': 'o',
      'ö': 'o',
      'ô': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'û': 'u',
      'ñ': 'n',
      'ç': 'c',
    };

    String cleaned = input.toLowerCase();
    accents.forEach((accent, replacement) {
      cleaned = cleaned.replaceAll(accent, replacement);
    });

    // Mantener solo letras, números y puntos
    cleaned = cleaned.replaceAll(RegExp(r'[^a-z0-9.]'), '');

    return cleaned;
  }

  @override
  void dispose() {
    _nombresController.dispose();
    _apellidosController.dispose();
    _emailController.dispose();
    _codigoUniversitarioController.dispose();
    _dniController.dispose();
    super.dispose();
  }

  Future<void> _createStudent() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedFacultad == null) {
      _showMessage('Por favor selecciona una facultad');
      return;
    }

    if (_selectedCarrera == null) {
      _showMessage('Por favor selecciona una carrera');
      return;
    }

    // Combinar nombres y apellidos para el nombre completo
    final fullName =
        '${_nombresController.text.trim()} ${_apellidosController.text.trim()}';

    // Mostrar diálogo para confirmar/editar username
    final confirmedUsername = await _showUsernameDialog(fullName);
    if (confirmedUsername == null) return; // Usuario canceló

    setState(() {
      _isLoading = true;
    });

    try {
      final success = await PrefsHelper.createStudentAccountWithUsername(
        email: _emailController.text.trim(),
        name: fullName, // Usar el nombre completo
        username: confirmedUsername,
        codigoUniversitario: _codigoUniversitarioController.text.trim(),
        dni: _dniController.text.trim(),
        facultad: _selectedFacultad!,
        carrera: _selectedCarrera!,
      );

      if (success) {
        _showSuccessDialog(
          confirmedUsername,
          _dniController.text.trim(),
          fullName,
        );
        _clearForm();
      } else {
        _showMessage('Error: Ya existe un usuario con esos datos');
      }
    } catch (e) {
      _showMessage('Error creando estudiante: $e');
    }

    setState(() {
      _isLoading = false;
    });
  }

  // Función para mostrar diálogo de confirmación con datos de acceso
  Future<void> _showSuccessDialog(
    String username,
    String password,
    String studentName,
  ) async {
    return await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('Estudiante Creado'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El estudiante $studentName ha sido registrado exitosamente.',
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🔑 Credenciales de Acceso',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildCredentialRow('Usuario:', username),
                    const SizedBox(height: 8),
                    _buildCredentialRow('Contraseña:', password),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Guarda estas credenciales. El estudiante las necesitará para acceder al sistema.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Widget _buildCredentialRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Función para mostrar diálogo de edición de username
  Future<String?> _showUsernameDialog(String fullName) async {
    final usernameController = TextEditingController();

    // Usar el username generado automáticamente
    usernameController.text = _generatedUsername;

    return await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar Usuario'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Nombre completo: $fullName'),
              const SizedBox(height: 16),
              const Text(
                'Usuario para login:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: usernameController,
                decoration: const InputDecoration(
                  labelText: 'Usuario',

                  border: OutlineInputBorder(),
                  helperText: 'Puedes editarlo si es necesario',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📋 Datos de acceso que se crearán:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('• Usuario: ${usernameController.text}'),
                    Text('• Contraseña: ${_dniController.text}'),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Text(
                  'ℹ️ El usuario se genera automáticamente usando el primer nombre + primer apellido',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final username = usernameController.text.trim().toLowerCase();
              if (username.isNotEmpty) {
                Navigator.of(context).pop(username);
              }
            },
            child: const Text('Crear Estudiante'),
          ),
        ],
      ),
    );
  }

  void _clearForm() {
    _nombresController.clear();
    _apellidosController.clear();
    _emailController.clear();
    _codigoUniversitarioController.clear();
    _dniController.clear();
    setState(() {
      _selectedFacultad = null;
      _selectedCarrera = null;
      _generatedUsername = '';
    });
  }

  void _onFacultadChanged(String? facultad) {
    setState(() {
      _selectedFacultad = facultad;
      _selectedCarrera = null; // Reset carrera when facultad changes
    });
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  // Función helper para crear dropdowns con mejor manejo de overflow
  Widget _buildDropdown<T>({
    required String label,
    required IconData icon,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
    required String? Function(T?) validator,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true, // Esto es clave para evitar overflow
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 16,
        ),
      ),
      items: items,
      onChanged: onChanged,
      validator: validator,
      style: TextStyle(
        fontSize: 14,
        color:
            Theme.of(context).textTheme.bodyLarge?.color ??
            Colors.black87, // Color del texto visible
      ),
      dropdownColor: Theme.of(context).cardColor,
      menuMaxHeight: 300, // Limitar altura del menú
      icon: Icon(
        Icons.arrow_drop_down,
        color: Theme.of(context).iconTheme.color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registro de Estudiantes'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EstudiantesRegistradosScreen(),
                ),
              );
            },
            icon: const Icon(Icons.list),
            tooltip: 'Ver estudiantes registrados',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Registrar Nuevo Estudiante',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),

                        // Campo Nombres
                        TextFormField(
                          controller: _nombresController,
                          decoration: const InputDecoration(
                            labelText: 'Nombres',

                            prefixIcon: Icon(Icons.person),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Los nombres son requeridos';
                            }
                            if (value.trim().length < 2) {
                              return 'Los nombres deben tener al menos 2 caracteres';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Campo Apellidos
                        TextFormField(
                          controller: _apellidosController,
                          decoration: const InputDecoration(
                            labelText: 'Apellidos',

                            prefixIcon: Icon(Icons.person_outline),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Los apellidos son requeridos';
                            }
                            if (value.trim().length < 2) {
                              return 'Los apellidos deben tener al menos 2 caracteres';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Mostrar username generado
                        if (_generatedUsername.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.green.shade600,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  // Usar Expanded para evitar overflow
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Usuario generado (primer nombre + primer apellido):',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green.shade700,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        _generatedUsername,
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: Colors.green.shade800,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Campo Email
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.email),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'El email es requerido';
                            }
                            if (!RegExp(
                              r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                            ).hasMatch(value)) {
                              return 'Ingresa un email válido';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Campo Código Universitario
                        TextFormField(
                          controller: _codigoUniversitarioController,
                          decoration: const InputDecoration(
                            labelText: 'Código universitario',
                            prefixIcon: Icon(Icons.badge),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'El código universitario es requerido';
                            }
                            if (value.trim().length < 4) {
                              return 'El código debe tener al menos 4 caracteres';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Campo DNI
                        TextFormField(
                          controller: _dniController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'DNI',
                            prefixIcon: Icon(Icons.credit_card),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'El DNI es requerido';
                            }
                            if (value.trim().length != 8) {
                              return 'El DNI debe tener 8 dígitos';
                            }
                            if (!RegExp(r'^\d+$').hasMatch(value)) {
                              return 'El DNI solo debe contener números';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Dropdown Facultad
                        _buildDropdown<String>(
                          label: 'Facultad',
                          icon: Icons.school,
                          value: _selectedFacultad,
                          items: _facultadesCarreras.keys.map((facultad) {
                            return DropdownMenuItem<String>(
                              value: facultad,
                              child: Tooltip(
                                message: facultad,
                                child: Text(
                                  facultad,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color:
                                        Theme.of(
                                          context,
                                        ).textTheme.bodyLarge?.color ??
                                        Colors.black87,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: _onFacultadChanged,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Selecciona una facultad';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Dropdown Carrera
                        _buildDropdown<String>(
                          label: 'Carrera universitaria',
                          icon: Icons.book,
                          value: _selectedCarrera,
                          items: _selectedFacultad != null
                              ? _facultadesCarreras[_selectedFacultad]!.map((
                                  carrera,
                                ) {
                                  return DropdownMenuItem<String>(
                                    value: carrera,
                                    child: Tooltip(
                                      message: carrera,
                                      child: Text(
                                        carrera,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color:
                                              Theme.of(
                                                context,
                                              ).textTheme.bodyLarge?.color ??
                                              Colors.black87,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList()
                              : [],
                          onChanged: (carrera) {
                            setState(() {
                              _selectedCarrera = carrera;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Selecciona una carrera';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),

                        // Botón Crear
                        ElevatedButton.icon(
                          onPressed: _createStudent,
                          icon: const Icon(Icons.person_add),
                          label: const Text('Crear Estudiante'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Botón para ver estudiantes registrados
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const EstudiantesRegistradosScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.list),
                          label: const Text('Ver Estudiantes Registrados'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
