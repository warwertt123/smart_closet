import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';

import '../pages.dart';
import '../repository.dart';
import '../services/auth_service.dart';
import 'sign_in_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = context.read<AuthService>();
    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          final user = snapshot.data;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            context.read<AppState>().syncFromAuthUser(
                  uid: user?.uid,
                  displayName: user?.displayName,
                  email: user?.email,
                );
          });
          return const HomePage();
        }
        return const SignInPage();
      },
    );
  }
}
