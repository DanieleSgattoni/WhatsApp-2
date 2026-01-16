import 'dart:io';
import 'dart:convert';
import 'package:whatsapp_server/rsa.dart';
import 'package:whatsapp_server/db.dart';
import 'package:whatsapp_server/password_handler.dart';
import 'package:whatsapp_server/session_manager.dart';

class ClientHandler {
  String? sessionToken;
  String? authenticatedUsername;
  Socket client;
  RSA? clientKey;
  RSA serverKey;
  String _buffer = "";
  late String clientId;

  ClientHandler(this.client, this.serverKey);

  void start() {
    clientId = '${client.remoteAddress.address}:${client.remotePort}';

    try {
      print("[CLIENT $clientId] Connesso.");

      //Invio al client della chiave pubblica del server (n,e)
      final pubKey = jsonEncode({
        "type": "pub_key",
        "n": serverKey.n.toString(),
        "e": serverKey.e.toString(),
      });
      client.writeln(pubKey);
      print("[CLIENT $clientId] Chiave pubblica inviata.");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella gestione del client: $e");
      client.destroy();
      return;
    }

    _listenClient();
  }

  void _listenClient() {
    client.listen(
      (data) {
        try {
          //Aggiunge dati al buffer
          _buffer += utf8.decode(data);
          
          //Processa tutti i messaggi completi
          _processBuffer();
          
        } catch (e) {
          print("[CLIENT $clientId] Errore decodifica dati: $e");
        }
      },
      onError: (error) {
        print("[CLIENT $clientId] Errore: $error");
        _disconnect();
      },
      onDone: () {
        print("[CLIENT $clientId] Disconnesso");
        _disconnect();
      },
    );
  }

  void _disconnect() {
    if (authenticatedUsername != null) {
      removeConnectedClient(sessionToken!);
      print("[CLIENT $clientId] '$authenticatedUsername' rimosso dai client connessi (token: $sessionToken)");
    }
    
    //Chiude socket se ancora aperto
    try {
      client.close();
    } catch (e) {
      //Socket già chiuso
    }
  }

  void _processBuffer() {
    while (_buffer.contains('\n')) {
      //Trova la fine del primo messaggio
      final newLineIndex = _buffer.indexOf('\n');

      //Estrae il messaggio completo
      final line = _buffer.substring(0, newLineIndex).trim();

      //Rimuove dal buffer la riga processata
      _buffer = _buffer.substring(newLineIndex + 1);

      //Se la riga è vuota la salta
      if (line.isEmpty) continue;

      try {
        //Decodifica i dati ricevuti in formato JSON
        final request = jsonDecode(line);

        print("[CLIENT $clientId] Ricevuta richiesta di tipo '${request['type']}'.");
        print("[CLIENT $clientId] Dati: $request");

        //Ottiene il tipo di richiesta
        final type = request['type'];
        
        //Gestione delle richieste
        switch (type) {
          //Gestione registrazione di un utente
          case "register":
            final username = request['username'];

            if(DatabaseHelper.userExists(username)) {
              client.writeln(jsonEncode({
                "type": "register_response",
                "status": "username_taken",
              }));
              print("[CLIENT $clientId] Registrazione fallita: username '$username' già esistente.");
            }
            else {
              _handleRegister(request);
              client.writeln(jsonEncode({
                "type": "register_response",
                "status": "success",
              }));
            }
          break;

          case "login":
            final username = request['username'];

            if (!DatabaseHelper.userExists(username)) {
              client.writeln(jsonEncode({
                "type": "login_response",
                "status": "user_not_found",
              }));
              print("[CLIENT $clientId] Login fallito: utente '$username' non trovato.");
            }
            else {
              authenticatedUsername = _handleLogin(request);
              clientId = '${client.remoteAddress.address}:${client.remotePort} - $authenticatedUsername';
            }
          break;

          case "verify_session":
            print("[CLIENT $clientId] Verifica sessione richiesta.");
            authenticatedUsername = _handleVerifySession(request);
            clientId = '${client.remoteAddress.address}:${client.remotePort} - $authenticatedUsername';
          break;

          case "logout":
            if (authenticatedUsername != null) {
              removeConnectedClient(sessionToken!);
              removeSession(sessionToken!);
              print("[CLIENT $clientId] Logout: $authenticatedUsername");
              authenticatedUsername = null;
            }
          break;

          case "client_pub_key":
            //Riceve la chiave pubblica del client
            final clientN = BigInt.parse(request['n'] as String);
            final clientE = BigInt.parse(request['e'] as String);
            clientKey = RSA.publicKey(n: clientN, e: clientE);
            print("[CLIENT $clientId] Chiave pubblica del client ricevuta: n=$clientN, e=$clientE");
          break;

          case "search_users":
            if (authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "search_users_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Richiesta di ricerca utente non autenticata.");
              break;
            }
            _handleSearchUser(request);
          break;

          case "get_user_pub_keys":
            if (authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "get_user_pub_keys_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Richiesta di chiavi pubbliche non autenticata.");
              break;
            }
            _handleGetUserPublicKeys(request);
          break;

          case "message":
            if (authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "message_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Richiesta di invio messaggio non autenticata.");
              break;
            }
            _handleSendMessage(request);
          break;

          case "sync_message":
            if (authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "sync_message_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Richiesta di sync message non autenticata.");
              break;
            }
            _handleSyncMessage(request);
          break;

