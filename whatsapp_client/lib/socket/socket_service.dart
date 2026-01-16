import "dart:io";
import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:whatsapp_client/crypto/rsa.dart';
import 'package:whatsapp_client/database/db.dart';
import 'package:whatsapp_client/socket/session_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:whatsapp_client/crypto/key_manager.dart';
import 'package:whatsapp_client/cache/pfp_cache.dart';
import 'package:whatsapp_client/navigator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_client/crypto/image_utils.dart';

class SocketService {
  
static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;

  Socket? socket;                           //Socket di connessione
  bool isAuthenticated = false;             //Stato di autenticazione
  String? sessionToken;                     //Token di sessione                
  StreamSubscription? _socketSubscription;  //Sottoscrizione al flusso socket
  RSA? serverKey;                           //Chiave pubblica del server
  RSA? clientKey;                           //Chiavi RSA del client
  String host = "10.0.2.2";                 //Ip per emulatore android
  int port = 1234;                          //Porta di connessione    
  static const _storage = FlutterSecureStorage();   
  String _buffer = "";               //Buffer per i dati in arrivo           

  SocketService._internal();

  //Map per gestire le risposte che richiedono un completamento
  final Map<String, Completer<Map<String, dynamic>>> _pendingRequests = {};

  //Stream per notificare aggiornamenti alla home screen
  final _homeUpdateController = StreamController<void>.broadcast();
  Stream<void> get onHomeNeedsUpdate => _homeUpdateController.stream;

  //Stream per notificare aggiornamenti alla chat
  final _chatUpdateController = StreamController<void>.broadcast();
  Stream<void> get onChatNeedsUpdate => _chatUpdateController.stream;

  //Stream per notificare errori di connessione
  final _connectionErrorController = StreamController<String>.broadcast();
  Stream<String> get onConnectionError => _connectionErrorController.stream;


  //Gestione logica di riconnessione al server in caso di timeout
  int _reconnectAttempts = 0;
  Timer? _reconnectTimer;

  void setHost(String newHost) {
    host = newHost;
  }

  void setPort(int newPort) {
    port = newPort;
  }

  /// Carica la configurazione del server da SharedPreferences
  Future<void> loadServerConfig() async {
    
    //Ottiene i valori salvati
    final savedIp = await _storage.read(key: 'server_ip');
    final savedPortString = await _storage.read(key: 'server_port');
    final savedPort = savedPortString != null ? int.tryParse(savedPortString) : null;
    
    //Aggiorna le variabili di istanza se i valori sono presenti
    if (savedIp != null) { host = savedIp; }
    if (savedPort != null) { port = savedPort; }
  }

  /// Connessione al server socket con timeout
  Future<void> connect({Duration timeout = const Duration(seconds: 5)}) async {
    await loadServerConfig();
    
    //Pulisce buffer prima di connettersi
    _buffer = "";
    
    //Cancella subscription precedente se esiste
    await _socketSubscription?.cancel();
    _socketSubscription = null;
    
    //Chiude socket precedente se esiste
    socket?.destroy();
    socket = null;

    try {
      socket = await Socket.connect(host, port, timeout: timeout);

      _startListening();
      
    } on SocketException catch (e) {
      throw Exception("Impossibile connettersi al server: $e");
    } on TimeoutException catch (e) {
      throw Exception("Timeout: il server non risponde: $e");
    } catch (e) {
      throw Exception("Errore di connessione: $e");
    }
  }

  bool isConnected() {
    return socket != null;
  }

  void saveClientKey(RSA keys) {
    clientKey = keys;
  }

  Future<void> sendClientPublicKey(RSA keys) async {
    saveClientKey(keys);
    
    final msg = {
      "type": "client_pub_key",
      "n": keys.n.toString(),
      "e": keys.e.toString(),
    };
    
    _safeWrite(jsonEncode(msg));
  }

