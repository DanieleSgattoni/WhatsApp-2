import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'package:whatsapp_client/database/db.dart';
import 'package:whatsapp_client/socket/session_manager.dart';
import 'package:whatsapp_client/components/message_bubble.dart';
import 'dart:async';
import 'dart:io';

class ChatScreen extends StatefulWidget {
  final String recipientUsername;
  final String recipientFullname;
  final XFile? recipientProfilePicture;

  const ChatScreen({
    super.key,
    required this.recipientUsername,
    required this.recipientFullname,
    this.recipientProfilePicture,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>>? recipientPublicKeys;
  bool isConnected = false;
  int _messageLength = 0;

  StreamSubscription<void>? _chatUpdateSubscription;

  //Messaggi di esempio per testare la grafica
  List<Map<String, dynamic>> _messages = [];

  //Stato di caricamento messaggi
  bool _isLoadingMessages = true;
  String? _myUsername;

  //Statu utente
  bool _isOnline = false;

  @override
  void initState() {
    super.initState();
    _loadRecipientKeys();
    _getRealTimeMessages();
    _loadMessages();
    _loadMyUsername();
    isConnected = SocketService().isConnected();
    _getUserStatus();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _chatUpdateSubscription?.cancel();
    super.dispose();
  }

  /// Carica le chiavi pubbliche del destinatario solo una volta appena si apre la chat
  Future<void> _loadRecipientKeys() async {
    final socket = SocketService();
    recipientPublicKeys = await socket.getUserPublicKeys(
      username: widget.recipientUsername,
    );
  }

  Future<void> _loadMyUsername() async {
    _myUsername = await SessionManager.getUsername();
    setState(() {});
  }

  void _sendMessage() async {
    final socket = SocketService();

    //Sanitizza il messaggio
    final text = _messageController.text.trim();

    //Se non è vuoto lo invia
    if (text.isNotEmpty) {
      //Chiude la tastiera
      FocusScope.of(context).unfocus();

      //Invia il messaggio tramite socket
      socket.sendMessage(
        recipientUsername: widget.recipientUsername,      //username destinatario
        message: text,                                    //contenuto messaggio  
        timestamp: DateTime.now().millisecondsSinceEpoch, //timestamp invio               
        keys: recipientPublicKeys ?? [],                  //chiavi pubbliche destinatario
      );

      //Pulisce il campo di input
      _messageController.clear();
      _messageLength = 0;

      //Salva il messaggio nel database locale
      final username = await SessionManager.getUsername();

      if (username != null) {
        final db = DatabaseHelper();
        await db.insertMessage(
          senderUsername: await SessionManager.getUsername() ?? '',
          recipientUsername: widget.recipientUsername,
          content: text,
          timestamp: DateTime.now(),
        );
      }

      //Ricarica i messaggi dalla chat
      await _loadMessages();
      setState(() {});
    }
  }

  Future<void> _loadMessages() async {
    //Non mostrare indicatore di caricamento se ci sono già messaggi
    if (_messages.isEmpty) {
      setState(() {
        _isLoadingMessages = true;
      });
    }

    try {
      //Istanza database
      final db = DatabaseHelper();
      final socket = SocketService();

      //Username dell'account corrente
      final username = await SessionManager.getUsername();

      //Carica i messaggi tra l'utente corrente e il destinatario
      final messages = await db.getConversation(
        thisUsername: username!, 
        otherUsername: widget.recipientUsername
      );

      //Conta messaggi non letti PRIMA di marcarli
      final unreadCount = await db.getUserUnreadMessagesCount(widget.recipientUsername);
      
      //Marca come letti SOLO se ce ne sono
      if (unreadCount > 0) {
        await db.readAllMessagesFromUser(widget.recipientUsername);
        await socket.sendReadReceipt(widget.recipientUsername);
      }

      //Aggiorna lo stato per mostrare a schermo i messaggi
      setState(() {
        _messages = messages;
        _isLoadingMessages = false;
      });

      //Scrolla in fondo alla chat
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
    catch (e) {
      return;    
    }
  }

  Future<void> _scrollToBottom() async {
    //Aspetta che la lista si carichi completamente
    await Future.delayed(const Duration(milliseconds: 10));

    if (!_scrollController.hasClients) return;

    while (mounted) {
      // Aspetta il prossimo frame (layout)
      await WidgetsBinding.instance.endOfFrame;

      if (!_scrollController.hasClients) break;

      final max = _scrollController.position.maxScrollExtent;
      final current = _scrollController.position.pixels;

      //Controlla se è già in fondo
      if ((max - current).abs() < 5) {
        break;
      }

      // Forza lo scroll in fondo
      _scrollController.jumpTo(max);
    }
  }

  void _getRealTimeMessages() {
    final socket = SocketService();
    
    // Ascolta lo stream per aggiornamenti
    _chatUpdateSubscription = socket.onChatNeedsUpdate.listen((_) async {
      if (mounted) {
        await _loadMessages();
        await _getUserStatus();
      }
    });
  }

  Future<void> _getUserStatus() async {
    final status = await SocketService().isUserOnline(widget.recipientUsername);
    if (mounted) {
      setState(() {_isOnline = status;});
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: widget.recipientProfilePicture != null
                    ? FileImage(File(widget.recipientProfilePicture!.path))
                    : null,
                  child: widget.recipientProfilePicture == null
                    ? Text(
                        widget.recipientFullname.isNotEmpty
                          ? widget.recipientFullname[0].toUpperCase()
                          : '?',
                      )
                    : null,
                ),
                if (_isOnline)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.recipientFullname,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        shadowColor: const Color.fromRGBO(245, 245, 245, 0.5),
        elevation: 0,
        backgroundColor:Colors.white,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () {},
          ),
        ],
      ),

      backgroundColor: const Color.fromARGB(255, 250, 250, 250),
      
      body: Container(
        decoration: BoxDecoration(
          color: Colors.grey[200],
        ),
        child: Column(
          children: [
            _isLoadingMessages
            ? const Expanded(child: Center(child: CircularProgressIndicator()))
            : Expanded(
              child: _messages.isEmpty
              ? Center(child: Text("Ancora nessun messaggio..."))
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(8),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    //Ottiene i dati del messaggio
                    //Testo
                    final message = _messages[index]; 

                    //Boolean se inviato da me
                    final isSentByMe = message['sender_username'] == _myUsername;

                    //Timestamp
                    final timestamp = DateTime.fromMillisecondsSinceEpoch(
                      message['timestamp'] ?? 0,
                    );

                    final previousTimestamp = index > 0
                      ? DateTime.fromMillisecondsSinceEpoch(
                          _messages[index - 1]['timestamp'] ?? 0,
                        )
                      : null;

                    //Stato di lettura
                    final isRead = message['is_read'] ?? 0;

                    if ((previousTimestamp != null && previousTimestamp.day != timestamp.day) ||
                        (previousTimestamp == null)) {
                      //Mostra il separatore di data
                      return Column(
                        children: [
                          const SizedBox(height: 12),
                          Text(
                            "${timestamp.day}/${timestamp.month}/${timestamp.year}",
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),

                          const SizedBox(height: 12),

                          MessageBubble(
                            message: message['content'],
                            isSentByMe: isSentByMe,
                            timestamp: timestamp,
                            read: isRead,
                          ),
                        ],
                      );
                    }

                    return MessageBubble(
                      message: message['content'],
                      isSentByMe: isSentByMe,
                      timestamp: timestamp,
                      read: isRead,
                    );
                  },
                ),
            ),

            //Barra di input
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, -1),
                  ),
                ],
              ),
              child: Row(
                children: [
                  //Campo di testo
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _messageController,

                              decoration: InputDecoration(
                                hintText: isConnected
                                  ? 'Scrivi un messaggio...'
                                  : 'Non sei connesso',

                                border: InputBorder.none,

                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),

                                counterText: '', //Rimuove il counter di default

                                suffixIcon: Align(
                                  widthFactor: 1,
                                  heightFactor: 1,
                                  alignment: AlignmentGeometry.center,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Text(
                                      '$_messageLength/100',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              maxLength: 100,
                              minLines: 1,
                              maxLines: 10,
                              textCapitalization: TextCapitalization.sentences,

                              enabled: isConnected,

                              onChanged: (text) => setState(() {
                                _messageLength = text.length;
                              }),

                              //Quando si preme invio da tastiera invia
                              onSubmitted: (_) => _sendMessage(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  //Pulsante invio
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: isConnected ? Color.fromARGB(255, 42, 165, 109) : Colors.green[200],
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white, size: 28), 
                      onPressed: isConnected ? _sendMessage : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}