          case "get_user_fullname":
            _handleGetUserFullname(request);
          break;

          case "upload_profile_picture":
            if (authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "upload_profile_picture_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Upload foto profilo non autenticato.");
              break;
            }
            _handleUploadProfilePicture(request);
          break;

          case "get_profile_picture":
            _handleGetProfilePicture(request);
          break;

          case "read_receipt":
            if (authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "read_receipt_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Invio conferma di lettura non autenticato.");
              break;
            }
            _handleSendReadReceipts(request);
          break;

          case "insert_contact":
            if(authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "insert_contact_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Inserimento contatto non autenticato.");
              break;
            }
            _handleAddContact(request);
          break;

          case "get_contacts_status":
            if(authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "get_contacts_status_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Richiesta stato contatti non autenticata.");
              break;
            }
            _handleGetContactsStatus(request);
          break;

          case "is_user_online":
            _handleIsUserOnline(request);
          break;

          case "create_group":
            if(authenticatedUsername == null) {
              client.writeln(jsonEncode({
                "type": "create_group_response",
                "status": "not_authenticated",
              }));
              print("[CLIENT $clientId] Creazione gruppo non autenticata.");
              break;
            }
            _handleCreateGroup(request);
          break;

          default:
            print("[CLIENT $clientId] Tipo di richiesta sconosciuto: $type");
          break;
        }
      }
      catch (e) {
        print("Errore nella decodifica dei dati: $e");
      }
    }
  }

  void _handleRegister(Map<String, dynamic> request) {
    try {
      final username = request['username'] as String;
      final fullname = request['fullname'] as String;
      final decryptedPassword = serverKey.decryptWithPrivateKey(request['password'] as String);
      DatabaseHelper.addUser(
        username, //username univoco
        fullname, //nome e cognome
        hashPassword(decryptedPassword) //password hashata
      );
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella registrazione: $e");
    }
  }

  String? _handleLogin(Map<String, dynamic> request) {
    try {
      final username = request['username'] as String;
      //Decrypta la password inviata dal client
      final password = serverKey.decryptWithPrivateKey(request['password'] as String);
      //Ottiene i dati dell'utente dal database
      final userData = DatabaseHelper.getUser(username)!;

      //Ottiene la password hashata memorizzata
      final storedHashedPassword = userData['hashed_password'] as String;

      //Verifica la password
      if (!verifyPassword(password, storedHashedPassword)) {
        //Se non corrisponte invia risposta di errore
        client.writeln(jsonEncode({
          "type": "login_response",
          "status": "invalid_password",
        }));
        print("[CLIENT $clientId] Login fallito: password non valida per l'utente '$username'.");
        return null;
      }

      //Se la password è corretta genera il token di sessione
      sessionToken = generateSessionToken();

      //Salva la sessione nel server
      addSession(sessionToken!, username, clientKey);

      //Aggiunge il client alla lista dei connessi
      addConnectedClient(sessionToken!, client);

      //Invia risposta di successo con il token di sessione
      client.writeln(jsonEncode({
        "type": "login_response",
        "status": "success",
        "token": clientKey?.encryptWithPublicKey(sessionToken!),            //Token da salvare nel client
        "username": username,             //Username
        "fullname": userData['fullname'], //Nome completo
      }));

      //Invia al client i messaggi in attesa
      _sendPendingMessages();
      _sendPendingReadReceipts();

      return username;
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nel login: $e");
      return null;
    }
  }

  String? _handleVerifySession(Map<String, dynamic> request) {
    try {
      final newSessionToken = serverKey.decryptWithPrivateKey(request['session_token'] as String);
      print("[CLIENT $clientId] Verifica sessione con token: $newSessionToken");
      //Se il token non è valido
      if (!isTokenValid(newSessionToken)) {
        client.writeln(jsonEncode({
          "type": "verify_session_response",
          "status": "invalid_session",
        }));
        print("[CLIENT $clientId] Sessione non valida.");
        return null;
      }

      //Se valido connette l'utente
      final username = getUsernameFromToken(newSessionToken)!;
      sessionToken = newSessionToken;
      addConnectedClient(sessionToken!, client);

      final userData = DatabaseHelper.getUser(username)!;

      //Invia i dati all'utente
      client.writeln(jsonEncode({
        "type": "verify_session_response",
        "status": "success",
        "username": username,
        "fullname": userData['fullname'],
      }));

      //Ottiene la chiave pubblica della sessione
      final sessionPublicKey = DatabaseHelper.getSessionPublicKey(newSessionToken);
      clientKey = RSA.publicKey(
        n: BigInt.parse(sessionPublicKey['public_key_n']),
        e: BigInt.parse(sessionPublicKey['public_key_e']),
      );

      //Invia al client i messaggi in attesa
      _sendPendingMessages();
      _sendPendingReadReceipts();

      print("[CLIENT $clientId] Sessione verificata: $username");

      return username;
    }
    catch (e) {
      print("[CLIENT $clientId] Errore verifica sessione: $e");
      
      client.writeln(jsonEncode({
        "type": "verify_session_response",
        "status": "error",
      }));
      return null;
    }
  }

  void _handleSearchUser(Map<String, dynamic> request) {
    print("[CLIENT $clientId] Gestione ricerca utente: $request");
    try {
      final namePattern = request['name_pattern'] as String;

      //Ricerca nel database
      final results = DatabaseHelper.searchUsers(namePattern);

      //Invia i risultati al client
      client.writeln(jsonEncode({
        "type": "search_users_response",
        "results": results,
      }));

      print("[CLIENT $clientId] Inviati ${results.length} risultati per la ricerca '$namePattern'.");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella ricerca utente: $e");

      client.writeln(jsonEncode({
        "type": "search_users_response",
        "results": [],
      }));
    }
  }

  void _handleGetUserPublicKeys(Map<String, dynamic> request) {
    final username = request['username'] as String;
    final keys = DatabaseHelper.getUserPublicKeys(username);
    final response = {
      "type": "get_user_pub_keys_response",
      "username": username,
      "keys": keys?.map((key) => {
        'token': clientKey?.encryptWithPublicKey(key['token']!),
        'n': key['public_key_n'],
        'e': key['public_key_e'],
      }).toList() ?? [],
    };

    print("[CLIENT $clientId] Risposta chiavi pubbliche: $response");

    client.writeln(jsonEncode(response));

    print("[CLIENT $clientId] Inviate ${keys?.length ?? 0} chiavi pubbliche per l'utente '$username'.");
    print("[CLIENT $clientId] Chiavi: $keys");
  }

  void _handleSendMessage(Map<String, dynamic> request) {
    try {
      final recipientToken = serverKey.decryptWithPrivateKey(request['receiver_token'] as String);
      final messageContent = request['content'] as String; //Ancora criptato
      final timestamp = request['timestamp'];

      print("[CLIENT $clientId] Invio messaggio al token destinatario: $recipientToken (${getUsernameFromToken(recipientToken)})");

      //Ottiene il socket del destinatario attraverso la sessione
      final recipientSocket = getClientSocket(recipientToken);

      //Se l'utente non è connesso mette il messaggio in attesa
      if (recipientSocket == null) {
        print("[CLIENT $clientId] Destinatario non connesso. Messaggio in attesa di essere inviato.");

        //Aggiunge il messaggio in attesa nel database
        DatabaseHelper.addPendingMessage(
          recipientToken: recipientToken,
          senderUsername: authenticatedUsername!,
          senderPublicKey: clientKey!,
          message: messageContent,
          timestamp: timestamp,
        );
      }

      //Invia il messaggio al destinatario
      recipientSocket?.writeln(jsonEncode({
        "type": "message",                            //Tipo di messaggio
        "sender_username": authenticatedUsername,     //Username del mittente      
        "sender_pub_key_n": clientKey!.n.toString(),  //Chiave pubblica mittente n
        "sender_pub_key_e": clientKey!.e.toString(),  //Chiave pubblica mittente e
        "content": messageContent,
        "timestamp": timestamp,
      }));
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nell'invio del messaggio: $e");
    }
  }

  void _handleSyncMessage(Map<String, dynamic> request) {
    print("[CLIENT $clientId] Gestione sync message: $request");
    
    try {
      //Token sessione destinatario
      final recipientToken = serverKey.decryptWithPrivateKey(request['receiver_token'] as String);

      //Nome del destinatario
      final recipientUsername = request['recipient_username'] as String;

      //Contenuto del messaggio
      final messageContent = request['content'] as String; //Ancora criptato
      final timestamp = request['timestamp'];

      //Chiave pubblica mittente
      final senderPublicKeyN = BigInt.parse(request['sender_pub_key_n'] as String);
      final senderPublicKeyE = BigInt.parse(request['sender_pub_key_e'] as String);

      print("[CLIENT $clientId] Sincronizzazione messaggio al token destinatario: $recipientToken (${getUsernameFromToken(recipientToken)})");

      //Ottiene il socket del destinatario attraverso la sessione
      final recipientSocket = getClientSocket(recipientToken);

      //Se l'utente non è connesso aggiunge il messaggio in attesa
      if (recipientSocket == null) {
        print("[CLIENT $clientId] Destinatario non connesso. Messaggio in attesa di essere inviato.");

        //Aggiunge il messaggio in attesa nel database
        DatabaseHelper.addPendingMessage(
          recipientToken: recipientToken,
          senderUsername: authenticatedUsername!,
          receiverUsername: recipientUsername,
          senderPublicKey: clientKey!,
          message: messageContent,
          timestamp: timestamp,
        );

        return;
      }

      //Invia il messaggio di sincronizzazione al destinatario
      recipientSocket.writeln(jsonEncode({
        "type": "sync_message",
        "sender_username": authenticatedUsername,
        "sender_token": sessionToken,
        "sender_pub_key_n": senderPublicKeyN.toString(),
        "sender_pub_key_e": senderPublicKeyE.toString(),
        "recipient_username": recipientUsername,
        "content": messageContent,
        "timestamp": timestamp,
      }));
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella gestione sync message: $e");
    }
  }

  /// Invia i messaggi in attesa al client dopo la connessione
  Future<void> _sendPendingMessages() async {
    try {
      //Ottiene i messaggi in attesa per questo token di sessione
      final pendingMessages = DatabaseHelper.getPendingMessages(sessionToken!);

      if (pendingMessages.isEmpty) {
        print("[CLIENT $clientId] Nessun messaggio in attesa da inviare.");
        return;
      }

      print("[CLIENT $clientId] Invio di ${pendingMessages.length} messaggi in attesa.");

      //Invia ogni messaggio in attesa
      for (final msg in pendingMessages) {
        //Username mittente
        final senderUsername = msg['sender_username'] as String;

        //Username destinatario (per sync message)
        final recipientUsername = msg['receiver_username'] as String?;

        //Contenuto del messaggio (criptato)
        final messageContent = msg['message'] as String;

        final timestamp = msg['timestamp'];

        //Chiave pubblica del mittente
        final senderKey = RSA.publicKey(
          n: BigInt.parse(msg['sender_pub_key_n'] as String),
          e: BigInt.parse(msg['sender_pub_key_e'] as String),
        );

        final isSyncMessage = recipientUsername != null;

        if (isSyncMessage) {
          client.writeln(jsonEncode({
            "type": "sync_message",
            "sender_username": senderUsername,          //Io (mittente)
            "sender_token": sessionToken,               //Token della mia sessione originale
            "sender_pub_key_n": senderKey.n.toString(),
            "sender_pub_key_e": senderKey.e.toString(),
            "recipient_username": recipientUsername,    //
            "content": messageContent,
            "timestamp": timestamp,
          }));
          
          print("[CLIENT $clientId] Sync message pendente inviato (da: $senderUsername a: $recipientUsername)");
        } 
        else {
          client.writeln(jsonEncode({
            "type": "message",
            "sender_username": senderUsername,          //Chi mi ha scritto
            "sender_pub_key_n": senderKey.n.toString(),
            "sender_pub_key_e": senderKey.e.toString(),
            "content": messageContent,
            "timestamp": timestamp,
          }));
          
          print("[CLIENT $clientId] Message pendente inviato (da: $senderUsername)");
        }
      }
      DatabaseHelper.deletePendingMessagesForSession(sessionToken!);
      print("[CLIENT $clientId] Messaggi in attesa inviati e rimossi dal database.");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nell'invio dei messaggi in attesa: $e");
    }
  }

  void _sendPendingReadReceipts() {
    try {
      //Ottiene le conferme di lettura in attesa per questo token di sessione
      final pendingReceipts = DatabaseHelper.getPendingReadReceipts(sessionToken!);

      if (pendingReceipts.isEmpty) {
        print("[CLIENT $clientId] Nessuna conferma di lettura in attesa da inviare.");
        return;
      }

      print("[CLIENT $clientId] Invio di ${pendingReceipts.length} conferme di lettura in attesa.");

      //Invia ogni conferma di lettura in attesa
      for (final receipt in pendingReceipts) {
        final recipientUsername = receipt['recipient_username'] as String;
        final readByMe = (receipt['read_by_me'] as int) == 1;

        client.writeln(jsonEncode({
          "type": "read_receipt",
          "read_by_me": readByMe,
          "recipient_username": recipientUsername,
        }));

        print("[CLIENT $clientId] Conferma di lettura pendente inviata per '$recipientUsername' (read_by_me: $readByMe)");
      }

      DatabaseHelper.deletePendingReadReceiptsForSession(sessionToken!);
      print("[CLIENT $clientId] Conferme di lettura in attesa inviate e rimosse dal database.");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nell'invio delle conferme di lettura in attesa: $e");
    }
  }

  void _handleGetUserFullname(Map<String, dynamic> request) {
    try {
      final username = request['username'] as String;
      final userData = DatabaseHelper.getUser(username);

      if (userData == null) {
        client.writeln(jsonEncode({
          "type": "get_user_fullname_response",
          "status": "user_not_found",
        }));
        print("[CLIENT $clientId] Utente '$username' non trovato.");
        return;
      }

      final fullname = userData['fullname'] as String;

      client.writeln(jsonEncode({
        "type": "get_user_fullname_response",
        "status": "success",
        "fullname": fullname,
      }));

      print("[CLIENT $clientId] Inviato nome completo per l'utente '$username': $fullname");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nel recupero del nome completo: $e");

      client.writeln(jsonEncode({
        "type": "get_user_fullname_response",
        "status": "error",
      }));
    }
  }

  void _handleUploadProfilePicture(Map<String, dynamic> request) {
    try {
      final username = request['username'] as String;
      final imageBase64 = request['image'] as String;

      print("[CLIENT $clientId] Upload foto profilo per '$username' (${imageBase64.length} caratteri Base64)");

      //Verifica che l'utente possa modificare solo il proprio profilo
      if (username != authenticatedUsername) {
        client.writeln(jsonEncode({
          "type": "upload_profile_picture_response",
          "status": "forbidden",
          "message": "Non puoi modificare la foto di un altro utente",
        }));
        print("[CLIENT $clientId] Tentativo di modificare foto profilo di un altro utente.");
        return;
      }

      //Decodifica Base64
      final imageBytes = base64Decode(imageBase64);
      print("[CLIENT $clientId] Immagine decodificata: ${imageBytes.length} bytes");

      //Crea cartella profile_pictures se non esiste
      final directory = Directory('profile_pictures');
      if (!directory.existsSync()) {
        directory.createSync(recursive: true);
        print("[SERVER] Creata cartella profile_pictures/");
      }

      //Percorso file
      final filePath = 'profile_pictures/$username.jpg';

      //Salva file
      final file = File(filePath);
      file.writeAsBytesSync(imageBytes);
      print("[CLIENT $clientId] Immagine salvata in: $filePath");

      // Salva percorso nel database
      DatabaseHelper.updateUserProfilePicture(username, filePath);
      print("[CLIENT $clientId] Percorso salvato nel database per '$username'");

      // Risposta di successo
      client.writeln(jsonEncode({
        "type": "upload_profile_picture_response",
        "status": "success",
        "path": filePath,
      }));

      print("[CLIENT $clientId] Upload completato per '$username'");
    } 
    catch (e) {
      print("[CLIENT $clientId] Errore upload foto profilo: $e");

      client.writeln(jsonEncode({
        "type": "upload_profile_picture_response",
        "status": "error",
        "message": e.toString(),
      }));
    }
  }

  void _handleGetProfilePicture(Map<String, dynamic> request) {
    try {
      final username = request['username'] as String;

      print("[CLIENT $clientId] Richiesta foto profilo per '$username'");

      //Ottiene percorso dal database
      final profilePicturePath = DatabaseHelper.getUserProfilePicturePath(username);

      if (profilePicturePath == null || profilePicturePath.isEmpty) {
        client.writeln(jsonEncode({
          "type": "get_profile_picture_response",
          "status": "not_found",
        }));
        print("[CLIENT $clientId] Foto profilo non trovata per '$username'");
        return;
      }

      //Legge il file
      final file = File(profilePicturePath);
      if (!file.existsSync()) {
        client.writeln(jsonEncode({
          "type": "get_profile_picture_response",
          "status": "default_profile_picture",
        }));
        print("[CLIENT $clientId] File non esiste: $profilePicturePath");
        return;
      }

      final imageBytes = file.readAsBytesSync();
      final imageBase64 = base64Encode(imageBytes);

      //Invia immagine in Base64
      client.writeln(jsonEncode({
        "type": "get_profile_picture_response",
        "status": "success",
        "image": imageBase64,
      }));

      print("[CLIENT $clientId] Foto profilo inviata per '$username' (${imageBytes.length} bytes)");
    } catch (e) {
      print("[CLIENT $clientId] Errore recupero foto profilo: $e");

      client.writeln(jsonEncode({
        "type": "get_profile_picture_response",
        "status": "error",
        "message": e.toString(),
      }));
    }
  }

  /// Dice a senderusername che questo client ha letto i suoi messaggi
  Future <void> _handleSendReadReceipts(Map<String, dynamic> request) async {
    try {
      //Username a cui mandare le conferme di lettura
      final senderUsername = request['sender_username'] as String;

      //Utente che ha letto i messaggi
      final recipientUsername = authenticatedUsername!;

      print("[CLIENT $clientId] Invio conferme di lettura a '$senderUsername' da parte di '$recipientUsername'");

      //Ottiene tutti i token di sessione attivi per il mittente
      final senderSessions = DatabaseHelper.getUserPublicKeys(senderUsername);

      //Ottiene tutti i token di sessione attivi per il destinatario
      final recipientSessions = DatabaseHelper.getUserPublicKeys(recipientUsername);
      
      //Invia la conferma al MITTENTE (senderUsername)
      await Future.delayed(Duration(milliseconds: 300)); //Piccola pausa per evitare conflitti
      if (senderSessions != null) {
        for (final session in senderSessions) {
          //Ottiene il token della sessione
          final senderToken = session['token']!;

          //Ottiene il socket del mittente
          final senderSocket = getClientSocket(senderToken);

          //Se il mittente non è connesso mette in attesa la conferma di lettura
          if (senderSocket == null) {
            await DatabaseHelper.addPendingReadReceipt(
              recipientUsername: recipientUsername,
              senderToken: senderToken,
              readByMe: true, //Il destinatario ha letto i miei messaggi
            );
            continue;
          }

          //Invia la conferma di lettura con read_by_me: true
          senderSocket.writeln(jsonEncode({
            "type": "read_receipt",
            "read_by_me": true,
            "recipient_username": recipientUsername,
          }));

          print("[CLIENT $clientId] type: read_receiptConferma di lettura inviata al mittente (token: $senderToken)");
        }
      }

      // Sincronizza con le altre sessioni del DESTINATARIO (recipientUsername)
      if (recipientSessions != null) {
        for (final session in recipientSessions) {
          //Salta la sessione corrente
          if (session['token'] == sessionToken) continue;

          //Ottiene il socket dell'altra sessione
          final recipientToken = session['token']!;
          final recipientSocket = getClientSocket(recipientToken);

          //Se il destinatario non è connesso mette in attesa la conferma di lettura
          if (recipientSocket == null) {
            await DatabaseHelper.addPendingReadReceipt(
              recipientUsername: recipientUsername,
              senderToken: recipientToken,
              readByMe: false, //Io ho letto i messaggi
            );
            continue;
          }

          //Invia conferma con read_by_me: false (sincronizzazione)
          recipientSocket.writeln(jsonEncode({
            "type": "read_receipt",
            "read_by_me": false,
            "recipient_username": senderUsername, //Username di chi ha inviato i messaggi
          }));

          print("[CLIENT $clientId] Conferma sincronizzata con altra sessione (token: $recipientToken)");
        }
      }
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nell'invio delle conferme di lettura: $e");
    }
  }

  Future<void> _handleAddContact(Map<String, dynamic> request) async {
    try {
      final contactUsername = request['contact_username'] as String;

      print("[CLIENT $clientId] Aggiunta contatto: $contactUsername");

      //Verifica che l'utente esista
      if (!DatabaseHelper.userExists(contactUsername)) {
        client.writeln(jsonEncode({
          "type": "add_contact_response",
          "status": "user_not_found",
        }));
        print("[CLIENT $clientId] Utente '$contactUsername' non trovato.");
        return;
      }

      //Aggiunge il contatto al database
      DatabaseHelper.addContact(authenticatedUsername!, contactUsername);

      client.writeln(jsonEncode({
        "type": "add_contact_response",
        "status": "success",
      }));

      print("[CLIENT $clientId] Contatto '$contactUsername' aggiunto con successo.");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nell'aggiunta del contatto: $e");

      client.writeln(jsonEncode({
        "type": "add_contact_response",
        "status": "error",
      }));
    }
  }

  /// Ottiene lo stato online/offline dei contatti dell'utente
  Future<void> _handleGetContactsStatus(Map<String, dynamic> request) async {
    try {
      print("[CLIENT $clientId] Richiesta stato contatti.");

      //Ottiene la lista dei contatti dell'utente
      final contacts = DatabaseHelper.getUserContacts(authenticatedUsername!);

      //Costruisce la lista di stati
      final contactsStatus = contacts.map((contactUsername) {
        final isOnline = isUserOnline(contactUsername);
        return {
          "username": contactUsername,
          "status": isOnline ? "online" : "offline",
        };
      }).toList();

      //Invia la risposta al client
      client.writeln(jsonEncode({
        "type": "get_contacts_status_response",
        "status": "success",
        "contacts_status": contactsStatus,
      }));

      print("[CLIENT $clientId] Stato contatti inviato: $contactsStatus");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella richiesta stato contatti: $e");

      client.writeln(jsonEncode({
        "type": "get_contacts_status_response",
        "status": "error",
      }));
    }
  }

  void _handleIsUserOnline(Map<String, dynamic> request) {
    try {
      final username = request['username'] as String;

      print("[CLIENT $clientId] Verifica stato online per '$username'");

      final isOnline = isUserOnline(username);

      client.writeln(jsonEncode({
        "type": "is_user_online_response",
        "status": "success",
        "is_online": isOnline,
      }));

      print("[CLIENT $clientId] Utente '$username' è ${isOnline ? "online" : "offline"}");
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella verifica stato online: $e");

      client.writeln(jsonEncode({
        "type": "is_user_online_response",
        "status": "error",
      }));
    }
  }

  Future<void> _handleCreateGroup(Map<String, dynamic> request) async {
    try {
      final groupName = request['group_name'] as String;
      final members = List<String>.from(request['members'] as List);
      //final imageBase64 = request['group_image'] as String?;

      print("[CLIENT $clientId] Creazione gruppo: $groupName con membri: $members");

      DatabaseHelper.createGroup(groupName, members);
      client.writeln(jsonEncode({
        "type": "create_group_response",
        "status": "success", 
      }));
    }
    catch (e) {
      print("[CLIENT $clientId] Errore nella creazione del gruppo: $e");

      client.writeln(jsonEncode({
        "type": "create_group_response",
        "status": "error",
      }));
    }
  }
}