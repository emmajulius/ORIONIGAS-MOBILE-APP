import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'providers/auth_provider.dart';
import 'providers/product_provider.dart';
import 'providers/cart_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';

import 'screens/cart_screen.dart';
import 'screens/vendor_selection_screen.dart';
import 'screens/vendor_home_screen.dart';
import 'screens/vendor_orders_screen.dart';
import 'screens/vendor_products_screen.dart';
import 'screens/order_history_screen.dart';
import 'screens/profile_screen.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'services/localization_service.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProductProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: const OrionigasApp(),
    ),
  );
}

class OrionigasApp extends StatelessWidget {
  const OrionigasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ORIONI-GAS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A), // Deep Blue
          primary: const Color(0xFF1E3A8A),
          secondary: const Color(0xFFFACC15), // Yellow
        ),
        useMaterial3: true,
        textTheme: GoogleFonts.outfitTextTheme(
          Theme.of(context).textTheme,
        ),
      ),
      locale: const Locale('sw'),
      supportedLocales: const [
        Locale('en'),
        Locale('sw'),
      ],
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/cart': (context) => const CartScreen(),
        '/vendor-selection': (context) => const VendorSelectionScreen(),
        '/vendor-home': (context) => const VendorHomeScreen(),
        '/vendor-orders': (context) => const VendorOrdersScreen(),
        '/vendor-products': (context) => const VendorProductsScreen(),
        '/order-history': (context) => const OrderHistoryScreen(),
        '/profile': (context) => const ProfileScreen(),
      },
    );
  }
}
