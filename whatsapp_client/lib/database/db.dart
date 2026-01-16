import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:whatsapp_client/socket/session_manager.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;

  static Database? _db;

  DatabaseHelper._internal();

  /// Ottiene il database o lo crea se non esiste
  Future<Database> get db async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  /// Inizializza il database
  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'whatsapp_client_messages.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  /// Crea tabella messaggi
  Future<void> _onCreate(Database db, int version) async {
    //Tabella messaggi
    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT, --ID univoco del contatto
        account_username TEXT,                --Username dell'account locale
        contact_username TEXT,                --Username del contatto
        display_name TEXT                     --Nome visualizzato per il contatto
      )
    ''');

    await db.execute('''
      CREATE TABLE messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT, --ID univoco del messaggio
        account_username TEXT,                --Username dell'account locale
        sender_username TEXT,                 --Username del mittente
        recipient_username TEXT,              --Username del destinatario (se messaggio in privato)
        group_id INTEGER,                     --ID del gruppo (se messaggio di gruppo)
        content TEXT,                         --Contenuto del messaggio
        timestamp INTEGER,                    --Timestamp del messaggio
        is_read INTEGER DEFAULT 0             --Stato di lettura del messaggio
      )
    ''');

    await db.execute('''
      CREATE TABLE groups (
        id INTEGER PRIMARY KEY, --ID univoco del gruppo
        group_name TEXT         --Nome del gruppo
      )
    ''');
  }

  /// Inserisce un messaggio nel database
  Future<int> insertMessage({
    required String senderUsername,
    required String recipientUsername,
    required String content,
    required DateTime timestamp,
  }) 
  async {
    try {
      //Ottiene l'istanza del database
      final db = await this.db;

      //Inserisce il messaggio
      final messageId = await db.insert(
        'messages',
        {
          'account_username': await SessionManager.getUsername() ?? '',
          'sender_username': senderUsername,
          'recipient_username': recipientUsername,
          'content': content,
          'timestamp': timestamp.millisecondsSinceEpoch,
          'is_read': 0, //0 = non letto, 1 = letto
        },
        conflictAlgorithm: ConflictAlgorithm.replace, //Sostituisce in caso di conflitto
      );
      return messageId;
    }
    catch (e) {
      return -1;
    }
  }

  /// Inserisce un gruppo nel database
  Future<void> insertGroup({
    required String groupName,
    required int groupId,
  }) async {
    try {
      final db = await this.db;

      await db.insert(
        'groups',
        {
          'id': groupId,
          'group_name': groupName,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } 
    catch (e) {
      return;
    }
  }

  /// Recupera i messaggi tra due utenti
  Future<List<Map<String, dynamic>>> getConversation({
    required String thisUsername,
    required String otherUsername,
  }) async {
    try {
      final db = await this.db;

      /*
      Per ottenere tutti i messaggi di una chat:
        1. Controlla che siano salvati per l'account che li ha richiesti
        2. Se si controlla che il mittente sia io e il ricevente l'altro
        3. Oppure viceversa (mittente altro, ricevente io)
      Se l'account su cui sono salvati i messaggi non è lo stesso che li richiede non li manda
      */
      final messagesList = await db.query(
        "messages",
        where: "(account_username = ?) AND ((sender_username = ? AND recipient_username = ?) OR (sender_username = ? AND recipient_username = ?))",
        whereArgs: [thisUsername, thisUsername, otherUsername, otherUsername, thisUsername],
        orderBy: "timestamp ASC" //Dal più vecchio al più recente
      );

      //Ritorna i messaggi ottenuti
      return messagesList;
    }
    catch (e) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getHomeScreenData() async {
    try {
      final db = await this.db;
      final currentUsername = await SessionManager.getUsername();

      final conversations = await db.rawQuery('''
        SELECT 
          -- Se io sono il mittente, mostra il destinatario
          -- Altrimenti mostra il mittente
          CASE 
            WHEN m.sender_username = ? THEN m.recipient_username
            ELSE m.sender_username
          END as username,
          
          m.content as last_message,
          MAX(m.timestamp) as last_message_time,
          
          -- Stato di lettura dell'ultimo messaggio (solo se l'ho inviato io)
          CASE
            WHEN m.sender_username = ? THEN m.is_read
            ELSE NULL
          END as last_message_read_status,
          
          --Conta messaggi non letti DA questo specifico utente
          (
            SELECT COUNT(*) 
            FROM messages m2 
            WHERE 
              m2.account_username = ? AND
              m2.sender_username = CASE 
                WHEN m.sender_username = ? THEN m.recipient_username
                ELSE m.sender_username
              END AND
              m2.recipient_username = ? AND
              m2.is_read = 0
          ) as unread_count
          
        FROM messages m
        WHERE m.account_username = ?
        GROUP BY username
        ORDER BY last_message_time DESC
      ''', [
        currentUsername, //Per il CASE username
        currentUsername, //Per il CASE last_message_read_status
        currentUsername, //Per subquery account_username
        currentUsername, //Per subquery CASE
        currentUsername, //Per subquery recipient_username
        currentUsername, //Per WHERE principale
      ]);

      //Lista chat private
      return conversations.map((c) => {
        'username': c['username'],
        'last_message': c['last_message'],
        'last_message_time': c['last_message_time'],
        'unread_count': c['unread_count'],
        'last_message_read_status': c['last_message_read_status'], // 0 = non letto, 1 = letto, null = non inviato da me
      }).toList();
    }
    catch (e) {
      return [];
    }
  }

  Future<int> getUserUnreadMessagesCount(String username) async {
    try {
      final db = await this.db;
      final currentUsername = await SessionManager.getUsername();

      final result = await db.rawQuery('''
        SELECT COUNT(*) as unread_count
        FROM messages
        WHERE 
          account_username = ? AND
          sender_username = ? AND
          recipient_username = ? AND
          is_read = 0
      ''', [currentUsername, username, currentUsername]);

      if (result.isNotEmpty) {
        return result.first['unread_count'] as int;
      } 
      else {
        return 0;
      }
    }
    catch (e) {
      return 0;
    }
  }

  Future<bool> readAllMessagesFromUser(String username) async {
    try {
      final db = await this.db;
      final currentUsername = await SessionManager.getUsername();

      final count = await db.update(
        'messages',
        {'is_read': 1}, //Segna come letti
        where: 'account_username = ? AND sender_username = ? AND recipient_username = ? AND is_read = 0',
        whereArgs: [currentUsername, username, currentUsername],
      );

      return count > 0;
    } 
    catch (e) {
      return false;
    }
  }

  Future<bool> readMarkReceipt(String username) async {
    try {
      final db = await this.db;
      final currentUsername = await SessionManager.getUsername();

      await db.update(
        'messages',
        {'is_read': 1}, //Segna come letti
        where: 'account_username = ? AND sender_username = ? AND recipient_username = ? AND is_read = 0',
        whereArgs: [currentUsername, currentUsername, username],
      );
      return true;
    } 
    catch (e) {
      return false;
    }
  }

  //Inserisce un contatto nel database client
  Future<void> insertContact({
    required String accountUsername,
    required String contactUsername,
    required String displayName,
  }) async {
    try {
      final db = await this.db;

      await db.insert(
        'contacts',
        {
          'account_username': accountUsername,
          'contact_username': contactUsername,
          'display_name': displayName,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } 
    catch (e) {
      return;
    }
  }

  Future<bool> isInContactList(String contactUsername, String? accountUsername) async {
    try {
      final db = await this.db;

      accountUsername ??= await SessionManager.getUsername();

      final result = await db.query(
        'contacts',
        where: 'account_username = ? AND contact_username = ?',
        whereArgs: [accountUsername, contactUsername],
      );

      return result.isNotEmpty;
    } 
    catch (e) {
      return false;
    }
  }

  Future<String> getUserFullName(String username) async {
    try {
      final db = await this.db;

      final result = await db.query(
        'contacts',
        where: 'contact_username = ? AND account_username = ?',
        whereArgs: [username, await SessionManager.getUsername()],
      );

      if (result.isNotEmpty) {
        return result.first['display_name'] as String;
      } 
      else {
        return username; //Ritorna lo username se non trova il nome completo
      }
    } 
    catch (e) {
      return username;
    }
  }

  /// Debug: stampa tutti i messaggi
  Future<void> debugPrintAll() async {
    try {
      final db = await this.db;
      final messages = await db.query('messages');
      
      print("TUTTI I MESSAGGI: ${messages.length}");
      for (var msg in messages) {
        print("   ${msg['sender_username']} → ${msg['recipient_username']}: ${msg['content']} (letto: ${msg['is_read']})");
      }
    } catch (e) {
      print("Errore: $e");
    }
  }

  Future<void> printContacts() async {
    try {
      final db = await this.db;
      final contacts = await db.query('contacts');
      
      print("TUTTI I CONTATTI: ${contacts.length}");
      for (var contact in contacts) {
        print("   ${contact['account_username']} ha in contatti ${contact['contact_username']} come ${contact['display_name']}");
      }
    } catch (e) {
      print("Errore: $e");
    }
  }

  Future<void> printGroups() async {
    try {
      final db = await this.db;
      final groups = await db.query('groups');
      
      print("TUTTI I GRUPPI: ${groups.length}");
      for (var group in groups) {
        print("   Gruppo ${group['id']}: ${group['group_name']}");
      }
    } catch (e) {
      print("Errore: $e");
    }
  }

  /// Elimina il database (SOLO PER DEBUG)
  Future<void> deleteDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'whatsapp_client_messages.db');
      
      await databaseFactory.deleteDatabase(path);
      print("Database eliminato");
      
      //Resetta l'istanza
      _db = null;
    } catch (e) {
      print("Errore eliminazione database: $e");
    }
  }
}