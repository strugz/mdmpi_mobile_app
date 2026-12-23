import 'package:flutter_test/flutter_test.dart';
import 'package:mdmpi_mobile_app/base/utils/routes/routes.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/repositories/admin/admin_logistics_repository.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

class _FakeRepository extends AdminLogisticsRepository {
  _FakeRepository({this.access = true});

  final bool access;
  final int total = 45;
  final searches = <Map<String, Object?>>[];

  @override
  Future<Result<bool>> verifyAccess() async =>
      access ? Result.success(true) : Result.failure("Your account isn't set up as an admin.");

  @override
  Future<Result<AdminPage<AdminRequestSummary>>> search({
    AdminRequestType? type,
    String query = '',
    DateTime? from,
    DateTime? to,
    int page = 1,
    int pageSize = 30,
  }) async {
    searches.add({'type': type, 'query': query, 'from': from, 'to': to, 'page': page});
    final count = (total - (page - 1) * pageSize).clamp(0, pageSize);
    return Result.success(AdminPage(
      items: List.generate(
          count,
          (i) => AdminRequestSummary(
              requestId: (page - 1) * pageSize + i,
              type: AdminRequestType.standard,
              typeLabel: 'Standard delivery')),
      total: total,
      page: page,
      pageSize: pageSize,
    ));
  }
}

void main() {
  test('start: no server access shows the message and loads nothing', () async {
    final repo = _FakeRepository(access: false);
    final controller = AdminLogisticsController(repository: repo);

    await controller.start();

    expect(controller.serverAccess.value, isFalse);
    expect(controller.accessError.value, contains('admin'));
    expect(repo.searches, isEmpty);
  });

  test('start loads the last 30 days; load more appends the next page', () async {
    final repo = _FakeRepository();
    final controller = AdminLogisticsController(
        repository: repo, now: () => DateTime(2026, 12, 21, 15, 30));

    await controller.start();

    expect(controller.serverAccess.value, isTrue);
    expect(controller.results, hasLength(30));
    expect(controller.hasMore, isTrue);
    expect(repo.searches.single['from'], DateTime(2026, 11, 22));
    expect(repo.searches.single['to'], DateTime(2026, 12, 21));

    await controller.loadMore();

    expect(controller.results, hasLength(45));
    expect(controller.hasMore, isFalse);
    expect(repo.searches.last['page'], 2);
  });

  test('changing the type or window starts again from page 1', () async {
    final repo = _FakeRepository();
    final controller = AdminLogisticsController(
        repository: repo, now: () => DateTime(2026, 12, 21));
    await controller.start();

    controller.setType(AdminRequestType.airSea);
    await Future<void>.delayed(Duration.zero);
    controller.setWindow(AdminDateWindow.days7);
    await Future<void>.delayed(Duration.zero);

    expect(repo.searches[1]['type'], AdminRequestType.airSea);
    expect(repo.searches[2]['from'], DateTime(2026, 12, 15));
    expect(repo.searches.last['page'], 1);
  });

  test('route guard sends non-admins back to Settings', () {
    expect(AdminRouteGuard(isAdmin: () => false).redirect(BRoutes.admin)?.name,
        BRoutes.settings);
    expect(AdminRouteGuard(isAdmin: () => true).redirect(BRoutes.admin), isNull);
  });
}