  void disconnect() {
    _socketSubscription?.cancel();
    socket?.close();
  }

  //Scrittura su socket gestendo errori
  void _safeWrite(String data) {
    try {
      socket?.writeln(data);
    } catch (e) {
      print("Errore in scrittura socket: $e");
      _handleSocketErrorOrDone();
    }
  }

  //Verifica la sessione salvata e fa il login in automatico
  Future<bool> verifySession() async {
    final token = await SessionManager.getSession();
    
    if (token == null || token.isEmpty) {
      return false;
    }

    //Se non riesce a trovare le chiavi di una sessione errore
    if (clientKey == null) {
      clientKey = await KeyManager.loadKeys();
      if (clientKey == null) {
        await SessionManager.clearSession();
        return false; //Chiavi non disponibili
      }
    }

    print("Chiave client caricata: n=${clientKey!.n}, e=${clientKey!.e}");
    print("Verifica sessione con token: $token");

    final msg = {
      "type": "verify_session",
      "session_token": serverKey?.encryptWithPublicKey(token), //cifa il token
    };

    _safeWrite(jsonEncode(msg));

    print(msg);

    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests["verify_session_response"] = completer;

    final response = await completer.future;

    if (response['status'] == 'success') {
      sessionToken = token;
      isAuthenticated = true;
      return true;
    }

    //Se la sessione non è valida viene cancellata
    await SessionManager.clearSession();
    return false;
  }

  //Logout
  Future<void> logout() async {
    //Invia richiesta di logout al server
    if (isAuthenticated) {
      _safeWrite(jsonEncode({"type": "logout"}));
    }

    //Cancella la sessione salvata
    await SessionManager.clearSession();
    sessionToken = null;
    isAuthenticated = false;
  }

  void _startListening() {
    _socketSubscription = socket?.listen(
      (data) {
        try {
          //Decodifica i dati ricevuti
          _buffer += utf8.decode(data);
          _processBuffer();
        } catch (e) {
          print("Errore nella ricezione dei dati: $e");
        }
      },
      onError: (error) {
        print("Errore socket: $error");
        _handleSocketErrorOrDone();
      },
      onDone: () {
        print("Connessione chiusa");
        _handleSocketErrorOrDone();
      },
      cancelOnError: true,
    );
  }

  void _handleSocketErrorOrDone() async {
    print("Tentativo di riconnessione in corso...");
    if (_reconnectTimer != null && _reconnectTimer!.isActive) return;
    _reconnectAttempts++;
    final delay = Duration(seconds: 1 * _reconnectAttempts);
    _reconnectTimer = Timer(delay, () async {
      try {
        //Cancella la vecchia subscription
        await _socketSubscription?.cancel();
        _socketSubscription = null;

        //Chiude la vecchia socket
        socket?.destroy();
        socket = null;

        //Riconnessione
        await connect();
        
        //Aspetta per ricevere la chiave pubblica del server
        await Future.delayed(Duration(milliseconds: 500));

        final hasSession = await verifySession();

        if (!hasSession) {
          _connectionErrorController.add("Sessione scaduta. Effettua il login.");
          print("Sessione non valida dopo riconnessione.");
          Navigator.of(navigatorKey.currentContext!).pushReplacementNamed('splash_screen');
          print("Sessione non valida dopo asdasriconnessione.");
          return;
        }
        
        print("Riconnesso al server.");
        _reconnectAttempts = 0;
      } 
      catch (e) {
        print("Riconnessione fallita: $e");
        if (_reconnectAttempts < 5) {
          _handleSocketErrorOrDone();
        } else {
          _connectionErrorController.add("Impossibile riconnettersi al server.");
        }
      }
    });
  }

