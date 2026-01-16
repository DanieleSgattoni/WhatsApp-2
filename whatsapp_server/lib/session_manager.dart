import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:whatsapp_server/db.dart';
import 'package:whatsapp_server/rsa.dart';

final Map<String, Socket> connectedClients = {}; //Client connessi: username -> socket

/// Genera un token di sessione casuale
String generateSessionToken() {
  //Usa un generatore di numeri casuali sicuro
  final random = Random.secure();

  //Genera 32 byte casuali
  final bytes = List<int>.generate(32, (_) => random.nextInt(256));

  //Converte i byte in una stringa esadecimale
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Aggiunge un client connesso
void addConnectedClient(String sessionToken, Socket socket) {
  connectedClients[sessionToken] = socket;

  notifyContactsOnlineStatus(
    getUsernameFromToken(sessionToken)!,
    "online",
  );

  print("[SESSION] Utente ${getUsernameFromToken(sessionToken)} '$sessionToken' connesso");


}

/// Verifica se un utente è online
bool isUserOnline(String username) {
  for (var token in connectedClients.keys) {
    final user = getUsernameFromToken(token);
    if (user == username) {
      return true;
    }
  }
  return false;
}

/// Rimuove un client connesso
void removeConnectedClient(String sessionToken) {
  connectedClients.remove(sessionToken);

  notifyContactsOnlineStatus(
    getUsernameFromToken(sessionToken)!,
    "offline",
  );

  print("[SESSION] Utente ${getUsernameFromToken(sessionToken)} '$sessionToken' disconnesso");
}

/// Ottiene il socket di un client
Socket? getClientSocket(String sessionToken) {
  return connectedClients[sessionToken];
}

/// Aggiunge una nuova sessione (salva nel database)
void addSession(String token, String username, RSA? clientPublicKey) {

  if (clientPublicKey == null) {
    print("[SESSION] Chiave pubblica del client non valida. Impossibile aggiungere la sessione.");
    return;
  }

  DatabaseHelper.addSession(
    token,             //Token di sessione
    username,          //Username utente loggato
    clientPublicKey.e, //Esponente della chiave pubblica del client
    clientPublicKey.n  //Modulo della chiave pubblica del client
  );
}

/// Verifica se un token è valido
bool isTokenValid(String token) {
  return DatabaseHelper.isTokenValid(token);
}

/// Ottiene username da un token
String? getUsernameFromToken(String token) {
  return DatabaseHelper.getUsernameFromToken(token);
}

/// Rimuove una sessione
void removeSession(String token) {
  DatabaseHelper.deleteSession(token);
}

void removeAllSessions() {
  DatabaseHelper.deleteAllSessions();
}

void notifyContactsOnlineStatus(
  String username,
  String status, // "online" o "offline"
) {
  final contacts = DatabaseHelper.getUserContacts(username);

  for (final contact in contacts) {
    //Ottiene le sessioni del contatto
    final contactSessions = DatabaseHelper.getUserPublicKeys(contact);
    if (contactSessions != null) {
      //Notifica tutte le sessioni del contatto
      for (final session in contactSessions) {
        final token = session['token']!;
        
        //Se connesso invia notifica
        final socket = connectedClients[token];
        if (socket != null) {
          socket.writeln(jsonEncode({
            "type": "contact_status_update",
          }));
        }
      }
    }
  }
}

void broadcast({
  required List<String> recipients,
  required String message,
}) {
  //Manda il messaggio a tutte le sessioni dei destinatari
  for (final recipient in recipients) {
    final recipientSessions = DatabaseHelper.getUserPublicKeys(recipient);
    if (recipientSessions != null) {
      for (final session in recipientSessions) {
        final token = session['token']!;
        final socket = connectedClients[token];
        if (socket != null) {
          socket.writeln(message);
        }
      }
    }
  }
}