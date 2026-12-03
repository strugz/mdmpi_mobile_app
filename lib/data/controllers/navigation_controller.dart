import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';
import 'package:mdmpi_mobile_app/base/utils/routes/routes.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/activity/activity.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/calendar/calendar.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/collection_roles.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/collection_notification_router.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/team/team_activity_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/home/home.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/delivery_location/location_google.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/home/home.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request.dart';
import 'package:mdmpi_mobile_app/features/personalization/controller/daily_quote_prompt_controller.dart';
import 'package:mdmpi_mobile_app/features/personalization/controller/update_prompt_controller.dart';
import 'package:mdmpi_mobile_app/features/personalization/controller/whats_new_prompt_controller.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/settings.dart';

import '../../features/personalization/controller/user_controller.dart';

class NavigationController extends GetxController {
  static NavigationController get instance => Get.find();

  final Rx<int> selectedIndex = 0.obs;

  /// The main navigation is up: if a Collection reminder launched the app,
  /// open its screen now. Then the update's What's new, over Home, until it
  /// has been read through once; then, once a day, the Quote of the Day.
  @override
  void onReady() {
    super.onReady();
    BCollectionNotificationRouter.openPending();
    _showStartupPrompts();
  }

  /// One popup at a time: the quote waits for What's new to be closed.
  Future<void> _showStartupPrompts() async {
    if (Get.isRegistered<WhatsNewPromptController>()) {
      await Get.find<WhatsNewPromptController>().showIfDue();
    }
    if (Get.isRegistered<UpdatePromptController>()) {
      await Get.find<UpdatePromptController>().showIfDue();
    }
    if (Get.isRegistered<DailyQuotePromptController>()) {
      await Get.find<DailyQuotePromptController>().showIfDue();
    }
  }

  // Store route names instead of widget instances
  final List<String> screenRoutes = [
    BRoutes.home,
    BRoutes.request,
    BRoutes.location,
    BRoutes.settings,
  ];

  // Call this from NavigationMenu's onTap
  void navigateToScreen(int index) {
    if (index >= 0 && index < screenRoutes.length) {
      selectedIndex.value = index;
      // You can choose the type of navigation:
      Get.toNamed(screenRoutes[index]);
      // Or, if you don't want to build up a stack for simple tab switching:
      // Get.offNamed(screenRoutes[index]);
      // Or, if these are top-level sections and you want to clear any nested routes within them:
      // Get.offAllNamed(screenRoutes[index], id: 1); // if using a nested navigator with id 1
    }
  }

  void changeScreen(int index) {
    selectedIndex.value = index;
  }

  /// Computed list of screens shown in the bottom navigation based on the
  /// current user's department. Uses `UserController`'s `user.department`.
  ///
  /// - Logistics (default): Home, Request, Location, Settings
  /// - Collection: CollectionOnBoarding, Request, Location, Settings
  List<Widget> get screens {
    try {
      final userController = Get.find<UserController>();
      final dept = userController.user.value.department.toLowerCase();

      if (dept == 'collection') {
        // The Head of Collection also collects: same four tabs, plus Team
        // Activity (TODO item 21) before Settings.
        if (BCollectionRoles.isHead(userController.user.value)) {
          return const [
            CollectionHomeScreen(),
            CollectionActivityScreen(),
            CollectionCalendarScreen(),
            TeamActivityScreen(),
            SettingsScreen()
          ];
        }
        return const [
          CollectionHomeScreen(),
          CollectionActivityScreen(),
          CollectionCalendarScreen(),
          SettingsScreen()
        ];
      }
    } catch (_) {
      // If UserController isn't registered yet or any error occurs, fall back
      // to logistics screens to avoid crashing the UI.
    }

    return const [
      HomeScreen(),
      RequestScreen(),
      LocationPageGoogle(),
      SettingsScreen()
    ];
  }

  List<Widget> get items {
    try {
      final userController = Get.find<UserController>();
      final dept = userController.user.value.department.toLowerCase();

      if (dept == 'collection') {
        if (BCollectionRoles.isHead(userController.user.value)) {
          return const [
            Icon(Iconsax.home, size: 30),
            Icon(Iconsax.activity, size: 30),
            Icon(Iconsax.calendar, size: 30),
            Icon(Iconsax.people, size: 30),
            Icon(Iconsax.user, size: 30)
          ];
        }
        return const [
          Icon(Iconsax.home, size: 30),
          Icon(Iconsax.activity, size: 30),
          Icon(Iconsax.calendar, size: 30),
          Icon(Iconsax.user, size: 30)
        ];
      }
    } catch (_) {
      ///
    }

    return const [
      Icon(Iconsax.home, size: 30),
      ImageIcon(AssetImage('assets/icons/request/quote-request.png'), size: 30),
      Icon(Iconsax.activity, size: 30),
      Icon(Iconsax.settings, size: 30)
    ];
  }
}
