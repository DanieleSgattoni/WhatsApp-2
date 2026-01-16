import 'package:flutter/material.dart';
import 'package:whatsapp_client/socket/session_manager.dart';
import 'package:whatsapp_client/database/db.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'dart:async';
import 'dart:io';
import 'package:whatsapp_client/cache/pfp_cache.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _conversations = [];
  bool _isLoading = true;
  StreamSubscription<void>? _homeUpdateSubscription;
  StreamSubscription<void>? _profilePictureUpdateSubscription;
  final Map<String, String> _userDisplayNames = {}; //Cache per i nomi visualizzati
  Map<String, bool> _usersStatus = {}; //Cache per lo stato online/offline
  
  final _profilePictureCache = ProfilePictureCache();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConversations();
    _getRealTimeMessages();
    _listenToProfilePictureUpdates();
    _getContactsStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _homeUpdateSubscription?.cancel();
    _profilePictureUpdateSubscription?.cancel();
    super.dispose();
  }

  //Rileva quando l'utente torna alla schermata per ricaricare i messaggi
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadConversations();
    }
  }

  void _listenToProfilePictureUpdates() {
    _profilePictureUpdateSubscription = _profilePictureCache.onUpdate.listen((username) {
      if (mounted) {
        setState(() {}); //Refresh UI quando foto pronta
      }
    });
  }

  void _getContactsStatus() async {
    _usersStatus.clear();
    final status = await SocketService().getContactsStatus();
    if (mounted) {
      setState(() {_usersStatus = status;});
    }
  }

  Future<void> _loadConversations() async {
    if (!mounted) return;

    //Mostra indicatore di caricamento se non ci sono conversazioni
    if (_conversations.isEmpty) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final db = DatabaseHelper();
      final conversations = await db.getHomeScreenData();

      //Carica tutti i nomi visualizzati in anticipo
      _userDisplayNames.clear();
      for (var conv in conversations) {
        //Ottiene username
        final username = conv['username'] as String;

        //Ottiene fullname e lo memorizza nella cache
        final displayName = await db.getUserFullName(username);

        //Memorizza nella cache
        _userDisplayNames[username] = displayName;
      }

      if (mounted) {
        setState(() {
          _conversations = conversations;
          _isLoading = false;
        });

        //Precarica le foto profilo
        final usernames = conversations
          .map((c) => c['username'] as String)
          .toList();
        await _profilePictureCache.preloadMultiple(usernames);
        
      }
    } 
    catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _getRealTimeMessages() {
    final socket = SocketService();
    
    //Ascolta lo stream per aggiornamenti
    _homeUpdateSubscription = socket.onHomeNeedsUpdate.listen((_) {
      if (mounted) {
        _getContactsStatus();
        _loadConversations();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        shadowColor: const Color.fromRGBO(245, 245, 245, 0.5),
        elevation: 4,
        backgroundColor:Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.chat, color: Color.fromARGB(255, 42, 165, 109), size: 28),
            const SizedBox(width: 8),
            const Text('WhatsApp 2', style: TextStyle(fontWeight: FontWeight.bold, color: Color.fromARGB(255, 42, 165, 109))),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              Navigator.of(context).pushNamed("search_screen");
            },
          ),
          IconButton(
            icon: Icon(  
              Icons.person,
            ),
            onPressed: () async {
              final username = await SessionManager.getUsername();
              final fullname = await SessionManager.getFullName();
              Navigator.of(context).pushNamed(
                "userinfo_screen",
                arguments: {
                  'username': username,
                  'fullname': fullname,
                },
              );
            },
          ),
        ],
      ),
      /*floatingActionButton: FloatingActionButton(
        backgroundColor: const Color.fromARGB(255, 42, 165, 109),
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.of(context).pushNamed("group_ps_screen");
        },
        child: const Icon(Icons.message),
      ),*/

      backgroundColor: Colors.white,

      body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _conversations.isEmpty
            ? const Center(child: Text('Nessuna conversazione'))
            : ListView.builder(
                itemCount: _conversations.length,
                itemBuilder: (context, index) {
                  final conv = _conversations[index];

                  //Username
                  final username = conv['username'] as String;

                  //Ultimo messaggio dell'utente
                  final lastMessage = conv['last_message'] == null 
                  ? 'Nessun messaggio...'
                  : conv['last_message'] as String;

                  //Timestamp ultimo messaggio
                  final timestamp = conv['last_message_time'] == null 
                  ? DateTime.now()
                  : DateTime.fromMillisecondsSinceEpoch(conv['last_message_time'] as int);

                  //Numero messaggi non letti
                  final unreadCount = conv['unread_count'] == null 
                  ? 0 
                  : conv['unread_count'] as int;

                  //Foto profilo
                  final profilePicture = _profilePictureCache.getCachedOnly(username);

                  //Stato di lettura dell'ultimo messaggio
                  final readStatus = conv['last_message_read_status'];

                  //Icona di stato (online/offline)
                  Icon? statusIcon;
                  final isOnline = _usersStatus[username] ?? false;

                  //Aggiunge la spunta se l'ultimo messaggio è stato inviato da me
                  if (readStatus != null) {
                    if (readStatus == 1) {
                      statusIcon = Icon(Icons.done_all, color: Colors.blue, size: 16);
                    } else {
                      statusIcon = Icon(Icons.done, color: Colors.grey, size: 16);
                    }
                  }

                  return ListTile(
                    //Evidenzia conversazioni con messaggi non letti
                    tileColor: unreadCount > 0
                      ? Colors.green[50]
                      : null,

                    //Foto profilo
                    leading: Stack(
                      children: [
                        CircleAvatar(
                          backgroundImage: profilePicture != null
                            ? FileImage(File(profilePicture.path))
                            : null,
                          child: profilePicture == null
                            ? Text(
                                username[0].toUpperCase(),
                              )
                            : null,
                        ),
                        if (isOnline) 
                          Positioned(
                            bottom: 0,
                            right: -1,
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
                    title: Text(
                      _userDisplayNames[username] ?? '@$username',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (statusIcon != null) ...[
                          statusIcon,
                          const SizedBox(width: 4),
                        ],
                        Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(timestamp),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        if (unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2),
                            decoration: BoxDecoration(
                              color: Color.fromARGB(255, 42, 165, 109),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              "$unreadCount",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    onTap: () async {
                      //Naviga alla chat
                      await Navigator.of(context).pushNamed(
                        "chat",
                        arguments: {
                          'username': username,
                          'fullname': _userDisplayNames[username] ?? username,
                          'profile_picture': _profilePictureCache.getCachedOnly(username),
                        },
                      );
                      
                      //Ricarica le conversazioni al ritorno
                      if (mounted) {
                        _loadConversations();
                      }
                    },
                  );
                },
              ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inDays == 0) {
      //Oggi: mostra orario
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    } else if (diff.inDays == 1) {
      //Ieri
      return 'Ieri';
    } else if (diff.inDays < 7) {
      //Questa settimana: mostra giorno
      final days = ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'];
      return days[time.weekday - 1];
    } else {
      //Più vecchio: mostra data
      return '${time.day}/${time.month}/${time.year}';
    }
  }
}
