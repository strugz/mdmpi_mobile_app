import 'package:get/get.dart';
import 'package:flutter/widgets.dart';
import 'package:mdmpi_mobile_app/base/utils/routes/routes.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/personalization/controller/user_controller.dart';

/// Whether the signed-in user may open the admin panel on this phone. The
/// server checks again on every call, so this only decides what is shown.
class BAdminAccess {
  BAdminAccess._();

  static bool get isAdmin =>
      Get.isRegistered<UserController>() &&
      Get.find<UserController>().user.value.isAdmin;
}

/// Keeps non-admins out of the admin routes (deep links, back stack).
class AdminRouteGuard extends GetMiddleware {
  AdminRouteGuard({bool Function()? isAdmin}) : _isAdmin = isAdmin ?? (() => BAdminAccess.isAdmin);

  final bool Function() _isAdmin;

  @override
  RouteSettings? redirect(String? route) =>
      _isAdmin() ? null : const RouteSettings(name: BRoutes.settings);
}

/// Which request an admin detail or history screen shows (route argument).
class AdminRequestRef {
  const AdminRequestRef(this.type, this.requestId);

  final AdminRequestType type;
  final int requestId;
}
