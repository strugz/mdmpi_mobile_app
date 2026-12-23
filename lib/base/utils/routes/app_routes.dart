import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/routes/routes.dart';
import 'package:mdmpi_mobile_app/bindings/features/request_bindings.dart';
import 'package:mdmpi_mobile_app/features/authentication/presentation/pages/login/login.dart';
import 'package:mdmpi_mobile_app/features/authentication/presentation/pages/password_configuration/forget_password.dart';
import 'package:mdmpi_mobile_app/features/authentication/presentation/pages/signup/signup.dart';
import 'package:mdmpi_mobile_app/features/authentication/presentation/pages/signup/verify_email.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/delivery_location/location_google.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/home/home.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/onboarding/onboarding.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request_forms/widgets/air_sea_form.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request_forms/widgets/hotline_direct_form.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request_forms/widgets/pick_up_form.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request_forms/widgets/pull_out_form.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request_forms/widgets/standard_delivery_form.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/request_forms/widgets/stock_receive_form.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/back_load/backload_transaction_page.dart';
import 'package:mdmpi_mobile_app/features/logistics/models/standard_delivery_model.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/address/add_new_address.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/profile/profile.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/image_outbox_page.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/settings.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/signature_outbox_page.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/upload_data_page.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/admin_home_screen.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/admin_request_detail_screen.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/admin_request_history_screen.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/admin_request_rows_screen.dart';

import '../../../features/logistics/screens/request.dart';
import '../../../features/logistics/screens/data_test/local_storage_data_viewer.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/total_collected_month/monthly_summary_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/reports/collection_reports_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/upload/collection_upload_outbox_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/sms/sms_outbox_screen.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/my_head_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/team/team_activity_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/team/team_visit_map_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/settings/collection_storage_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/settings/collection_theme_screen.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/settings/about_screen.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/daily_quote/daily_quote_screen.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/settings/logistics_theme_screen.dart';
import 'package:mdmpi_mobile_app/features/logistics/screens/unfinished/unfinished_requests_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/bucket/add_to_bucket_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/activity/add_activity/advanced_payment_form.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/activity/add_activity/cwt_pickup_form.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/activity/add_activity/routing_documents_form.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/activity/add_activity/deposit_form.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/activity/add_activity/reconciliation_form.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/reconciliation/recon_case_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/reconciliation/recon_dashboard_screen.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/pages/reconciliation/recon_reports_screen.dart';

