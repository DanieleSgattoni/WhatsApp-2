import 'package:flutter/material.dart';
import 'package:whatsapp_client/database/db.dart';
import 'package:whatsapp_client/socket/session_manager.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'package:whatsapp_client/components/input_field.dart';
import 'package:whatsapp_client/components/snackbar.dart';
import 'package:whatsapp_client/crypto/image_utils.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class GroupPartecipantsSelectionScreen extends StatefulWidget {
  const GroupPartecipantsSelectionScreen({super.key});

  @override
  State<GroupPartecipantsSelectionScreen> createState() => _GroupPartecipantsSelectionScreenState();
}

class _GroupPartecipantsSelectionScreenState extends State<GroupPartecipantsSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  final Map<String, XFile?> _userProfilePictures = {};
  final List<String> _selectedParticipants = [];
  
  String? _currentUsername;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUsername().then((_) {
      setState(() {
        _selectedParticipants.add(_currentUsername!);
        _loadUserProfilePicture(_currentUsername!);
      });
    });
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
    });

    try {
      final socketService = SocketService();
      final db = DatabaseHelper();
      final results = await socketService.searchUsers(name: usernamePattern);

      final mappedResults = await Future.wait(results.map((r) async => {
        'username': r['username'],
        'fullname': r['fullname'],
        'is_in_contacts': await db.isInContactList(r['username'], _currentUsername),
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
      } 
      else {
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
        shadowColor: const Color.fromRGBO(245, 245, 245, 0.5),
        elevation: 4,
        backgroundColor:Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Seleziona Partecipanti', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      backgroundColor: Colors.white,
      floatingActionButton: FloatingActionButton(
        onPressed: _selectedParticipants.length < 2 ? null : () {
          Navigator.of(context).pushNamed(
            "group_creation_screen",
            arguments: {
              'members': _selectedParticipants.map((username) => {
                'username': username,
                'profile_picture': _userProfilePictures[username],
              }).toList(),
            },
          );
        },
        backgroundColor: _selectedParticipants.length < 2
          ? Colors.grey
          : const Color.fromARGB(255, 42, 165, 109),
        child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 30),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: InputField(
              controller: _searchController,
              hintText: 'Cerca partecipanti',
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

          SizedBox(
            height: _selectedParticipants.isNotEmpty ? 80 : 0,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _selectedParticipants.length,
              itemBuilder: (context, index) {
                final username = _selectedParticipants[index];
                final profilePicture = _userProfilePictures[username];

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: SizedBox(width: 60,
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundImage: profilePicture != null
                                ? FileImage(File(profilePicture.path))
                                : null,
                              child: profilePicture == null
                                ? Text(
                                    username[0].toUpperCase(),
                                  )
                                : null,
                            ),
                            if (username != _currentUsername)
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _selectedParticipants.removeAt(index);
                                  });
                                },
                                child: CircleAvatar(
                                  radius: 12,
                                  backgroundColor: Colors.white,
                                  child: CircleAvatar(
                                    radius: 10,
                                    backgroundColor: Colors.grey,
                                    child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedParticipants[index],
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              }
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(10),
            child: Divider(height: 1, color: Color.fromARGB(255, 220, 220, 220)),
          ),

          Expanded(
            child: _isSearching
              ? const Center(child: CircularProgressIndicator())
              : _searchResults.isEmpty
                ? const Center(child: Text("Cerca partecipanti da aggiungere"))
                : ListView.builder(
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final user = _searchResults[index];
                    final username = user["username"] ?? "Sconosciuto";
                    final fullName = user["fullname"] ?? "Sconosciuto";
                    final profilePicture = _userProfilePictures[username];
                    final isAlreadyAdded = _selectedParticipants.contains(username);
 
                    if (username == _currentUsername) return SizedBox();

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
                          trailing: isAlreadyAdded
                            ? const IconButton(onPressed: null, icon: Icon(Icons.check))
                            : IconButton(
                              icon: Icon(Icons.add, color: Color.fromARGB(255, 42, 165, 109)),
                              onPressed: () => setState(() {
                              if (!isAlreadyAdded) {
                                _selectedParticipants.add(username);
                              }
                            })
                            ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 2, bottom: 2, left: 72, right: 30),
                          child: Divider(height: 1, color: Color.fromARGB(255, 240, 240, 240)),
                        ),

                        //Spazio in più per poter selezionare l'ultimo elemento
                        if (index == _searchResults.length - 1) SizedBox(height: 70),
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