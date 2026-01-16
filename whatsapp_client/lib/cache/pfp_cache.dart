import 'dart:async';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'package:whatsapp_client/crypto/image_utils.dart';

/// Cache in-memory per foto profilo (dura tutta la sessione app)
class ProfilePictureCache {
  static final ProfilePictureCache _instance = ProfilePictureCache._internal();
  factory ProfilePictureCache() => _instance;
  ProfilePictureCache._internal();

  //Cache principale: username - XFile foto profilo
  final Map<String, XFile?> _cache = {};
  
  //Track richieste in corso per evitare duplicati
  final Set<String> _loading = {};

  //Flag per tracciare se già precaricate (persiste per tutta la sessione)
  bool _initialPreloadDone = false;
  
  //Stream per notificare aggiornamenti
  final _updateController = StreamController<String>.broadcast();
  Stream<String> get onUpdate => _updateController.stream;

  /// Ottiene foto profilo (da cache o scarica)
  Future<XFile?> getProfilePicture(String username) async {
    //Se già in cache, ritorna subito
    if (_cache.containsKey(username)) {
      return _cache[username];
    }

    //Se già in caricamento, aspetta
    if (_loading.contains(username)) {
      await Future.delayed(const Duration(milliseconds: 100));
      return _cache[username];
    }

    //Scarica dal server
    return await _loadFromServer(username);
  }

  /// Scarica foto dal server e salva in cache
  Future<XFile?> _loadFromServer(String username) async {
    _loading.add(username);

    try {
      final socket = SocketService();
      final base64Image = await socket.getProfilePicture(username);

      if (base64Image != null && base64Image.isNotEmpty) {
        final xFile = await ImageUtils.base64ToXFile(
          base64Image,
          filename: '${username}_profile.jpg',
        );

        //Salva in cache
        _cache[username] = xFile;
        _loading.remove(username);
        
        //Notifica aggiornamento
        _updateController.add(username);
        
        return xFile;
      } 
      else {
        //Nessuna foto disponibile
        _cache[username] = null;
        _loading.remove(username);
        
        return null;
      }
    } catch (e) {
      _cache[username] = null;
      _loading.remove(username);
      return null;
    }
  }

  /// Precarica foto per una lista di utenti (solo se è la prima volta)
  Future<void> preloadMultiple(List<String> usernames) async {
    //Se già fatto il preload iniziale, scarica SOLO nuovi utenti
    if (_initialPreloadDone) {
      //Ottieni solo nuovi utenti non in cache
      final newUsers = usernames
        .where((u) => !_cache.containsKey(u))
        .toList();
      
      if (newUsers.isEmpty) {
        return;
      }
      
      //Scarica foto per i nuovi utenti
      for (var username in newUsers) {
        await getProfilePicture(username);
        await Future.delayed(const Duration(milliseconds: 25));
      }
      return;
    }
    
    _initialPreloadDone = true;
    
    for (var username in usernames) {
      if (!_cache.containsKey(username)) {
        await getProfilePicture(username);
        await Future.delayed(const Duration(milliseconds: 25));
      }
    }
  }

  /// Forza ricaricamento di una foto
  Future<XFile?> refresh(String username) async {
    _cache.remove(username);
    _loading.remove(username);
    return await _loadFromServer(username);
  }

  /// Pulisce tutta la cache (logout)
  void clear() {
    _cache.clear();
    _loading.clear();
    _initialPreloadDone = false; //Resetta flag
  }

  /// Verifica se una foto è in cache
  bool isCached(String username) {
    return _cache.containsKey(username);
  }

  /// Ottiene foto dalla cache senza scaricare
  XFile? getCachedOnly(String username) {
    return _cache[username];
  }

  /// Verifica se il preload iniziale è stato fatto
  bool get isInitialPreloadDone => _initialPreloadDone;

  void dispose() {
    _updateController.close();
  }
}