class AppRoutes {
  static final pages = [
    GetPage(name: BRoutes.home, page: () => const HomeScreen()),
    GetPage(name: BRoutes.settings, page: () => const SettingsScreen()),
    GetPage(name: BRoutes.userProfile, page: () => ProfileScreen()),
    GetPage(name: BRoutes.userAddress, page: () => const AddNewAddressScreen()),
    GetPage(name: BRoutes.signup, page: () => const SignupScreen()),
    GetPage(name: BRoutes.verifyEmail, page: () => const VerifyEmailScreen()),
    GetPage(name: BRoutes.signIn, page: () => const LoginScreen()),
    GetPage(name: BRoutes.forgetPassword, page: () => const ForgetPassword()),
    GetPage(
        name: BRoutes.onBoarding,
        page: () =>
            const OnBoardingScreen()), // TODO: Make department-specific routes (e.g., logisticsOnBoarding)
    GetPage(
        name: BRoutes.request,
        page: () => const RequestScreen(),
        binding: RequestBindings()),
    GetPage(name: BRoutes.location, page: () => const LocationPageGoogle()),
    GetPage(name: BRoutes.pullOutForm, page: () => const PullOutForm()),
    GetPage(
        name: BRoutes.localStorageViewer,
        page: () => const LocalStorageDataViewer()),
    GetPage(
        name: BRoutes.signatureOutbox, page: () => const SignatureOutboxPage()),
    GetPage(name: BRoutes.imageOutbox, page: () => const ImageOutboxPage()),
    GetPage(name: BRoutes.uploadData, page: () => const UploadDataPage()),
    GetPage(
        name: BRoutes.unfinishedRequests,
        page: () => const UnfinishedRequestsScreen()),
    // BackLoad receives the StandardDeliveryModel via Get.arguments
    GetPage(
      name: BRoutes.backLoad,
      page: () {
        final model = Get.arguments as StandardDeliveryModel;
        return BackLoadTransactionPage(requestModel: model);
      },
    ),
    GetPage(
        name: BRoutes.admin,
        page: () => const AdminHomeScreen(),
        middlewares: [AdminRouteGuard()]),
    GetPage(
        name: BRoutes.adminRequest,
        page: () => AdminRequestDetailScreen(ref: Get.arguments as AdminRequestRef),
        middlewares: [AdminRouteGuard()]),
    GetPage(
        name: BRoutes.adminRequestHistory,
        page: () => AdminRequestHistoryScreen(ref: Get.arguments as AdminRequestRef),
        middlewares: [AdminRouteGuard()]),
    GetPage(
        name: BRoutes.adminRequestRows,
        page: () => AdminRequestRowsScreen(ref: Get.arguments as AdminRequestRef),
        middlewares: [AdminRouteGuard()]),
    GetPage(name: BRoutes.totalCollected, page: () => const MonthlySummaryScreen(type: 'Collection')),
    GetPage(name: BRoutes.collectionUploadOutbox, page: () => const CollectionUploadOutboxScreen()),
    GetPage(name: BRoutes.collectionSmsOutbox, page: () => const CollectionSmsOutboxScreen()),
    GetPage(name: BRoutes.myHead, page: () => const MyHeadScreen()),
    GetPage(name: BRoutes.teamActivity, page: () => const TeamActivityScreen()),
    /// Argument: TeamVisitMapArgs (the day and its visits that have a location).
    GetPage(name: BRoutes.teamVisitMap, page: () => const TeamVisitMapScreen()),
    GetPage(name: BRoutes.collectionStorage, page: () => const CollectionStorageScreen()),
    GetPage(name: BRoutes.collectionTheme, page: () => const CollectionThemeScreen()),
    GetPage(name: BRoutes.logisticsTheme, page: () => const LogisticsThemeScreen()),
    GetPage(name: BRoutes.about, page: () => const AboutScreen()),
    GetPage(name: BRoutes.quoteOfTheDay, page: () => const DailyQuoteScreen()),
    GetPage(name: BRoutes.addToBucket, page: () => const AddToBucketScreen()),
    // Engagement forms take no arguments; they read the account and invoice
    // selection from CollectionActivityController.
    GetPage(name: BRoutes.collectionDepositForm, page: () => const DepositFormScreen()),
    GetPage(name: BRoutes.collectionCwtPickupForm, page: () => const CWTPickupFormScreen()),
    GetPage(name: BRoutes.collectionRoutingDocumentsForm, page: () => const RoutingDocumentsFormScreen()),
    GetPage(name: BRoutes.collectionReconciliationForm, page: () => const ReconciliationFormScreen()),
    GetPage(name: BRoutes.reconciliationCases, page: () => const ReconDashboardScreen()),
    GetPage(name: BRoutes.reconciliationReports, page: () => const ReconReportsScreen()),
    GetPage(name: BRoutes.reconciliationCase, page: () => ReconCaseScreen(caseId: Get.arguments as String? ?? '')),
    GetPage(name: BRoutes.collectionReports, page: () => const CollectionReportsScreen()),
    GetPage(name: BRoutes.collectionReportActivity, page: () => const ActivityReportScreen()),
    GetPage(name: BRoutes.collectionReportCollectors, page: () => const CollectorsSummaryScreen()),
    GetPage(name: BRoutes.collectionReportRecon, page: () => const ReconDetailReportScreen()),
    GetPage(name: BRoutes.collectionAdvancedPaymentForm, page: () => const AdvancedPaymentFormScreen()),
  ];

  // Pages to navigate to
  // Index-aligned with FormCategoryType.values — append only.
  static final requestFormPages = [
    const StandardDelivery(),
    const PullOutForm(),
    const PickUpForm(),
    const AirSeaForm(),
    const HotlineDirectForm(),
    const StockReceiveForm(),
    const AirSeaForm(), // Air / Sea / Land HD shares the Air/Sea form
  ];
}
