import 'package:flutter/material.dart';
import 'package:whatsapp_client/splash_screen.dart';
import 'navigator.dart';
import 'socket/socket_service.dart';
import 'package:whatsapp_client/components/snackbar.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized(); 
  runApp(const WhatsApp());
}

class WhatsApp extends StatelessWidget {
  const WhatsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Whatsapp 2',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      ),
      onGenerateRoute: RouteGenerator.generateRoute,
      navigatorKey: navigatorKey,
      home: const AppRoot(), //AppRoot come home
    );
  }
}

//Widget che ascolta gli errori di connessione e mostra la snackbar
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  @override
  void initState() {
    super.initState();
    SocketService().onConnectionError.listen((msg) {
      if (mounted) {
        CustomSnackBar.error(context, msg);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    //Mostra la SplashScreen come contenuto iniziale
    return const SplashScreen();
  }
}