import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'theme/app_theme.dart';
import 'providers/product_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/locale_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/vendor_selection_screen.dart';
import 'screens/vendor_home_screen.dart';
import 'screens/vendor_orders_screen.dart';
import 'screens/vendor_earnings_screen.dart';
import 'screens/saved_locations_screen.dart';
import 'screens/vendor_products_screen.dart';
import 'screens/vendor_customers_screen.dart';
import 'screens/vendor_notifications_screen.dart';
import 'screens/order_history_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/settings_screen.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'services/api_service.dart';
import 'services/localization_service.dart';

Future<void> main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('PlatformError: $error\n$stack');
      return true;
    };

    // Prefer bundled/cached fonts; never hard-crash if download fails.
    GoogleFonts.config.allowRuntimeFetching = true;

    final localeProvider = LocaleProvider();
    try {
      await Future.wait([localeProvider.load(), ApiService.resolveBaseUrl()]);
    } catch (e, st) {
      debugPrint('Startup init failed: $e\n$st');
    }

    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: localeProvider),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
        ],
        child: const OrionigasApp(),
      ),
    );
  }, (error, stack) {
    debugPrint('Uncaught zone error: $error\n$stack');
  });
}

class OrionigasApp extends StatelessWidget {
  const OrionigasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;

    return MaterialApp(
      title: 'ORIONI-GAS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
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
        '/forgot-password': (context) => const ForgotPasswordScreen(),
        '/home': (context) => const HomeScreen(),
        '/cart': (context) => const CartScreen(),
        '/vendor-selection': (context) => const VendorSelectionScreen(),
        '/vendor-home': (context) => const VendorHomeScreen(),
        '/vendor-orders': (context) => VendorOrdersScreen(
              args: ModalRoute.of(context)?.settings.arguments as VendorOrdersArgs? ?? const VendorOrdersArgs(),
            ),
        '/vendor-earnings': (context) => const VendorEarningsScreen(),
        '/saved-locations': (context) => const SavedLocationsScreen(),
        '/vendor-products': (context) => const VendorProductsScreen(),
        '/vendor-customers': (context) => const VendorCustomersScreen(),
        '/vendor-notifications': (context) => const VendorNotificationsScreen(),
        '/order-history': (context) => const OrderHistoryScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/edit-profile': (context) => const EditProfileScreen(),
        '/settings': (context) => const SettingsScreen(),
      },
    );
  }
}
