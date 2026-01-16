import 'dart:io';
import 'package:sqlite3/sqlite3.dart';
import 'package:path/path.dart' as path;
import 'package:whatsapp_server/rsa.dart';

class DatabaseHelper {
  static Database? _db;

  static Database get database {
    if (_db != null) return _db!;

    _db = _initDatabase();
    return _db!;
  }

  static Database _initDatabase() {
    //Percorso database
    final dbPath = path.join(Directory.current.path, 'server_data.db');

    //Apre il database (lo crea se non esiste)
    final db = sqlite3.open(dbPath);

    //Setup delle tabelle:
    //Tabella utenti
    db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        username TEXT PRIMARY KEY,        --Username univoco
        fullname TEXT NOT NULL,           --Nome e cognome dell'utente
        hashed_password TEXT NOT NULL,    --Password hashata
        profile_picture TEXT DEFAULT NULL --Percorso foto profilo
      )
    ''');

    //Tabekla gruppi
    db.execute('''
      CREATE TABLE IF NOT EXISTS groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL
      )
    ''');

    db.execute('''
      CREATE TABLE IF NOT EXISTS group_members (
        group_id INTEGER NOT NULL,
        username TEXT NOT NULL,
        
        PRIMARY KEY (group_id, username),
        
        FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE,
        FOREIGN KEY (username) REFERENCES users(username) ON DELETE CASCADE
      )
    ''');

    //Tabella contatti utenti
    db.execute('''
      CREATE TABLE IF NOT EXISTS users_contacts (
        owner_username TEXT NOT NULL,     --Username del proprietario della lista contatti
        contact_username TEXT NOT NULL,   --Username del contatto

        PRIMARY KEY (owner_username, contact_username),

        FOREIGN KEY (owner_username) REFERENCES users(username) ON DELETE CASCADE,
        FOREIGN KEY (contact_username) REFERENCES users(username) ON DELETE CASCADE
      )
    ''');

    //Tabella sessioni attive
    db.execute('''
      CREATE TABLE IF NOT EXISTS sessions (
        token TEXT PRIMARY KEY,   --Token di sessione univoco
        username TEXT NOT NULL,   --Username associato alla sessione
        public_key_n TEXT,        --Componente n della chiave pubblica RSA del client
        public_key_e TEXT,        --Componente e della chiave pubblica RSA del client
        FOREIGN KEY (username) REFERENCES users(username) ON DELETE CASCADE
      )
    ''');

    //Tabella messaggi in attesa di essere inviati
    db.execute('''
      CREATE TABLE IF NOT EXISTS pending_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender_username TEXT NOT NULL,
        receiver_username TEXT,
        recipient_token TEXT NOT NULL,
        sender_pub_key_n TEXT NOT NULL,
        sender_pub_key_e TEXT NOT NULL,
        message TEXT NOT NULL,
        timestamp INTEGER DEFAULT (strftime('%s','now')),
        FOREIGN KEY (sender_username) REFERENCES users(username) ON DELETE CASCADE,
        FOREIGN KEY (recipient_token) REFERENCES sessions(token) ON DELETE CASCADE
      )
    ''');

    //Tabella conferme di lettura in attesa di essere inviate
    db.execute('''
      CREATE TABLE IF NOT EXISTS pending_read_receipts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recipient_username TEXT NOT NULL,
        sender_token TEXT NOT NULL,
        read_by_me INTEGER DEFAULT 1, --1 se il messaggio è stato letto dal destinatario
        FOREIGN KEY (recipient_username) REFERENCES users(username) ON DELETE CASCADE,
        FOREIGN KEY (sender_token) REFERENCES sessions(token) ON DELETE CASCADE
      )
    ''');

    print("[DATABASE] Database inizializzato in $dbPath");
    return db;
  }

  //Chiude il database
  static void close() {
    _db?.dispose();
    _db = null;
    print("[DATABASE] Database chiuso");
  }

  //----------FUNZIONI GESTIONE UTENTI----------
  //Aggiunge un nuovo utente
  static void addUser(String username, String fullname, String hashedPassword) {
    //Fa la query sanitizzando automaticamente i parametri con prepare
    final query = database.prepare('''
      INSERT INTO users (username, fullname, hashed_password)
      VALUES (?, ?, ?)
    ''');

    query.execute([username, fullname, hashedPassword]);
    query.dispose(); //Libera memoria

    print("[DATABASE] Utente '$username' ($fullname) aggiunto.");
  }

  //Ottiene i dati di un utente
  static Map<String, dynamic>? getUser(String username) {
    //Fa la query sanitizzando automaticamente username con prepare
    final query = database.prepare('SELECT * FROM users WHERE username = ?');
    final result = query.select([username]);

    query.dispose(); //Libera memoria

    if (result.isNotEmpty) return result.first;
    return null;
  }

  /// Verifica se un utente esiste
  static bool userExists(String username) {
    final query = database.prepare('SELECT 1 FROM users WHERE username = ?');
    final result = query.select([username]);
    query.dispose();

    return result.isNotEmpty;
  }

  //Elimina un utente
  static void deleteUser(String username) {
    final db = DatabaseHelper.database;
    
    final query = db.prepare('DELETE FROM users WHERE username = ?');
    query.execute([username]);
    query.dispose();
    
    print("[DATABASE] Utente '$username' eliminato.");
  }

  //----------FUNZIONI GESTIONE SESSIONI----------
  /// Aggiunge una nuova sessione
  static void addSession(String token, String username, BigInt? publicKeyE, BigInt? publicKeyN) {
    final query = database.prepare('''
      INSERT INTO sessions (token, username, public_key_e, public_key_n)
      VALUES (?, ?, ?, ?)
    ''');

    query.execute([token, username, publicKeyE?.toString(), publicKeyN?.toString()]);
    query.dispose();

    print("[DATABASE] Salvata sessione per l'utente '$username'.");
  }

  /// Ottiene username da un token
  static String? getUsernameFromToken(String token) {
    final query = database.prepare('SELECT username FROM sessions WHERE token = ?');
    final result = query.select([token]);
    query.dispose();

    if (result.isEmpty) return null;
    return result.first['username'] as String;
  }

  /// Cerca utenti per username o fullname
  static List<Map<String, dynamic>> searchUsers(String query) {
    final results = database.select('''
      SELECT username, fullname 
      FROM users 
      WHERE username LIKE ? OR fullname LIKE ?
      LIMIT 20
    ''', ['%$query%', '%$query%']);
    
    return results.map((row) => {
      'username': row['username'],
      'fullname': row['fullname'],
    }).toList();
  }

  /// Elimina una sessione specifica
  static void deleteSession(String token) {
    print("[DATABASE] Sessione di ${getUsernameFromToken(token)} in eliminazione...");
    final query = database.prepare('DELETE FROM sessions WHERE token = ?');
    query.execute([token]);
    query.dispose();
    
    print("[DATABASE] Sessione eliminata.");
  }

  /// Verifica se un token è valido
  static bool isTokenValid(String token) {
    return getUsernameFromToken(token) != null;
  }

  /// Ottiene le chiavi pubbliche di un utente
  static List<Map<String, String>>? getUserPublicKeys(String username) {
    final query = database.prepare("SELECT token, public_key_n, public_key_e FROM sessions WHERE username = ?");
    final result = query.select([username]);
    query.dispose();

    if (result.isEmpty) return null;
    return result.map((row) => {
      'public_key_n': row['public_key_n'] as String,
      'public_key_e': row['public_key_e'] as String,
      'token': row['token'] as String,
    }).toList();
  }

  static Map<String, dynamic> getSessionPublicKey(String token) {
    //Ottiene la chiave pubblica attraverso il token di sessione
    final query = database.prepare("SELECT public_key_n, public_key_e FROM sessions WHERE token = ?");
    final result = query.select([token]);
    query.dispose();

    if (result.isEmpty) {
      throw Exception("[DATABASE] Nessuna sessione trovata per il token '$token'");
    }

    return {
      'public_key_n': result.first['public_key_n'] as String,
      'public_key_e': result.first['public_key_e'] as String,
    };
  }

  static String getUserFullName(String username) {
    final query = database.prepare('SELECT fullname FROM users WHERE username = ?');
    final result = query.select([username]);
    query.dispose();

    if (result.isEmpty) return "Utente non trovato";

    return result.first['fullname'] as String;
  }

  /// Aggiunge un messaggio in attesa per un destinatario specifico
  static void addPendingMessage({
    required String recipientToken, 
    required String senderUsername, 
    String? receiverUsername,       //Per syncronizzare messaggi inviati
    required RSA senderPublicKey, 
    required String message,
    required int timestamp,
    }) 
    async {
    final query = database.prepare('''
      INSERT INTO pending_messages (
        recipient_token, 
        sender_username, 
        receiver_username, 
        message, 
        sender_pub_key_n, 
        sender_pub_key_e, 
        timestamp
      )
      VALUES (?, ?, ?, ?, ?, ?, ?)
    ''');

    query.execute([
      recipientToken, 
      senderUsername, 
      receiverUsername,
      message, 
      senderPublicKey.n.toString(), 
      senderPublicKey.e.toString(),
      timestamp
    ]);

    query.dispose();

    print("[DATABASE] Messaggio in attesa aggiunto per il token destinatario '$recipientToken'.");
  }

  static Future<void> addPendingReadReceipt({
    required String recipientUsername,
    required String senderToken,
    bool readByMe = true,     //Token di sessione del mittente che deve ricevere la conferma di lettura
  }) 
  async {
    final query = database.prepare('''
      INSERT INTO pending_read_receipts (
        recipient_username, 
        sender_token, 
        read_by_me
      )
      VALUES (?, ?, ?)
    ''');

    query.execute([
      recipientUsername,
      senderToken,
      readByMe ? 1 : 0
    ]);

    query.dispose();

    print("[DATABASE] Conferma di lettura in attesa aggiunta per l'utente destinatario '$recipientUsername'.");
  }

  static List<Map<String, dynamic>> getPendingMessages(String recipientToken) {
    final query = database.prepare('''
      SELECT sender_username, message, sender_pub_key_n, sender_pub_key_e, timestamp, recipient_token, receiver_username
      FROM pending_messages 
      WHERE recipient_token = ?
      ORDER BY timestamp ASC
    ''');

    final result = query.select([recipientToken]);
    query.dispose();

    return result.map((row) => {
      'sender_username': row['sender_username'],
      'recipient_token': row['recipient_token'],
      'receiver_username': row['receiver_username'],
      'message': row['message'],
      'timestamp': row['timestamp'],
      'sender_pub_key_n': row['sender_pub_key_n'],
      'sender_pub_key_e': row['sender_pub_key_e'],
    }).toList();
  }

  static List<Map<String, dynamic>> getPendingReadReceipts(String senderToken) {
    final query = database.prepare('''
      SELECT recipient_username
      FROM pending_read_receipts 
      WHERE sender_token = ?
    ''');

    final result = query.select([senderToken]);
    query.dispose();

    return result.map((row) => {
      'recipient_username': row['recipient_username'],
    }).toList();
  }

  /// Elimina tutti i messaggi pendenti per un token (utile se token scade)
  static void deletePendingMessagesForSession(String token) {
    final query = database.prepare('DELETE FROM pending_messages WHERE recipient_token = ?');
    query.execute([token]);
    query.dispose();
    
    print("[DATABASE] Messaggi pendenti eliminati per token: $token");
  }

  static void deletePendingReadReceiptsForSession(String token) {
    final query = database.prepare('DELETE FROM pending_read_receipts WHERE sender_token = ?');
    query.execute([token]);
    query.dispose();
    
    print("[DATABASE] Conferme di lettura pendenti eliminate per token: $token");
  }

  /// Imposta foto profilo utente
  static void updateUserProfilePicture(String username, String imagePath) {
    database.execute('''
      UPDATE users 
      SET profile_picture = ? 
      WHERE username = ?
    ''', [imagePath, username]);

    print("[DATABASE] Aggiornato percorso foto profilo per '$username': $imagePath");
  }

  /// Ottiene il percorso della foto profilo di un utente
  static String? getUserProfilePicturePath(String username) {
    final result = database.select('''
      SELECT profile_picture 
      FROM users 
      WHERE username = ?
    ''', [username]);

    if (result.isEmpty) {
      return null;
    }

    return result.first['profile_picture'] as String?;
  }

  static void addContact(String ownerUsername, String contactUsername) {
    final query = database.prepare('''
      INSERT INTO users_contacts (owner_username, contact_username)
      VALUES (?, ?)
    ''');

    query.execute([ownerUsername, contactUsername]);
    query.dispose();

    print("[DATABASE] Contatto '$contactUsername' aggiunto alla lista di '$ownerUsername'.");
  }

  static List<String> getUserContacts(String ownerUsername) {
    final result = database.select('''
      SELECT contact_username 
      FROM users_contacts 
      WHERE owner_username = ?
    ''', [ownerUsername]);

    return result.map((row) => row['contact_username'] as String).toList();
  }

  static void createGroup(String groupName, List<String> memberUsernames) {
    //Crea il gruppo
    final query = database.prepare('''
      INSERT INTO groups (name)
      VALUES (?)
    ''');
    query.execute([groupName]);
    final groupId = database.lastInsertRowId;
    query.dispose();

    //Aggiunge i membri
    for (final username in memberUsernames) {
      addUserToGroup(groupId, username);
    }
  }

  static void addUserToGroup(int groupId, String username) {
    final query = database.prepare('''
      INSERT INTO group_members (group_id, username)
      VALUES (?, ?)
    ''');

    query.execute([groupId, username]);
    query.dispose();

    print("[DATABASE] Utente '$username' aggiunto al gruppo ID '$groupId'.");
  }

//DEBUG
  static List<Map<String, dynamic>> getAllUsers() {
    final result = database.select('SELECT * FROM users');
    
    return result.map((row) => {
      'username': row['username'],
      'fullname': row['fullname'],
      'hashed_password': row['hashed_password']
    }).toList();
  }

  static void printAllUsers() {
    final users = getAllUsers();
    print("[DATABASE] Utenti registrati:");
    for (var user in users) {
      print("Nome: ${user['fullname']}\nUsername: ${user['username']}\nPassword Hash: ${user['hashed_password']}\n\n");
    }
  }

  static void printAllSessions() {
    final db = DatabaseHelper.database;
    
    final result = db.select('SELECT * FROM sessions');
    
    print("[DATABASE] Sessioni attive:");
    for (var session in result) {
      print("Token: ${session['token']}\nUsername: ${session['username']}\ne: ${session['public_key_e']}\nn: ${session['public_key_n']}\n");
    }
  }

  /// Elimina tutte le sessioni
  static void deleteAllSessions() {
    final db = DatabaseHelper.database;
    
    db.execute('DELETE FROM sessions');
    
    print("[DATABASE] Tutte le sessioni eliminate.");
  }

}