  void _processBuffer() {
    while(_buffer.contains('\n')) {
      //Trova la fine del primo messaggio
      final newLineIndex = _buffer.indexOf('\n');

      //Estrae il messaggio completo
      final line = _buffer.substring(0, newLineIndex).trim();

      //Rimuove dal buffer la riga processata
      _buffer = _buffer.substring(newLineIndex + 1);

      //Se la riga è vuota la salta
      if (line.isEmpty) continue;

      try {
        final response = jsonDecode(line);
        
        //Ottiene il tipo di risposta
        final type = response['type'];

        //Risposte che non necessitano di completer
        switch(type) {
          //Ricezione della chiave pubblica del server
          case "pub_key":
            serverKey = RSA.publicKey(
              n: BigInt.parse(response['n']), 
              e: BigInt.parse(response['e'])
            );
            print("Chiave server ricevuta: n=${serverKey!.n}, e=${serverKey!.e}");
          break;

          case "message":
            _handleIncomingMessage(response);
          break;

          case "sync_message":
            _handleSyncMessage(response);
          break;

          case "read_receipt":
            _handleReadReceipt(response);
          break;

          case "contact_status_update":
            print("object");
            _homeUpdateController.add(null);
            _chatUpdateController.add(null);
          break;

          case "group_created":
            _handleGroupCreated(response);
          break;

          default:
          break;
        }

        //Controlla se la risposta corrisponde a una richiesta pendente
        if (_pendingRequests.containsKey(type)) {
          _pendingRequests[type]!.complete(response);
          _pendingRequests.remove(type);
        }
      }
      catch (e) {
        continue;
      }
    }
  }

  Future<bool> register({
    required String fullName,
    required String username,
    required String password,
  }) async {
    final msg = {
      "type": "register",     //Tipo socket: registrazione
      "fullname": fullName,   //Nome e cognome
      "username": username,   //Username
      "password": serverKey?.encryptWithPublicKey(password), //Password cifrata
    };

    //Invia la richiesta di registrazione
    _safeWrite(jsonEncode(msg));

    //Crea un completer per la risposta
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests["register_response"] = completer;

    //Attende la risposta
    final response = await completer.future;

    //Controlla lo stato della registrazione
    return response['status'] == 'success';
  }

  Future<String> login({
    required String username,
    required String password,
  }) async {
    final msg = {
      "type": "login",        //Tipo socket: login
      "username": username,   //Username
      "password": serverKey?.encryptWithPublicKey(password), //Password cifrata
    };

    //Invia la richiesta di login
    _safeWrite(jsonEncode(msg));

    //Crea un completer per la risposta
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests["login_response"] = completer;

    //Attende la risposta
    final response = await completer.future;

    //Controlla lo stato della registrazione
    final status = response['status'];

    if (status == 'success') {
      sessionToken = clientKey?.decryptWithPrivateKey(response['token']);
      //Salva la sessione sul dispositivo
      isAuthenticated = true;
      await SessionManager.saveSession(
        sessionToken: sessionToken!,
        username: username,
        fullName: response['fullname'],
      );
    }
    return "$status";
  }

  Future<List<Map<String, dynamic>>> searchUsers({
    required String name, //Pattern del nome da ricercare
  }) async {
    final msg = {
      "type": "search_users", //Tipo socket: ricerca utenti
      "name_pattern": name,   //Query di ricerca
    };

    //Invia la richiesta di ricerca utenti
    _safeWrite(jsonEncode(msg));

    //Crea un completer per la risposta
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests["search_users_response"] = completer;

    //Attende la risposta
    final response = await completer.future;

    //Restituisce la lista degli utenti trovati
    return List<Map<String, dynamic>>.from(response['results']);
  }

