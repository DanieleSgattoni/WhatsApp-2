import 'package:bcrypt/bcrypt.dart';

/// Hasha una password con bcrypt
String hashPassword(String password) {
  // Genera hash con bcrypt (salt automatico)
  return BCrypt.hashpw(password, BCrypt.gensalt());
}

/// Verifica se la password corrisponde all'hash
bool verifyPassword(String password, String hashedPassword) {
  return BCrypt.checkpw(password, hashedPassword);
}