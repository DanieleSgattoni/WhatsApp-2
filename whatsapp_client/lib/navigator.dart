import 'package:flutter/material.dart';
import 'package:whatsapp_client/chat.dart';
import 'package:whatsapp_client/error_screen.dart';
import 'package:whatsapp_client/login_screen.dart';
import 'package:whatsapp_client/registration_screen.dart';
import 'package:whatsapp_client/home_screen.dart';
import 'package:whatsapp_client/splash_screen.dart';
import 'package:whatsapp_client/userinfo_screen.dart';
import 'package:whatsapp_client/search_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_client/group_ps_screen.dart';
import 'package:whatsapp_client/group_creation_screen.dart';

//Navigator key per gestire la navigazione globale
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class RouteGenerator {
  static Route<dynamic>generateRoute(RouteSettings settings) {

    switch (settings.name) {
      //Va alla splash screen
      case "splash_screen":
        return MaterialPageRoute(
          builder: (context) => SplashScreen()
        );

      //Va alla pagina per la registrazione
      case "registration_screen":
        return MaterialPageRoute(
          builder: (context) => RegistrationScreen()
        );

      //Va alla pagina per la registrazione
      case "login_screen":
        return MaterialPageRoute(
          builder: (context) => LogInScreen()
        );

      //Va alla home screen
      case "home_screen":
        return MaterialPageRoute(
          builder: (context) => const HomeScreen()
        );

      //Va alla home screen
      case "search_screen":
        return MaterialPageRoute(
          builder: (context) => const SearchScreen()
        );

      case "chat":
      final Map<String, dynamic> args = settings.arguments as Map<String, dynamic>;
        return MaterialPageRoute(
          builder: (context) => ChatScreen(
            recipientUsername: args['username'] as String,
            recipientFullname: args['fullname'] as String,
            recipientProfilePicture: args['profile_picture'] as XFile?,
          )
        );

      case "userinfo_screen":
      final Map<String, dynamic> args = settings.arguments as Map<String, dynamic>;
        return MaterialPageRoute(
          builder: (context) => UserInfoScreen(
            username: args['username'] as String,
            fullname: args['fullname'] as String,
          )
        );

      case "group_ps_screen":
        return MaterialPageRoute(
          builder: (context) => GroupPartecipantsSelectionScreen()
        );

      case "group_creation_screen":
      final Map<String, dynamic> args = settings.arguments as Map<String, dynamic>;
        return MaterialPageRoute(
          builder: (context) => GroupCreationScreen(
            members: args['members'] as List<Map<String, dynamic>>,
          )
        );

      default:
        return MaterialPageRoute(
          builder: (context) => ErrorScreen(
            errorMessage: 'Errore Navigator: Pagina non trovata',
          )
        );
    }
  }
}