  Future<List<Map<String, dynamic>>> getUserPublicKeys({
    required String username,
  }) 
  async {
    final msg = {
      "type": "get_user_pub_keys", //Tipo socket: richiesta chiave pubblica utente
      "username": username,       //Username dell'utente
    };

    //Invia la richiesta
    _safeWrite(jsonEncode(msg));

    //Crea un completer per la risposta
    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests["get_user_pub_keys_response"] = completer;

    //Attende la risposta
    final response = await completer.future;

    //Ritorna la lista di chiavi pubbliche
    final keys = (response['keys'] as List<dynamic>).map((key) {
      //Decripta il token con la chiave privata del client
      final encryptedToken = key['token'] as String;
      final decryptedToken = clientKey?.decryptWithPrivateKey(encryptedToken);
      
      return {
        'token': decryptedToken ?? encryptedToken, // Token decriptato
        'n': key['n'].toString(),
        'e': key['e'].toString(),
      };
    }).toList();
    return keys;
  }

  Future<void> sendMessage({
    required String recipientUsername,
    required String message,
    required int timestamp,
    required List<Map<String, dynamic>> keys,
  }) async {
    //Invia il messaggio a tutte le sessioni dell'utente criptandolo ogni volta con la chiave giusta
    for(var key in keys) {
      final recipientSessionRSAkey = RSA.publicKey(
        n: BigInt.parse(key['n']),
        e: BigInt.parse(key['e']),
      );

      //Cripta il messaggio con la propria chiave privata
      final signedMessage = clientKey!.encryptWithPrivateKey(message);
      //Poi cripta con pubblica destinatario
      final encryptedMessage = recipientSessionRSAkey.encryptWithPublicKey(signedMessage);

      final msg = {
        "type": "message",                                                 //Tipo socket: messaggio
        "receiver_token": serverKey?.encryptWithPublicKey(key['token']),   //Sessione destinatario cifrata
        "content": encryptedMessage,                                       //Contenuto messaggio
        "timestamp": timestamp,                                            //Timestamp messaggio
      };

      _safeWrite(jsonEncode(msg));
    }

    //Sincronizza il messaggio con le altre sessioni del mittente
    final username = await SessionManager.getUsername();
    final myKeys = await getUserPublicKeys(username: username!);

    for(var myKey in myKeys) {
      if (myKey['token'] == sessionToken) {
        continue; //Salta la sessione corrente
      }

      final mySessionRSAkey = RSA.publicKey(
        n: BigInt.parse(myKey['n']),
        e: BigInt.parse(myKey['e']),
      );

      //Cripta il messaggio con la propria chiave privata
      final signedMessage = clientKey!.encryptWithPrivateKey(message);
      //Poi cripta con pubblica mittente dell'altra sessione
      final encryptedMessage = mySessionRSAkey.encryptWithPublicKey(signedMessage);

      final syncMessage = {
        "type": "sync_message",                                            //Tipo socket: sincronizzazione messaggio
        "receiver_token": serverKey?.encryptWithPublicKey(myKey['token']), //Sessione mittente cifrata
        "content": encryptedMessage,                                       //Contenuto messaggio
        "recipient_username": recipientUsername,                           //Username destinatario
        "timestamp": timestamp,                                           //Timestamp messaggio
        "sender_pub_key_n": clientKey!.n.toString(), 
        "sender_pub_key_e": clientKey!.e.toString(),
      };
      _safeWrite(jsonEncode(syncMessage));
    }

    final db = DatabaseHelper();
    final senderUsername = await SessionManager.getUsername();
    final isInContacts = await db.isInContactList(recipientUsername, senderUsername);
      
    if (!isInContacts) {      
      // Ottieni il nome completo del destinatario
      final fullname = await getUserFullname(recipientUsername);
      
      //Aggiunge il contatto
      await db.insertContact(
        accountUsername: senderUsername!,
        contactUsername: recipientUsername,
        displayName: fullname,
      );
            
      //Carica foto profilo in background
      ProfilePictureCache().getProfilePicture(recipientUsername);

    }
    //Notifica aggiornamento alla home screen
    _homeUpdateController.add(null);
    _chatUpdateController.add(null);
  }

