import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PrefsHelper {
  static const String _keyUserType = 'user_type';
  static const String _keyUserName = 'user_name';
  static const String _keyUserId = 'user_id';
  static const String _keyIsLoggedIn = 'is_logged_in';

  // Tipos de usuario
  static const String userTypeAdmin = 'admin';
  static const String userTypeStudent = 'student';
  static const String userTypeAsistente = 'asistente'; // Nuevo tipo

  // Credenciales por defecto del admin
  static const String adminEmail = 'admin';
  static const String adminPassword = 'admin123';

  // Credenciales por defecto del asistente
  static const String asistenteEmail = 'asistente';
  static const String asistentePassword = 'asistente123';

  // Instancia de Firestore
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Guardar datos de usuario en SharedPreferences
  static Future<void> saveUserData({
    required String userType,
    required String userName,
    required String userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserType, userType);
    await prefs.setString(_keyUserName, userName);
    await prefs.setString(_keyUserId, userId);
    await prefs.setBool(_keyIsLoggedIn, true);
  }

  // Verificar si hay un usuario logueado
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsLoggedIn) ?? false;
  }

  // Obtener ID de usuario actual
  static Future<String?> getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserId);
  }

  // Obtener tipo de usuario desde SharedPreferences
  static Future<String?> getUserType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserType);
  }

  // Obtener nombre de usuario desde SharedPreferences
  static Future<String?> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserName);
  }

  // Login de administrador - MODIFICADO para incluir asistente
  static Future<bool> loginAdmin(String email, String password) async {
    try {
      // Verificar si son credenciales de admin
      if (email.trim() == adminEmail && password == adminPassword) {
        // Buscar o crear admin en Firestore
        final adminQuery = await _firestore
            .collection('users')
            .where('email', isEqualTo: adminEmail)
            .where('userType', isEqualTo: userTypeAdmin)
            .get();

        String adminId;
        if (adminQuery.docs.isEmpty) {
          // Crear admin si no existe
          final adminDoc = await _firestore.collection('users').add({
            'email': adminEmail,
            'password': adminPassword,
            'userType': userTypeAdmin,
            'name': 'Administrador',
            'createdAt': FieldValue.serverTimestamp(),
          });
          adminId = adminDoc.id;
          print('Admin creado exitosamente');
        } else {
          adminId = adminQuery.docs.first.id;
        }

        await saveUserData(
          userType: userTypeAdmin,
          userName: 'Administrador',
          userId: adminId,
        );
        return true;
      }
      // Verificar si son credenciales de asistente
      else if (email.trim() == asistenteEmail &&
          password == asistentePassword) {
        // Buscar o crear asistente en Firestore
        final asistenteQuery = await _firestore
            .collection('users')
            .where('email', isEqualTo: asistenteEmail)
            .where('userType', isEqualTo: userTypeAsistente)
            .get();

        String asistenteId;
        if (asistenteQuery.docs.isEmpty) {
          // Crear asistente si no existe
          final asistenteDoc = await _firestore.collection('users').add({
            'email': asistenteEmail,
            'password': asistentePassword,
            'userType': userTypeAsistente,
            'name': 'Asistente',
            'createdAt': FieldValue.serverTimestamp(),
          });
          asistenteId = asistenteDoc.id;
          print('Asistente creado exitosamente');
        } else {
          asistenteId = asistenteQuery.docs.first.id;
        }

        await saveUserData(
          userType: userTypeAsistente,
          userName: 'Asistente',
          userId: asistenteId,
        );
        return true;
      } else {
        print('Credenciales de admin/asistente incorrectas');
        return false;
      }
    } catch (e) {
      print('Error en login admin/asistente: $e');
      return false;
    }
  }

  // Generar nombre de usuario basado en el nombre completo
  static String generateUsername(String fullName) {
    final nameParts = fullName.trim().toLowerCase().split(' ');

    if (nameParts.length >= 3) {
      // Si tiene 3 o más palabras, asumimos que las primeras 2 son nombres
      // y las siguientes son apellidos
      // Ejemplo: "Howard Lemuel Coila Alberto" -> "howard.coila"
      return '${nameParts[0]}.${nameParts[2]}';
    } else if (nameParts.length == 2) {
      // Si solo tiene 2 palabras, asumimos nombre y apellido
      // Ejemplo: "Howard Coila" -> "howard.coila"
      return '${nameParts[0]}.${nameParts[1]}';
    } else if (nameParts.length == 1) {
      // Si solo hay una palabra, usar esa
      return nameParts[0];
    }

    // Fallback para casos complejos
    return fullName.toLowerCase().replaceAll(' ', '.');
  }

  // Login de estudiante - usar username generado y DNI como contraseña
  static Future<bool> loginStudent(String username, String password) async {
    try {
      // Buscar estudiante por username generado
      final studentQuery = await _firestore
          .collection('users')
          .where('username', isEqualTo: username.trim().toLowerCase())
          .where('userType', isEqualTo: userTypeStudent)
          .get();

      if (studentQuery.docs.isNotEmpty) {
        final studentDoc = studentQuery.docs.first;
        final studentData = studentDoc.data();

        // Verificar contraseña (debe ser el DNI)
        final storedPassword = studentData['dni'];

        if (storedPassword == password) {
          await saveUserData(
            userType: userTypeStudent,
            userName: studentData['name'] ?? 'Estudiante',
            userId: studentDoc.id,
          );
          return true;
        }
      }

      print('Credenciales de estudiante incorrectas');
      return false;
    } catch (e) {
      print('Error en login estudiante: $e');
      return false;
    }
  }

  // Crear cuenta de estudiante con username personalizado
  static Future<bool> createStudentAccountWithUsername({
    required String email,
    required String name,
    required String username,
    required String codigoUniversitario,
    required String dni,
    required String facultad,
    required String carrera,
  }) async {
    try {
      // Verificar si ya existe un usuario con ese email
      final existingEmailUser = await _firestore
          .collection('users')
          .where('email', isEqualTo: email.trim())
          .get();

      if (existingEmailUser.docs.isNotEmpty) {
        print('Ya existe un usuario con ese email');
        return false;
      }

      // Verificar si ya existe un usuario con ese código universitario
      final existingCodeUser = await _firestore
          .collection('users')
          .where('codigoUniversitario', isEqualTo: codigoUniversitario.trim())
          .get();

      if (existingCodeUser.docs.isNotEmpty) {
        print('Ya existe un usuario con ese código universitario');
        return false;
      }

      // Verificar si ya existe un usuario con ese DNI
      final existingDniUser = await _firestore
          .collection('users')
          .where('dni', isEqualTo: dni.trim())
          .get();

      if (existingDniUser.docs.isNotEmpty) {
        print('Ya existe un usuario con ese DNI');
        return false;
      }

      // Verificar si ya existe un usuario con ese username
      final existingUsernameUser = await _firestore
          .collection('users')
          .where('username', isEqualTo: username.toLowerCase().trim())
          .get();

      if (existingUsernameUser.docs.isNotEmpty) {
        print('Ya existe un usuario con ese nombre de usuario: $username');
        return false;
      }

      // Crear estudiante en Firestore con los nuevos campos
      await _firestore.collection('users').add({
        'email': email.trim(),
        'name': name.trim(),
        'username': username.toLowerCase().trim(),
        'codigoUniversitario': codigoUniversitario.trim(),
        'dni': dni.trim(),
        'facultad': facultad,
        'carrera': carrera,
        'userType': userTypeStudent,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error creando cuenta de estudiante: $e');
      return false;
    }
  }

  // Obtener todos los estudiantes (para el admin) - incluyendo nuevos campos
  static Future<List<Map<String, dynamic>>> getStudents() async {
    try {
      final studentsQuery = await _firestore
          .collection('users')
          .where('userType', isEqualTo: userTypeStudent)
          .orderBy('createdAt', descending: true)
          .get();

      return studentsQuery.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        // No incluir información sensible en la respuesta
        return data;
      }).toList();
    } catch (e) {
      print('Error obteniendo estudiantes: $e');
      return [];
    }
  }

  // Eliminar estudiante (solo admin)
  static Future<bool> deleteStudent(String studentId) async {
    try {
      await _firestore.collection('users').doc(studentId).delete();
      return true;
    } catch (e) {
      print('Error eliminando estudiante: $e');
      return false;
    }
  }

  // Cambiar contraseña de estudiante
  static Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return false;

      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return false;

      final userData = userDoc.data()!;
      final storedPassword = userData['dni']; // La contraseña es el DNI

      if (storedPassword != currentPassword) {
        print('Contraseña actual incorrecta');
        return false;
      }

      // Actualizar DNI (que funciona como contraseña)
      await _firestore.collection('users').doc(userId).update({
        'dni': newPassword,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      print('Error cambiando contraseña: $e');
      return false;
    }
  }

  // Obtener datos completos del usuario actual
  static Future<Map<String, dynamic>?> getCurrentUserData() async {
    try {
      final userId = await getCurrentUserId();
      if (userId == null) return null;

      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return null;

      final userData = userDoc.data()!;
      userData['id'] = userDoc.id;
      // No incluir información sensible como DNI en respuesta general
      return userData;
    } catch (e) {
      print('Error obteniendo datos del usuario: $e');
      return null;
    }
  }

  // Cerrar sesión
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUserType);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyUserId);
    await prefs.setBool(_keyIsLoggedIn, false);
  }
}
