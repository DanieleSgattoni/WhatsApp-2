import 'package:flutter/material.dart';
import 'package:whatsapp_client/socket/socket_service.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_client/components/snackbar.dart';
import 'dart:convert';
import 'package:whatsapp_client/crypto/image_compression.dart';

class UserInfoScreen extends StatefulWidget {
  final String fullname;
  final String username;

  const UserInfoScreen({
    super.key,
    required this.fullname,
    required this.username,
    //this.profileImageUrl,
  });

  @override
  State<UserInfoScreen> createState() => _UserInfoScreenState();
}

class _UserInfoScreenState extends State<UserInfoScreen> {
  XFile? _imageProfilePicture;
  bool _isUploading = false;

  void _handleLogout(BuildContext context) {
    final socket = SocketService();
    socket.logout();
    Navigator.of(context).pushNamedAndRemoveUntil('login_screen', (route) => false);
  }

  Future<void> _takeProfilePicture() async {
    try {
      final XFile? image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 50,
      );

      if (image != null) {
        setState(() {
          _imageProfilePicture = image; //Salva l'immagine locale
        });

        //Carica l'immagine al server
        await _uploadImageToServer(image);
      }
    }
    catch (e) {
      if (mounted) {
        CustomSnackBar.error(context, "Errore durante la selezione dell'immagine: $e");
      }
    }
  }

  Future<void> _uploadProfilePicture() async {
    try {
      final XFile? image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 50,
      );

      if (image != null) {
        setState(() {
          _imageProfilePicture = image; //Salva l'immagine locale
        });

        //Carica l'immagine al server
        await _uploadImageToServer(image);
      }

      
    }
    catch (e) {
      if (mounted) {
        CustomSnackBar.error(context, "Errore durante la selezione dell'immagine: $e");
      }
    }
  }

  Future<void> _uploadImageToServer(XFile image) async {
    setState(() {
      _isUploading = true;
    });

    try {
      //Comprime l'immagine
      final compressedBytes = await compressImage(image);
      
      if (compressedBytes == null) {
        throw Exception("Errore durante la compressione");
      }

      //Converte in base64
      final base64Image = base64Encode(compressedBytes);

      //Invia al server
      final socket = SocketService();
      final success = await socket.uploadProfilePicture(
        username: widget.username,
        imageBase64: base64Image,
      );

      if (success && mounted) {
        CustomSnackBar.success(
          context,
          'Foto profilo aggiornata!',
        );
      } 
      else if (mounted) {
        CustomSnackBar.error(
          context,
          'Errore durante il caricamento',
        );
      }
    } catch (e) {
      if (mounted) {
        CustomSnackBar.error(
          context,
          'Errore: $e',
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  Future<void> _getProfilePicture() async {
    final socket = SocketService();
    final base64Image = await socket.getProfilePicture(widget.username);

    if (base64Image == null) {
      return;
    }
    else {
      final bytes = base64Decode(base64Image);
      final tempDir = Directory.systemTemp;
      final tempFile = await File('${tempDir.path}/${widget.username}_profile.jpg').create();
      await tempFile.writeAsBytes(bytes);

      setState(() {
        _imageProfilePicture = XFile(tempFile.path);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _getProfilePicture();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        shadowColor: const Color.fromRGBO(245, 245, 245, 0.5),
        elevation: 4,
        backgroundColor:Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Informazioni Utente', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: Column(
                children: [
                  //Foto profilo
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 100,
                        backgroundColor: Colors.grey[300],
                        child: _imageProfilePicture != null
                          ? ClipOval(
                              child: Image.file(
                                File(_imageProfilePicture!.path),
                                width: 200,
                                height: 200,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Icon(
                              Icons.person,
                              size: 100,
                              color: Colors.grey[700],
                            ),
                      ),
                      
                      //Mostra caricamento durante upload
                      if (_isUploading)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.5),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),

                      Positioned(
                        bottom: 5,
                        right: 5,
                        child: CircleAvatar(
                          radius: 25,
                          backgroundColor: const Color.fromARGB(255, 42, 165, 109),
                          child: IconButton(
                            icon: const Icon(
                              Icons.edit,
                              color: Colors.white,
                              size: 25,
                            ),
                            onPressed: _isUploading
                                ? null
                                : () {
                                    showModalBottomSheet(
                                      context: context,
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(20),
                                        ),
                                      ),
                                      builder: (context) => Container(
                                        padding: const EdgeInsets.all(20),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Text(
                                              'Foto profilo',
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            ListTile(
                                              leading: const Icon(
                                                Icons.camera_alt,
                                                color: Color.fromARGB(255, 42, 165, 109),
                                              ),
                                              title: const Text('Scatta foto'),
                                              onTap: () {
                                                Navigator.pop(context);
                                                _takeProfilePicture();
                                              },
                                            ),
                                            ListTile(
                                              leading: const Icon(
                                                Icons.photo_library,
                                                color: Color.fromARGB(255, 42, 165, 109),
                                              ),
                                              title: const Text('Scegli dalla galleria'),
                                              onTap: () {
                                                Navigator.pop(context);
                                                _uploadProfilePicture();
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                            padding: const EdgeInsets.all(8),
                            constraints: const BoxConstraints(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  //Nome completo
                  Text(
                    widget.fullname,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),

                  //Username
                  Text(
                    '@${widget.username}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.grey[600],
                        ),
                  ),
                  const SizedBox(height: 48),

                  //Pulsante logout
                  ElevatedButton.icon(
                    onPressed: () => _handleLogout(context),
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}