  void _handleIncomingMessage(Map<String, dynamic> response) async {
    //Estrae il contenuto del messaggio criptato
    final encryptedMessageContent = response['content'] as String;

    //Ottiene le chiavi del mittente
    final senderKey = RSA.publicKey(
      n: BigInt.parse(response['sender_pub_key_n']),
      e: BigInt.parse(response['sender_pub_key_e']),
    );

    //Decripta il messaggio
    final signedMessage = clientKey!.decryptWithPrivateKey(encryptedMessageContent);

    //Poi decripta con pubblica mittente (verifica firma)
    final decryptedMessage = senderKey.decryptWithPublicKey(signedMessage);

    //Salva il messaggio nel database locale
    final username = await SessionManager.getUsername();

    //Ottiene il timestamp
    final timestamp = DateTime.fromMillisecondsSinceEpoch(response['timestamp']);

    if (username != null) {
      final db = DatabaseHelper();

      final sender = response['sender_username'] as String;

      //Inserisce il messaggio nel database
      await db.insertMessage(
        senderUsername: sender,
        recipientUsername: username,
        content: decryptedMessage,
        timestamp: timestamp,
      );

      //Verifica se il mittente è nella lista contatti, altrimenti lo aggiunge
      if (!await db.isInContactList(sender, username)) {
        //Server
        await insertContactOnServer(sender);

        //Client
        await db.insertContact(
          accountUsername: username,
          contactUsername: sender,
          displayName: await getUserFullname(sender), //Usa il fullname come display name
        );
      }

      //Notifica l'arrivo del messaggio
      _homeUpdateController.add(null);
      _chatUpdateController.add(null);
    }
  }

  Future<String> getUserFullname(String username) async {
    final request = {
      "type": "get_user_fullname",
      "username": username
    };

    _safeWrite(jsonEncode(request));

    final completer = Completer<Map<String, dynamic>>();
    _pendingRequests["get_user_fullname_response"] = completer;

    final response = await completer.future;

    return response['fullname'] as String;
  }

  void _handleSyncMessage(Map<String, dynamic> response) async {
    try {
      final recipientUsername = response['recipient_username'] as String;
      final encryptedMessageContent = response['content'] as String;

      //Ottiene le chiavi del mittente
      final senderKey = RSA.publicKey(
        n: BigInt.parse(response['sender_pub_key_n']),
        e: BigInt.parse(response['sender_pub_key_e']),
      );

      //Decripta il messaggio
      final signedMessage = clientKey!.decryptWithPrivateKey(encryptedMessageContent);

      //Poi decripta con pubblica mittente (verifica firma)
      final decryptedMessage = senderKey.decryptWithPublicKey(signedMessage);

      //Salva il messaggio nel database locale
      final username = await SessionManager.getUsername();

      if (username != null) {
        final db = DatabaseHelper();

        //Inserisce il messaggio nel database
        await db.insertMessage(
          senderUsername: response['sender_username'],
          recipientUsername: recipientUsername,
          content: decryptedMessage,
          timestamp: DateTime.fromMillisecondsSinceEpoch(response['timestamp']),
        );

        //Notifica l'arrivo del messaggio
        _homeUpdateController.add(null);
        _chatUpdateController.add(null);
      }
    }
    catch (e) {
      return;    
    }
  }

  /// Dice al server che questo account ha letto i messaggi di senderUsername
  Future<void> sendReadReceipt(String senderUsername) async {
    final msg = {
      "type": "read_receipt",
      "sender_username": senderUsername,
    };

    _safeWrite(jsonEncode(msg));
  }

