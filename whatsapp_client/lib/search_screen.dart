import 'package:flutter/material.dart';
import 'package:whatsapp_client/socket/session_manager.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'package:whatsapp_client/components/input_field.dart';
import 'package:whatsapp_client/components/snackbar.dart';
import 'package:whatsapp_client/crypto/image_utils.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  final Map<String, XFile?> _userProfilePictures = {};
  
  String? _currentUsername;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUsername();
  }

  //Carica username corrente all'avvio
  Future<void> _loadCurrentUsername() async {
    _currentUsername = await SessionManager.getUsername();
  }

  void _searchUser(String usernamePattern) async {
    if (usernamePattern.isEmpty) {
      CustomSnackBar.info(context,'Inserisci un nome utente da cercare');
      return;
    }

    //Mostra indicatore di caricamento e inizializza la ricerca
    setState(() {
      _isSearching = true;
      _searchResults = [];
      _userProfilePictures.clear();
    });

    try {
      final socketService = SocketService();
      final results = await socketService.searchUsers(name: usernamePattern);

      final mappedResults = await Future.wait(results.map((r) async => {
        'username': r['username'],
        'fullname': r['fullname'],
      }).toList());
      
      if (mappedResults.isEmpty) {
        CustomSnackBar.info(context,'Nessun utente trovato con questo nome.');
      }

      //Prima mostra i risultati senza foto
      setState(() {
        _searchResults = mappedResults;
        _isSearching = false;
      });

      //Poi carica le foto una alla volta
      for (var i = 0; i < mappedResults.length; i++) {
        final user = mappedResults[i];
        final username = user["username"] as String;
        
        await _loadUserProfilePicture(username);
        
        if (i < mappedResults.length - 1) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
      }
    }
    catch (e) {
      setState(() {
        _isSearching = false;
      });

      CustomSnackBar.error(context,'Errore durante la ricerca: $e');
    }
  }

  Future<void> _loadUserProfilePicture(String username) async {
    try {
      final socket = SocketService();
      final base64Image = await socket.getProfilePicture(username);

      if (base64Image != null && mounted) {
        final xFile = await ImageUtils.base64ToXFile(
          base64Image,
          filename: '${username}_profile.jpg',
        );

        if (xFile != null && mounted) {
          setState(() {
            _userProfilePictures[username] = xFile;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _userProfilePictures[username] = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _userProfilePictures[username] = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor:Colors.white,

        title: const Text('Cerca utente', style: TextStyle(fontWeight: FontWeight.bold)),

        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _searchUser(_searchController.text.trim()),
          ),
        ],
      ),
      backgroundColor: Colors.white,

      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: InputField(
              controller: _searchController,
              hintText: 'Cerca per nome utente',
              prefixIcon: Icons.search,
              showClearButton: true,
              onSubmitted: (value) => _searchUser(value.trim()),
              onClear: () {
                setState(() {
                  _searchResults = [];
                  _userProfilePictures.clear();
                });
              },
            ),
          ),

          Expanded(
            child: _isSearching
              ? const Center(child: CircularProgressIndicator())
              : _searchResults.isEmpty
                ? const Center(child: Text("Cerca un utente a cui scrivere"))
                : ListView.builder(
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final user = _searchResults[index];
                    final username = user["username"] ?? "Sconosciuto";
                    final fullName = user["fullname"] ?? "Sconosciuto";
                    final profilePicture = _userProfilePictures[username];
 
                    if (username == _currentUsername) {return SizedBox();}

                    return Column(
                      children: [
                        ListTile(
                          leading: Stack(
                            alignment: Alignment.center,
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
                            ],
                          ),

                          title: Text(fullName),
                          subtitle: Text("@$username"),
                          onTap: () {
                            Navigator.of(context).pushNamed(
                              "chat",
                              arguments: {
                                'username': username,
                                'fullname': fullName,
                                'profile_picture': profilePicture
                              },
                            );
                          },
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 2, bottom: 2, left: 72, right: 30),
                          child: Divider(height: 1, color: Color.fromARGB(255, 240, 240, 240)),
                        ),
                      ],
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}