  void _handleReadReceipt(Map<String, dynamic> response) async {
    try {
      final recipientUsername = response['recipient_username'] as String;
      final readByMe = response['read_by_me'] as bool? ?? false;
      final db = DatabaseHelper();

      if (readByMe) {
        //Se read_by_me è true: qualcuno ha letto i MIEI messaggi
        //Devo marcare come letti i messaggi che HO INVIATO a recipientUsername
        final updated = await db.readMarkReceipt(recipientUsername);
        
        if (updated) {
          _homeUpdateController.add(null);
          _chatUpdateController.add(null);
        }
      } 
      else {
        // Se read_by_me è false: IO ho letto i messaggi di recipientUsername
        // Marca i messaggi ricevuti come letti (sincronizzazione tra sessioni)
        final updated = await db.readAllMessagesFromUser(recipientUsername);
        
        if (updated) {
          _homeUpdateController.add(null);
          _chatUpdateController.add(null);
        }
      }
    }
    catch (e) {
      return;    
    }
  }

  //Carica foto profilo
  Future<bool> uploadProfilePicture({
    required String username,
    required String imageBase64,
  }) async {
    try {
      final request = {
        'type': 'upload_profile_picture',
        'username': username,
        'image': imageBase64,
      };
      _safeWrite(jsonEncode(request));
      
      final completer = Completer<Map<String, dynamic>>();
      _pendingRequests['upload_profile_picture_response'] = completer;
      final response = await completer.future;

      if (response['status'] == 'success') {
        return true;
      } 
      else {
        return false;
      }
    } 
    catch (e) {
      return false;
    }
  }

  /// Scarica foto profilo
  Future<String?> getProfilePicture(String username) async {
    try {
      final request = {
        'type': 'get_profile_picture',
        'username': username,
      };
      _safeWrite(jsonEncode(request));

      final completer = Completer<Map<String, dynamic>>();
      _pendingRequests['get_profile_picture_response'] = completer;
      final response = await completer.future;

      if (response['status'] == 'success') {
        return response['image'] as String; //Base64
      } else {
        return null;
      }
    } 
    catch (e) {
      return null;
    }
  }

  Future<void> insertContactOnServer(String contactUsername) async {
    try {
      final request = {
        'type': 'insert_contact',
        'contact_username': contactUsername,
      };
      _safeWrite(jsonEncode(request));

      //Non attende risposta
    } 
    catch (e) {
      return;
    }
  }

  Future<Map<String,bool>> getContactsStatus() async {
    try {
      final request = {
        'type': 'get_contacts_status',
      };
      _safeWrite(jsonEncode(request));

      final completer = Completer<Map<String, dynamic>>();
      _pendingRequests['get_contacts_status_response'] = completer;
      final response = await completer.future;

      if (response['status'] == 'success' && response['contacts_status'] is List) {
        final List contacts = response['contacts_status'];
        final Map<String, bool> result = {
          for (var c in contacts)
            c['username'] as String: (c['status'] == 'online')
        };
        return result;
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  Future<bool> isUserOnline(String username) async {
    try {
      final request = {
        'type': 'is_user_online',
        'username': username,
      };
      _safeWrite(jsonEncode(request));

      final completer = Completer<Map<String, dynamic>>();
      _pendingRequests['is_user_online_response'] = completer;
      final response = await completer.future;

      if (response['status'] == 'success') {
        return response['is_online'] as bool;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  Future<void> createGroup({
    required String name,
    required List<String> members,
    XFile? image,
  }) 
  async {
    //Converte l'immagine profilo in base64
    final imageBase64 = image != null ? await ImageUtils.xFileToBase64(image) : null;

    final request = {
      'type': 'create_group',
      'name': name,
      'members': members,
      'profile_picture': imageBase64,
    };
    _safeWrite(jsonEncode(request));
  }

  Future<void> _handleGroupCreated(Map<String, dynamic> response) async {
    try {
      final groupName = response['group_name'] as String;
      final groupId = response['group_id'] as int;

      final db = DatabaseHelper();
      await db.insertGroup(
        groupId: groupId,
        groupName: groupName,
      );

      //Notifica aggiornamento alla home screen
      _homeUpdateController.add(null);
    } catch (e) {
      return;    
    }
  }
}